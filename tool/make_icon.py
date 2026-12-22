# Uygulama ikonu ve logo. EMU işareti (harfler + yay) orijinaldir, DEĞİŞTİRİLMEZ:
# assets/brand/layer_emu.png ve layer_arc.png olduğu gibi kullanılır, yanına KİM eklenir.
#   python tool/render_faces.py CIKTI kim 1000 600 64
#   python tool/make_icon.py CIKTI/kim.png
import sys,math,glob
from PIL import Image,ImageDraw,ImageFilter
S=2048;NAVY=(22,34,64)
def grad(c0,c1,c2,cx,cy,r):
    n=256;im=Image.new('RGB',(n,n));px=im.load()
    for y in range(n):
        for x in range(n):
            t=min(1,math.hypot(x/n-cx,y/n-cy)/r);a,b,u=(c0,c1,t*2) if t<.5 else (c1,c2,t*2-1)
            px[x,y]=tuple(round(a[i]+(b[i]-a[i])*u) for i in range(3))
    return im.resize((S,S),Image.BICUBIC)
def put(b,im,x,y,dy=26,blur=30,alpha=.5):
    m=Image.new('L',(S,S),0);m.paste(im.getchannel('A'),(x,y+dy));m=m.filter(ImageFilter.GaussianBlur(blur)).point(lambda v:int(v*alpha))
    b.paste((14,10,38),(0,0),m);b.paste(im,(x,y),im)
def crop(im):return im.crop(im.getbbox())
def wide(im,w):return im.resize((round(w),round(im.height*w/im.width)),Image.LANCZOS)
def load(p):return crop(Image.open(p).convert('RGBA'))
def emu():
    a=Image.open('assets/brand/layer_emu.png').convert('RGBA');a.alpha_composite(Image.open('assets/brand/layer_arc.png').convert('RGBA'));return crop(a)
def bubble(w,h):
    p=60;im=Image.new('RGBA',(w+2*p,h+260),(0,0,0,0));d=ImageDraw.Draw(im)
    for dy,col in((28,(201,160,122,255)),(0,(255,246,233,255))):
        d.rounded_rectangle((p,p+dy,p+w,p+h+dy),radius=120,fill=col);d.polygon([(p+w*.36,p+h-30+dy),(p+w*.5,p+h+120+dy),(p+w*.64,p+h-30+dy)],fill=col)
    q=load('assets/faces/soru.webp');q=q.resize((round(h*.74*q.width/q.height),round(h*.74)),Image.LANCZOS);im.alpha_composite(q,(p+(w-q.width)//2,p+round(h*.13)));return im
def icon(kim,k=1):
    # k<1: Android simgesi; çizim küçülür, zeminler kenarlara kadar sürer (maske kırpar)
    X=lambda v:round((v-S/2)*k+S/2)
    b=grad((150,128,232),(98,78,182),(56,43,122),.5,.36,.8)
    rays=Image.new('L',(S,S),0);d=ImageDraw.Draw(rays);c=(S*.5,X(S*.42))
    for i in range(12):
        a=(i+.25)*math.pi/6;d.polygon([c]+[(c[0]+math.cos(t)*S*1.5,c[1]+math.sin(t)*S*1.5) for t in(a,a+math.pi/12)],fill=28)
    b.paste((255,255,255),(0,0),rays)
    def add(im,x,y,*a):put(b,wide(im,im.width*k),X(x),X(y),*a)
    add(wide(load('assets/faces/panda.webp'),960),-150,590);add(wide(load('assets/faces/tilki.webp'),940),1250,540)
    add(wide(load("assets/faces/kedi.webp"),1130),459,510)
    bu=bubble(420,390);add(bu,(S-bu.width)//2,10)
    top=1390;d=ImageDraw.Draw(b)
    d.rectangle((0,X(top)-round(22*k),S,S),fill=(255,240,220));d.rectangle((0,X(top),S,S),fill=NAVY)
    e=wide(emu(),690);w=wide(crop(kim),700);gap=90;x=(S-e.width-w.width-gap)//2;base=1950
    add(e,x,base-e.height,10,12,.5);add(w,x+e.width+gap,base-w.height+8,14,14,.6)
    return b
def main(p):
    kim=Image.open(p).convert('RGBA');full=icon(kim).resize((1024,1024),Image.LANCZOS)
    for f in glob.glob('ios/Runner/Assets.xcassets/AppIcon.appiconset/*.png')+glob.glob('android/app/src/main/res/mipmap-*/ic_launcher.png'):
        n=Image.open(f).size[0];full.resize((n,n),Image.LANCZOS).save(f,optimize=True)
    c=icon(kim,.53)
    for f in glob.glob('android/app/src/main/res/mipmap-*/ic_launcher_foreground.png'):
        n=Image.open(f).size[0];c.resize((n,n),Image.LANCZOS).save(f,optimize=True)
if __name__=='__main__':main(sys.argv[1])
