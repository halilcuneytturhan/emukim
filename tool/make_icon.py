# Uygulama ikonu, EmuLabs ve Açık Artırma ikonlarıyla aynı düzende: üstte
# aksesuarlı üç karakter, altta EMU + KİM şeridi. EMU işareti (harfler + yay)
# orijinaldir, DEĞİŞTİRİLMEZ: assets/brand/layer_emu.png ve layer_arc.png.
# Bütün parçalar assets/ içindeki Blender render'larıdır; Blender gerekmez.
#   python tool/make_icon.py            ikonları yazar
#   python tool/make_icon.py ONIZLEME   yalnız önizleme dosyası yazar
import sys,math,glob
from PIL import Image,ImageDraw,ImageFilter
S=2048;NAVY=(22,34,64);TOP=1530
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
def face(n):return load(f'assets/faces/{n}.webp')
def emu():
    a=Image.open('assets/brand/layer_emu.png').convert('RGBA');a.alpha_composite(Image.open('assets/brand/layer_arc.png').convert('RGBA'));return crop(a)
def kim():
    # başlık resminin ikinci satırındaki krem KİM
    return crop(Image.open('assets/faces/baslik.webp').convert('RGBA').crop((0,150,390,399)))
def bubble(w,h,inner,tail):
    p=40;im=Image.new('RGBA',(w+2*p,h+190),(0,0,0,0));d=ImageDraw.Draw(im)
    for dy,col in((24,(201,160,122,255)),(0,(255,246,233,255))):
        d.rounded_rectangle((p,p+dy,p+w,p+h+dy),radius=100,fill=col)
        d.polygon([(p+w*(tail-.13),p+h-30+dy),(p+w*(tail+.13),p+h-30+dy),(p+w*(tail+(.2 if tail>.5 else -.2)),p+h+95+dy)],fill=col)
    im.alpha_composite(inner,(p+(w-inner.width)//2,p+(h-inner.height)//2));return im
def dots():
    im=Image.new('RGBA',(250,70),(0,0,0,0));d=ImageDraw.Draw(im)
    for i in range(3):
        x=i*90;d.ellipse((x,4,x+66,70),fill=(150,84,120,255));d.ellipse((x,0,x+66,66),fill=(214,120,156,255));d.ellipse((x+14,10,x+34,26),fill=(240,176,200,255))
    return im
def shades(w):
    # güneş gözlüğü: koyu camlar, altın çerçeve, parlama
    h=round(w*.36);im=Image.new('RGBA',(w,h+20),(0,0,0,0));d=ImageDraw.Draw(im);g=round(w*.43);r=round(h*.42)
    d.rounded_rectangle((g-20,h*.2,w-g+20,h*.36),radius=14,fill=(214,158,56,255))
    for x in(0,w-g):
        d.rounded_rectangle((x,12,x+g,h+12),radius=r,fill=(140,92,24,255));d.rounded_rectangle((x,0,x+g,h),radius=r,fill=(236,184,78,255))
        d.rounded_rectangle((x+16,16,x+g-16,h-16),radius=r-14,fill=(30,28,48,255))
        d.polygon([(x+g*.24,h*.62),(x+g*.44,h*.2),(x+g*.56,h*.2),(x+g*.36,h*.62)],fill=(104,102,142,255))
    return im
def icon(k=1):
    # k<1: Android simgesi; çizim küçülür, zeminler kenarlara kadar sürer (maske kırpar)
    X=lambda v:round((v-S/2)*k+S/2)
    b=grad((150,128,232),(98,78,182),(56,43,122),.5,.36,.8)
    rays=Image.new('L',(S,S),0);d=ImageDraw.Draw(rays);c=(S*.5,X(S*.42))
    for i in range(12):
        a=(i+.25)*math.pi/6;d.polygon([c]+[(c[0]+math.cos(t)*S*1.5,c[1]+math.sin(t)*S*1.5) for t in(a,a+math.pi/12)],fill=28)
    b.paste((255,255,255),(0,0),rays)
    def add(im,x,y,*a):put(b,wide(im,im.width*k),X(x),X(y),*a)
    s=face('soru');add(bubble(330,330,s.resize((round(240*s.width/s.height),240),Image.LANCZOS),.7),110,60)
    add(bubble(400,260,dots(),.3),1470,110)
    add(wide(face('panda'),900),-90,560);add(wide(face('tilki'),900),1238,520)
    add(shades(570),1403,884,12,14,.45)
    add(wide(face('kedi'),1060),494,470)
    add(wide(face('tac'),560),744,300,20,18,.5)
    d=ImageDraw.Draw(b)
    d.rectangle((0,X(TOP)-round(22*k),S,S),fill=(255,240,220));d.rectangle((0,X(TOP),S,S),fill=NAVY)
    e=wide(emu(),530*k);w=wide(kim(),560*k);gap=round(72*k);x=(S-e.width-w.width-gap)//2;base=X(1975)
    put(b,e,x,base-e.height,10,12,.5);put(b,w,x+e.width+gap,base-w.height+round(8*k),14,14,.6)
    return b
def main():
    full=icon().resize((1024,1024),Image.LANCZOS)
    if len(sys.argv)>1:
        c=icon(.53).resize((1024,1024),Image.LANCZOS);o=Image.new('RGB',(2048,1024));o.paste(full,(0,0));o.paste(c,(1024,0));return o.save(sys.argv[1])
    for f in glob.glob('ios/Runner/Assets.xcassets/AppIcon.appiconset/*.png')+glob.glob('android/app/src/main/res/mipmap-*/ic_launcher.png'):
        n=Image.open(f).size[0];full.resize((n,n),Image.LANCZOS).save(f,optimize=True)
    c=icon(.53)
    for f in glob.glob('android/app/src/main/res/mipmap-*/ic_launcher_foreground.png'):
        n=Image.open(f).size[0];c.resize((n,n),Image.LANCZOS).save(f,optimize=True)
if __name__=='__main__':main()
