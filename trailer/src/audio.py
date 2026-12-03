"""Original synthesis only. No recordings, samples, or third-party music."""
import json
import subprocess
import wave
import numpy as np
from common import OUT, binary

RATE = 48000
DURATION = 60

def smooth(x):
    x = np.clip(x, 0, 1)
    return x*x*(3-2*x)

def generate():
    t = np.arange(RATE*DURATION, dtype=np.float64)/RATE
    music = np.zeros((len(t), 2), dtype=np.float64)
    fx = np.zeros_like(music)
    # Open, slowly voiced D / G / Bm / A chords. All oscillators are original.
    chords = [(0,16,[146.832,220,277.183,329.628]),
              (12,29,[130.813,195.998,246.942,293.665]),
              (25,42,[123.471,184.997,246.942,293.665]),
              (38,55,[110,164.814,220,277.183]),
              (51,60,[146.832,220,293.665,369.994])]
    for start,end,notes in chords:
        env = smooth((t-start)/3.5)*smooth((end-t)/4)
        for j,f in enumerate(notes):
            for c,detune in enumerate([-.0007,.0007]):
                wavelet = np.sin(2*np.pi*f*(1+detune)*t+j*.71)
                wavelet += .16*np.sin(2*np.pi*f*2*t+j)
                music[:,c] += .022*env*wavelet
    # Soft, breathing pulse, growing through onboarding, planning and timer.
    for start in np.arange(16,49,1.5):
        u=t-start
        env=smooth(u/.15)*np.exp(-np.maximum(u,0)*3.8)*(u>=0)
        music += (.012+.009*(start-16)/33)*env[:,None]*np.sin(2*np.pi*73.416*u)[:,None]
    rng=np.random.default_rng(428)
    for start in np.arange(.5,4.8,.55):
        u=t-start
        env=smooth(u/.003)*np.exp(-np.maximum(u,0)*85)*(u>=0)
        fx += .008*env[:,None]*np.sin(2*np.pi*1350*u)[:,None]
    for start in [5,7,9]:
        u=t-start
        fx += .009*(smooth(u/.025)*np.exp(-np.maximum(u,0)*9)*(u>=0)*np.sin(2*np.pi*195.998*u))[:,None]
    for start in [11,16,26,38,49,54]:
        u=t-start+.35
        env=smooth(u/.45)*smooth((1.35-u)/.7)
        noise=rng.normal(0,1,len(t))
        noise=np.convolve(noise,np.ones(32)/32,mode='same')
        fx += .006*env[:,None]*noise[:,None]
    music *= (1-.995*smooth((t-10.40)/.10)*smooth((11.02-t)/.02))[:,None]
    # A genuinely quiet half-second before the reveal.
    fx[(t>=10.5)&(t<11)] = 0
    fade = smooth(t/1.4)*smooth((59.90-t)/.9)
    mix=(music+fx)*fade[:,None]
    raw=OUT/'original-score-raw.wav'
    with wave.open(str(raw),'wb') as wav:
        wav.setnchannels(2); wav.setsampwidth(2); wav.setframerate(RATE)
        wav.writeframes((np.clip(mix,-1,1)*32767).astype('<i2').tobytes())
    ff=binary('ffmpeg')
    measured=subprocess.run([ff,'-hide_banner','-i',str(raw),'-af','loudnorm=I=-18:TP=-2:LRA=8:print_format=json','-f','null','-'],capture_output=True,text=True,check=True).stderr
    stats=json.loads(measured[measured.rfind('{'):measured.rfind('}')+1])
    filt='loudnorm=I=-18:TP=-2:LRA=8:linear=true:'+':'.join([
        f'measured_I={stats["input_i"]}',f'measured_TP={stats["input_tp"]}',
        f'measured_LRA={stats["input_lra"]}',f'measured_thresh={stats["input_thresh"]}',f'offset={stats["target_offset"]}'])
    subprocess.run([ff,'-y','-v','error','-i',str(raw),'-af',filt,'-ar','48000','-c:a','pcm_s24le',str(OUT/'original-score.wav')],check=True)
    (OUT/'audio-normalization.json').write_text(json.dumps(stats,indent=2))
    print('Original 60-second stereo score rendered.',flush=True)

if __name__=='__main__':
    generate()
