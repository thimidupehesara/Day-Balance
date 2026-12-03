"""Deterministic native-raster compositor. No browser, AI video, or app execution."""
import argparse
from functools import lru_cache
import json
import math
import subprocess
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter
from common import ROOT, OUT, binary

FPS=30
FRAMES=1800
SAGE='#49664D'
WARM='#EBD3BC'
WHITE='#F8F5EF'
GRAY='#b7bab5'
CATEGORIES=['Academic','Life/Family','Entertainment','Personal/Reading','Career','Unplanned/Extra capacity','Rest/Recovery']
TIMES=[0,5,11,16,26,38,49,54,60]
PREVIEW_TIMES=[1.4,3.7,6,8,9.8,13.5,17,19,21,23,25,28,31,34.8,37,40,44,47.5,50.5,52.7,56,59]
SCREENS=ROOT/'assets/screens'

def ease(x):
    x=max(0,min(1,x))
    return x*x*(3-2*x)

def visibility(t,a,b,fade=.4):
    return ease((t-a)/fade)*ease((b-t)/fade)

@lru_cache(maxsize=100)
def font(size,weight=400):
    f=ImageFont.truetype(str(ROOT/'assets/fonts/Roboto.ttf'),size)
    try: f.set_variation_by_axes([weight,100])
    except (AttributeError,OSError): pass
    return f

@lru_cache(maxsize=300)
def type_plate(text,size,color=WHITE,weight=400,spacing=0):
    f=font(size,weight)
    box=f.getbbox(text)
    width=math.ceil(f.getlength(text)+max(0,len(text)-1)*spacing)
    im=Image.new('RGBA',(width+8,size+24))
    d=ImageDraw.Draw(im)
    x=4
    for ch in text:
        d.text((x,4-box[1]),ch,font=f,fill=color)
        x+=f.getlength(ch)+spacing
    return im

@lru_cache(maxsize=24)
def screen(name):
    im=Image.open(SCREENS/name).convert('RGB')
    assert im.size==(360,800),(name,im.size)
    return im

class Renderer:
    def __init__(self,portrait=False):
        self.portrait=portrait
        self.w,self.h=(1080,1920) if portrait else (1920,1080)
        self.bg=[]
        yy,xx=np.mgrid[0:self.h,0:self.w].astype(np.float32)
        xx/=self.w; yy/=self.h
        rng=np.random.default_rng(7)
        grain=rng.normal(0,.45,(self.h,self.w,1)).astype(np.float32)
        for k in range(4):
            glow=np.exp(-(((xx-(.58+.13*math.sin(k*2))) / .42)**2+((yy-.48)/.65)**2)*2)
            warm=np.exp(-(((xx-.76)/.52)**2+((yy-.75)/.32)**2)*2)
            vignette=np.clip(1-.48*((xx-.5)**2+(yy-.5)**2),.4,1)
            arr=(np.array([8,9,9])+glow[:,:,None]*np.array([19,29,21])+warm[:,:,None]*np.array([16,12,8]))*vignette[:,:,None]+grain
            self.bg.append(Image.fromarray(np.uint8(np.clip(arr,0,255))))
        gold=np.exp(-(((xx-.55)/.48)**2+((yy-.52)/.57)**2)*2)
        arr=(np.array([8,9,9])+gold[:,:,None]*np.array([48,36,24]))*vignette[:,:,None]+grain
        self.golden=Image.fromarray(np.uint8(np.clip(arr,0,255)))
        self.bounds=[]

    def text(self,im,text,x,y,size,alpha=1,center=False,color=WHITE,weight=400,spacing=0):
        if alpha<=0: return
        plate=type_plate(text,size,color,weight,spacing)
        if center: x-=plate.width/2
        assert x>=20 and x+plate.width<=self.w-20,(text,x,plate.width,self.w)
        assert y>=20 and y+plate.height<=self.h-20,(text,y)
        if alpha<.999:
            plate=plate.copy(); plate.putalpha(plate.getchannel('A').point(lambda a:int(a*alpha)))
        im.paste(plate,(round(x),round(y)),plate)

    def caption(self,im,text,t,a,b,size=76,y=None,color=WHITE):
        p=self.portrait
        alpha=visibility(t,a,b,min(.4,(b-a-1.5)/2))
        if y is None:y=338 if p else 370
        self.text(im,text,self.w/2 if p else 190,y+20*(1-ease((t-a)/.5)),size if not p else min(size,66),alpha,p,color)

    def phone(self,im,name,t,alpha=1,previous=None,mix=1,ripple=None,highlight=None):
        p=self.portrait
        # Pure uniform scaling never exceeds one source pixel per output pixel.
        scale=.96+.04*ease((t-16)/38)
        if t>=24 and t<26: scale=.98+.02*ease((t-24)/2)
        sw,sh=round(360*scale),round(800*scale)
        assert sw<=360 and sh<=800
        cx=self.w/2 if p else 1365
        cy=1110 if p else 539
        cy+=5*math.sin((t-16)*math.pi/4)
        cy+=90*(1-ease((t-16)/.85)) if t<17 else 0
        x,y=round(cx-sw/2),round(cy-sh/2)
        plate=Image.new('RGBA',(sw+114,sh+114))
        d=ImageDraw.Draw(plate)
        d.rounded_rectangle((34,38,sw+80,sh+84),radius=38,fill=(0,0,0,160))
        plate=plate.filter(ImageFilter.GaussianBlur(18))
        d=ImageDraw.Draw(plate)
        d.rounded_rectangle((44,44,sw+70,sh+70),radius=29,fill='#85897D')
        d.rounded_rectangle((46,46,sw+68,sh+68),radius=27,fill='#292E28')
        source=screen(name)
        if previous and mix<1:source=Image.blend(screen(previous),source,ease(mix))
        if (sw,sh)!=source.size:source=source.resize((sw,sh),Image.Resampling.LANCZOS)
        plate.paste(source,(57,57))
        # Only permitted overlays: rings and tap ripples. No text or new UI.
        if ripple:
            rx,ry,phase=ripple
            if 0<phase<1:
                r=9+26*ease(phase)
                d.ellipse((57+rx*scale-r,57+ry*scale-r,57+rx*scale+r,57+ry*scale+r),outline=(73,102,77,int(155*(1-phase))),width=2)
        if highlight:
            xa,ya,xb,yb=highlight
            d.rounded_rectangle((57+xa*scale,57+ya*scale,57+xb*scale,57+yb*scale),radius=14,outline=(73,102,77,190),width=2)
        # A small neutral rim reflection, entirely outside the source screen.
        d.line((49,85,49,sh//2),fill=(255,255,255,75),width=1)
        if alpha<.999:plate.putalpha(plate.getchannel('A').point(lambda a:int(a*alpha)))
        im.paste(plate,(x-57,y-57),plate)

    def frame(self,t):
        p=self.portrait
        t=min(t,58.5) # Last 1.5 seconds are byte-identical source frames.
        k=int(t/20)%3
        im=Image.blend(self.bg[k],self.bg[k+1],ease((t%20)/20))
        warmth=max(visibility(t,11,16,1),visibility(t,23.5,26,.65),ease((t-54)/1.5)*.65)
        if warmth>0: im=Image.blend(im,self.golden,warmth*.8)
        d=ImageDraw.Draw(im)
        if t<5:
            im=Image.blend(Image.new('RGB',im.size),im,.3*ease(t/2))
            d=ImageDraw.Draw(im)
            for j in range(24):
                a=ease(t/.6)*(1-ease((t-.8-j*.15)/.4))
                x=self.w/2+(j-11.5)*(29 if p else 27)
                y=830 if p else 445
                c=tuple(int(v*a) for v in (235,211,188))
                d.ellipse((x-3,y-3,x+3,y+3),fill=c)
            for text,a,b in [('24 hours.',.2,2.5),('Where did they go?',2.5,5)]:
                self.text(im,text,self.w/2,930 if p else 535,70 if p else 86,visibility(t,a,b,.35),True,WHITE,400,1)
        elif t<11:
            if t<5.5:im=Image.blend(Image.new('RGB',im.size),im,.3+.7*ease((t-5)/.5))
            # Two lines maximum. The word pairs overlap in time, not illegibly in space.
            pairs=[('Study.','Family.',5,7),('Work.','Rest.',7,9)]
            for top,bottom,a,b in pairs:
                v=visibility(t,a,b,.2)
                drift=14*math.sin(math.pi*ease((t-a)/(b-a)))
                self.text(im,top,self.w/2-50+drift,790 if p else 365,88,v,True,WHITE,300)
                self.text(im,bottom,self.w/2+65-drift,930 if p else 510,88,v,True,GRAY,300)
            self.text(im,'Everything wants your time.',self.w/2,880 if p else 465,61 if p else 76,visibility(t,9,10.8,.15),True)
        elif t<16:
            v=visibility(t,11,16,.5)
            # Soft expansion of the wordmark; no scaling of any app screenshot.
            size=round((91 if p else 112)*(.95+.05*ease((t-11)/3)))
            self.text(im,'Day-Balance',self.w/2,790 if p else 390,size,v,True,WARM,400,2)
            self.text(im,'Plan your day by time, not tasks.',self.w/2,955 if p else 560,48 if p else 46,v,True,GRAY)
        elif t<26:
            seq=['02_register.png','04_onboarding_schedule.png','05_onboarding_routine.png','07_choose_categories.png','01_welcome.png']
            n=min(4,int((t-16)/2)); start=16+n*2
            self.phone(im,seq[n],t,visibility(t,16,26,.35),seq[n-1] if n else None,(t-start)/.35,
                       (180,600 if n==0 else 730,(t-start-1.1)/.75))
            if t<20:self.caption(im,'Tell it your day.',t,16,20)
            elif t<24:
                # One headline line, deliberately sized to fit the available margin.
                self.caption(im,'It counts your waking hours.',t,20,24,54)
            else:self.caption(im,'Make room for your day.',t,24,26,58)
        elif t<38:
            self.phone(im,'08_daily_planning_zero_hours_left.png' if t>=36 else '08_daily_planning.png',t,
                       visibility(t,26,38,.3),'08_daily_planning.png' if t>=36 else None,(t-36)/.4,
                       (318,382,(t-35)/.8) if t<36 else None)
            if t<29:self.caption(im,'Seven categories.',t,26,29,76)
            elif t<34:self.caption(im,'Give each one its hours.',t,29,34,60)
            elif t<36:self.caption(im,'Hours left: 0h 30m',t,34,36,66)
            else:self.caption(im,'Hours left: 0h 00m',t,36,38,66)
            n=min(6,int((t-26)/(12/7))); a=26+n*12/7; b=a+12/7
            text=CATEGORIES[n]; size=47 if p else 45
            v=visibility(t,a,b,.1)
            tw=type_plate(text,size).width
            x=self.w/2-tw/2 if p else 191
            y=480 if p else 518
            # Category chips are video typography, placed far outside the phone.
            overlay=Image.new('RGBA',im.size); od=ImageDraw.Draw(overlay)
            od.rounded_rectangle((x-22,y-17,x+tw+22,y+size+25),radius=36,fill=(73,102,77,int(70*v)),outline=(133,137,125,int(90*v)))
            im=Image.alpha_composite(im.convert('RGBA'),overlay).convert('RGB')
            self.text(im,text,self.w/2 if p else 191,y,size,v,p,WARM)
        elif t<49:
            name='11_switch_sheet.png' if 42<=t<46 else '10_active_timer.png'
            prev='10_active_timer.png' if 42<=t<46 else ('11_switch_sheet.png' if t>=46 else None)
            start=42 if 42<=t<46 else 46
            self.phone(im,name,t,visibility(t,38,49,.3),prev,(t-start)/.4,
                       (100,560,(t-41)/.8) if t<42 else None)
            if t<42:self.caption(im,'Start a category.',t,38,42,76)
            elif t<46:self.caption(im,'Life happens. Pause.',t,42,46,68)
            else:self.caption(im,'Come back. Same minute.',t,46,49,58)
            # Explicit illustrative counter. Seconds advance in two-second steps;
            # each number remains legible for >=1.5 seconds and freezes on pause.
            val='03' if t<40 else ('01' if t<48 else '00')
            # Last value begins at 47.2 so its visible time exceeds 1.5 seconds.
            if t>=47.2:val='00'
            self.text(im,f'Example · Academic 3:12:{val}',self.w/2 if p else 191,490 if p else 525,43 if p else 42,visibility(t,38,49,.35),p,GRAY)
            # Abstract remaining-time line, outside the phone. It stops at 42–46.
            progress=4*ease((t-38)/4)+3*ease((t-46)/3)
            length=480*(1-progress/35)
            d=ImageDraw.Draw(im)
            x=self.w/2-240 if p else 195; y=580 if p else 610
            d.rounded_rectangle((x,y,x+480,y+3),radius=1,fill='#292E28')
            d.rounded_rectangle((x,y,x+length,y+3),radius=1,fill=SAGE)
        elif t<54:
            rest=t>=51.5
            self.phone(im,'07_choose_categories.png' if rest else '08_daily_planning.png',t,visibility(t,49,54,.35),
                       '08_daily_planning.png' if rest else None,(t-51.5)/.35,
                       highlight=(22,587,338,655) if rest else (22,588,338,650))
            if rest:self.caption(im,'Real rest, planned.',t,51.5,54,72)
            else:self.caption(im,'Gentle reminders.',t,49,51.5,72)
        else:
            v=ease((t-54)/.6)
            self.text(im,'Day-Balance',self.w/2,760 if p else 365,94 if p else 112,v,True,WARM,400,2)
            # Two lines at once: launch message hands off to the link placeholder.
            if t<57.8:
                self.text(im,'Coming soon to Android.',self.w/2,935 if p else 540,52,v*ease((57.8-t)/.35),True,GRAY)
            else:
                self.text(im,'[website link]',self.w/2,1370 if p else 825,38,ease((t-57.8)/.35),True,GRAY)
        return im

def previews(portrait=False):
    r=Renderer(portrait)
    label='9x16' if portrait else '16x9'
    folder=OUT/f'previews-{label}'; folder.mkdir(exist_ok=True)
    thumbs=[]
    for i,t in enumerate(PREVIEW_TIMES):
        im=r.frame(t)
        im.save(folder/f'{i+1:02d}-{t:04.1f}s.jpg',quality=94)
        thumb=im.resize((270,480) if portrait else (480,270),Image.Resampling.LANCZOS)
        card=Image.new('RGB',(thumb.width,thumb.height+32),'#181a18');card.paste(thumb,(0,32))
        ImageDraw.Draw(card).text((12,7),f'{t:04.1f}s',font=font(18),fill='white')
        thumbs.append(card)
    cols=4; rows=math.ceil(len(thumbs)/cols)
    sheet=Image.new('RGB',(cols*thumbs[0].width,rows*thumbs[0].height),'#181a18')
    for i,im in enumerate(thumbs):sheet.paste(im,((i%cols)*im.width,(i//cols)*im.height))
    sheet.save(OUT/f'contact-sheet-{label}.jpg',quality=94)
    print(f'{label}: {len(thumbs)} scene previews saved.',flush=True)

def render(portrait=False):
    r=Renderer(portrait); label='9x16' if portrait else '16x9'
    ff=binary('ffmpeg'); silent=OUT/f'day-balance-trailer-{label}-silent.mp4'
    cmd=[ff,'-y','-v','error','-f','rawvideo','-pixel_format','rgb24','-video_size',f'{r.w}x{r.h}','-framerate','30','-i','-',
         '-an','-c:v','libx264','-preset','fast','-b:v','14M','-minrate','14M','-maxrate','14M','-bufsize','28M',
         '-x264-params','nal-hrd=cbr:force-cfr=1','-pix_fmt','yuv420p','-movflags','+faststart','-frames:v','1800',str(silent)]
    with (OUT/f'encode-{label}.log').open('w') as log:
        proc=subprocess.Popen(cmd,stdin=subprocess.PIPE,stderr=log)
        try:
            for n in range(FRAMES):
                proc.stdin.write(r.frame(n/FPS).tobytes())
                if n%150==0:print(f'{label}: {n}/{FRAMES} frames',flush=True)
            proc.stdin.close()
            if proc.wait()!=0:raise RuntimeError(f'FFmpeg failed; see encode-{label}.log')
        except BaseException:
            proc.kill();raise
    subprocess.run([ff,'-y','-v','error','-i',str(silent),'-i',str(OUT/'original-score.wav'),'-map','0:v:0','-map','1:a:0',
                    '-c:v','copy','-c:a','aac','-b:a','256k','-ar','48000','-t','60','-movflags','+faststart',
                    str(OUT/f'day-balance-trailer-{label}.mp4')],check=True)
    print(f'{label}: MP4 exports complete.',flush=True)

if __name__=='__main__':
    parser=argparse.ArgumentParser();parser.add_argument('--portrait',action='store_true');parser.add_argument('--preview',action='store_true')
    args=parser.parse_args()
    if args.preview:previews(args.portrait)
    else:render(args.portrait)
