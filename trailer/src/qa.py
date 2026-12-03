"""Probe actual deliverables, decode contact sheets, measure audio, and audit sources."""
import argparse
import hashlib
import json
import math
import subprocess
from PIL import Image, ImageDraw
from common import ROOT, OUT, binary
from render import PREVIEW_TIMES, font

def run(args):
    return subprocess.run(args,check=True,capture_output=True,text=True)

def verify(portrait=False):
    ff,probe=binary('ffmpeg'),binary('ffprobe')
    label='9x16' if portrait else '16x9'
    video=OUT/f'day-balance-trailer-{label}.mp4'
    report=json.loads(run([probe,'-v','error','-show_format','-show_streams','-of','json',str(video)]).stdout)
    v=next(s for s in report['streams'] if s['codec_type']=='video')
    a=next(s for s in report['streams'] if s['codec_type']=='audio')
    assert abs(float(report['format']['duration'])-60)<.1
    assert (v['width'],v['height'])==((1080,1920) if portrait else (1920,1080))
    assert v['codec_name']=='h264' and v['pix_fmt']=='yuv420p' and v['r_frame_rate']=='30/1'
    assert int(v['nb_frames'])==1800
    assert a['codec_name']=='aac' and a['sample_rate']=='48000'
    assert 12_000_000 <=int(v['bit_rate'])<=16_000_000
    silent=json.loads(run([probe,'-v','error','-show_streams','-show_format','-of','json',str(OUT/f'day-balance-trailer-{label}-silent.mp4')]).stdout)
    assert len(silent['streams'])==1 and abs(float(silent['format']['duration'])-60)<.1
    levels=run([ff,'-hide_banner','-i',str(video),'-af','loudnorm=I=-18:TP=-2:LRA=8:print_format=json','-f','null','-']).stderr
    levels=json.loads(levels[levels.rfind('{'):levels.rfind('}')+1])
    assert float(levels['input_tp'])<0
    assert -19<float(levels['input_i'])<-17
    tail=run([ff,'-hide_banner','-sseof','-0.08','-i',str(video),'-af','volumedetect','-vn','-f','null','-']).stderr
    # Last eight hundredths of a second must decode below -80 dBFS.
    import re
    peak=float(re.search(r'max_volume: ([\-\d.]+) dB',tail).group(1))
    assert peak<=-80,peak
    # Fully decode the outputs to catch damaged streams.
    run([ff,'-v','error','-i',str(video),'-f','null','-'])
    decoded=OUT/f'qa-frames-{label}';decoded.mkdir(exist_ok=True)
    thumbs=[]
    for i,t in enumerate(PREVIEW_TIMES):
        path=decoded/f'{i+1:02d}-{t:04.1f}s.png'
        run([ff,'-y','-v','error','-ss',str(t),'-i',str(video),'-frames:v','1',str(path)])
        im=Image.open(path).convert('RGB')
        im.thumbnail((270,480) if portrait else (480,270),Image.Resampling.LANCZOS)
        card=Image.new('RGB',(im.width,im.height+32),'#181a18');card.paste(im,(0,32))
        ImageDraw.Draw(card).text((12,7),f'{t:04.1f}s',font=font(18),fill='white')
        thumbs.append(card)
    cols=4;rows=math.ceil(len(thumbs)/cols)
    sheet=Image.new('RGB',(cols*thumbs[0].width,rows*thumbs[0].height),'#181a18')
    for i,im in enumerate(thumbs):sheet.paste(im,((i%cols)*im.width,(i//cols)*im.height))
    sheet.save(OUT/f'qa-contact-sheet-{label}.jpg',quality=95)
    report['audio_measurement']=levels
    report['tail_peak_dbfs']=peak
    report['source_assets']={}
    for path in (ROOT/'assets/screens').glob('*.png'):
        original=ROOT.parent/'design/exports/png'/path.name
        copied=hashlib.sha256(path.read_bytes()).hexdigest()
        if original.exists():assert copied==hashlib.sha256(original.read_bytes()).hexdigest()
        report['source_assets'][path.name]={'size':Image.open(path).size,'sha256':copied}
    (OUT/f'qa-{label}.json').write_text(json.dumps(report,indent=2))
    print(json.dumps({'file':video.name,'duration':report['format']['duration'],'size':[v['width'],v['height']],
                      'fps':v['r_frame_rate'],'codec':v['codec_name'],'pixel_format':v['pix_fmt'],
                      'frames':v['nb_frames'],'video_bitrate':v['bit_rate'],'audio':a['codec_name'],'sample_rate':a['sample_rate'],
                      'LUFS':levels['input_i'],'true_peak_dBTP':levels['input_tp'],'tail_peak_dBFS':peak},indent=2),flush=True)

if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('--portrait',action='store_true');args=p.parse_args();verify(args.portrait)
