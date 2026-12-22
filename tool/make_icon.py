# Uygulama ikonunu karakterlerden ve hamur harflerden birleştirir.
#   python tool/render_faces.py CIKTI isim 1500 600 64
#   python tool/make_icon.py CIKTI/isim.png
import sys,math
from PIL import Image,ImageDraw,ImageFilter
S=2048
def grad(c0,c1,c2,cx,cy,r):
    n=256;im=Image.new('RGB',(n,n));px=im.load()
    for y in range(n):
        for x in range(n):
            t=min(1,math.hypot(x/n-cx,y/n-cy)/r);a,b,u=(c0,c1,t*2) if t<.5 else (c1,c2,t*2-1)
            px[x,y]=tuple(round(a[i]+(b[i]-a[i])*u) for i in range(3))
    return im.resize((S,S),Image.BICUBIC)
def shadow(base,im,pos,dy,blur,alpha):
    m=Image.new('L',(S,S),0);m.paste(im.getchannel('A'),(pos[0],pos[1]+dy));m=m.filter(ImageFilter.GaussianBlur(blur)).point(lambda v:int(v*alpha))
    base.paste((20,12,48),(0,0),m)
def put(base,im,x,y,dy=26,blur=30,alpha=.5):
    shadow(base,im,(x,y),dy,blur,alpha);base.paste(im,(x,y),im)
def fit(p,w):
    im=Image.open(p).convert('RGBA');im=im.crop(im.getbbox());return im.resize((w,round(im.height*w/im.width)),Image.LANCZOS)
def bubble(w,h):
    pad=60;im=Image.new('RGBA',(w+2*pad,h+300),(0,0,0,0))
    def shape(dy,col):
        d=ImageDraw.Draw(im);d.rounded_rectangle((pad,pad+dy,pad+w,pad+h+dy),radius=150,fill=col)
        d.polygon([(pad+120,pad+h-70+dy),(pad+40,pad+h+120+dy),(pad+330,pad+h-20+dy)],fill=col)
    shape(34,(201,160,122,255));shape(0,(255,246,233,255));return im
def icon(name,k=1):
    # k<1: Android simgesi; çizim küçülür, zemin kenarlara kadar sürer (maske kırpar)
    X=lambda v:round((v-S/2)*k+S/2)
    b=grad((142,120,226),(94,74,176),(52,40,116),.5,.46,.78)
    rays=Image.new('L',(S,S),0);d=ImageDraw.Draw(rays);c=(S*.5,X(S*.55))
    for i in range(12):
        a=(i+.25)*math.pi/6;d.polygon([c]+[(c[0]+math.cos(t)*S*1.5,c[1]+math.sin(t)*S*1.5) for t in(a,a+math.pi/12)],fill=26)
    b.paste((255,255,255),(0,0),rays)
    def add(im,x,y,*a):put(b,im.resize((round(im.width*k),round(im.height*k)),Image.LANCZOS),X(x),X(y),*a)
    add(fit('assets/faces/kedi.webp',1330),90,420)
    q=fit('assets/faces/soru.webp',300);bu=bubble(620,640);q2=Image.new('RGBA',bu.size,(0,0,0,0));q2.paste(q,(60+160,60+90),q);bu.alpha_composite(q2)
    add(bu.rotate(-7,Image.BICUBIC,expand=True),1160,70)
    # harflerin altında zemin koyulaşır, her boyda okunur
    fade=Image.new('L',(1,S),0)
    for y in range(S):fade.putpixel((0,y),int((225 if k==1 else 255)*max(0,min(1,(((y-S/2)/k+S/2)/S-.70)/.13))))
    b.paste((42,31,98),(0,0),fade.resize((S,S)))
    t=fit(name,1740);add(t,(S-t.width)//2,1450,30,22,.65)
    return b
def main(name):
    import glob
    full=icon(name).resize((1024,1024),Image.LANCZOS)
    for f in glob.glob('ios/Runner/Assets.xcassets/AppIcon.appiconset/*.png')+glob.glob('android/app/src/main/res/mipmap-*/ic_launcher.png')+['assets/brand/emukim_logo.png']:
        n=Image.open(f).size[0];full.resize((n,n),Image.LANCZOS).save(f,optimize=True)
    c=icon(name,.53)
    for f in glob.glob('android/app/src/main/res/mipmap-*/ic_launcher_foreground.png'):
        n=Image.open(f).size[0];c.resize((n,n),Image.LANCZOS).save(f,optimize=True)
if __name__=='__main__':main(sys.argv[1])
