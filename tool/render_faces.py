# Oyuncu karakterlerini (assets/faces) Blender ile üretir.
#   pip install bpy pillow
#   python tool/render_faces.py CIKTI kedi,tilki,panda,kurbaga,tavsan,ayi,kopek,aslan,koala,penguen,maymun,baykus,soru,tac 740 900 40
#   python tool/render_faces.py CIKTI baslik 1600 720 64 ; ... yildiz 400 400 64
# Depo kökünden çalıştırın; PNG'ler sonra webp'ye çevrilir (soru ve tac kenarları kırpılır).
import bpy,sys,math,os
from mathutils import Vector,Euler
out,names,W,H,S=sys.argv[1],sys.argv[2].split(','),int(sys.argv[3]),int(sys.argv[4]),int(sys.argv[5])
def lin(h):
    c=[int(h[i:i+2],16)/255 for i in(1,3,5)]
    return tuple(x/12.92 if x<=.04045 else((x+.055)/1.055)**2.4 for x in c)+(1,)
def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc=bpy.context.scene;sc.render.engine='CYCLES';sc.cycles.device='CPU';sc.cycles.samples=S;sc.cycles.use_denoising=True
    sc.render.film_transparent=True;sc.render.resolution_x=W;sc.render.resolution_y=H
    sc.view_settings.view_transform='Standard'  # marka renkleri aynen kalsın
    sc.render.image_settings.file_format='PNG';sc.render.image_settings.color_mode='RGBA'
    w=bpy.data.worlds.new('w');sc.world=w;w.use_nodes=True
    bg=[n for n in w.node_tree.nodes if n.type=='BACKGROUND'][0];bg.inputs[0].default_value=lin('#8d8fc4');bg.inputs[1].default_value=.38
    def area(loc,size,power,col):
        l=bpy.data.lights.new('l','AREA');l.size=size;l.energy=power;l.color=lin(col)[:3];o=bpy.data.objects.new('l',l);sc.collection.objects.link(o)
        o.location=loc;o.rotation_euler=(Vector((0,0,-.3))-Vector(loc)).to_track_quat('-Z','Y').to_euler()
    area((-3.6,-4.2,4.6),3.2,430,'#fff1e0')      # ana ışık: sıcak, sol üst
    area((4.6,-3.5,.8),4,95,'#c9c4ff')           # dolgu: lavanta
    area((3.6,3.4,3.4),2.4,520,'#d9b8ff')        # kenar ışığı
    area((-4,3.2,2),2.2,260,'#ffb8cc')
    c=bpy.data.cameras.new('c');c.lens=83;o=bpy.data.objects.new('c',c);sc.collection.objects.link(o);sc.camera=o
    o.location=(0,-13.4,.75);o.rotation_euler=(Vector((0,0,-.12))-o.location).to_track_quat('-Z','Y').to_euler();c.sensor_fit='VERTICAL';c.sensor_height=24
def mat(h,rough=.5,sss=.12,coat=.12):
    m=bpy.data.materials.new('m');m.use_nodes=True;p=[n for n in m.node_tree.nodes if n.type=='BSDF_PRINCIPLED'][0]
    p.inputs['Base Color'].default_value=lin(h);p.inputs['Roughness'].default_value=rough
    p.inputs['Subsurface Weight'].default_value=sss;p.inputs['Subsurface Radius'].default_value=(.25,.12,.08);p.inputs['Subsurface Scale'].default_value=.35
    p.inputs['Coat Weight'].default_value=coat;p.inputs['Coat Roughness'].default_value=.35;return m
def fin(o,m):
    o.data.materials.clear();o.data.materials.append(m)
    for f in o.data.polygons:f.use_smooth=True
    return o
def ell(l,s,m,r=(0,0,0)):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=64,ring_count=40,location=l,rotation=[math.radians(a) for a in r]);o=bpy.context.object;o.scale=s if hasattr(s,'__len__') else(s,)*3;return fin(o,m)
def cone(l,r1,h,m,r=(0,0,0),sy=.5):
    bpy.ops.mesh.primitive_cone_add(vertices=48,radius1=r1,radius2=.1,depth=h,location=l,rotation=[math.radians(a) for a in r]);o=bpy.context.object;o.scale=(1,sy,1);return fin(o,m)
def ear(x,z,rad,h,a,m,y=.05,sy=.5,tip=.13):
    s=1 if x>0 else -1;t=math.radians(a)*s;o=[]
    for i in range(12):
        k=i/11;q=(k-.5)*h;r=rad*.8*(1-k)+tip*.8*k
        o.append(ell((x+math.sin(t)*q,y,z+math.cos(t)*q),(r,r*sy+.02,max(r*.6,.1)),m,(0,a*s,0)))
    return o
def fuse(os,m,vox=.035,it=14):
    bpy.ops.object.select_all(action='DESELECT')
    for o in os:o.select_set(True)
    bpy.context.view_layer.objects.active=os[0]
    if len(os)>1:bpy.ops.object.join()
    o=bpy.context.object;bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
    a=o.modifiers.new('r','REMESH');a.mode='VOXEL';a.voxel_size=vox;a.use_smooth_shade=True
    b=o.modifiers.new('s','SMOOTH');b.factor=.5;b.iterations=it
    c=o.modifiers.new('d','SUBSURF');c.levels=1;c.render_levels=1
    return fin(o,m)
def hit(x,z):
    bpy.context.view_layer.update();ok,p,n,*_=bpy.context.scene.ray_cast(bpy.context.evaluated_depsgraph_get(),Vector((x,-6,z)),Vector((0,1,0)));assert ok,(x,z);return p,n
def stick(x,z,s,m,sink=.0,roll=0):
    p,n=hit(x,z);o=ell(p-n*sink,s,m);o.rotation_mode='QUATERNION';o.rotation_quaternion=(n.to_track_quat('Z','Y')@Euler((0,0,math.radians(roll))).to_quaternion());return o
def line(pts,m,w=.026):
    q=[hit(x,z)[0]+Vector((0,-.006,0)) for x,z in pts];cu=bpy.data.curves.new('c','CURVE');cu.dimensions='3D';cu.bevel_depth=w;cu.bevel_resolution=6;cu.use_fill_caps=True
    sp=cu.splines.new('NURBS');sp.points.add(len(q)-1);sp.use_endpoint_u=True;sp.order_u=3
    for i,v in enumerate(q):sp.points[i].co=(*v,1)
    o=bpy.data.objects.new('c',cu);bpy.context.scene.collection.objects.link(o);cu.materials.append(m)
def smile(z,m,w=.17,d=.1,y0=.05):
    for s in(-1,1):line([(0,z),(s*w*.18,z-d*.75),(s*w*.6,z-d*.95),(s*w,z-d*.45)],m,.022)
INK='#17131f'
def eyes(x,z,r=.115):
    m=mat(INK,.06,0,1);h=mat('#ffffff',.2,0,0)
    for s in(-1,1):
        stick(s*x,z,(r*.92,r*1.12,r*.6),m,.02)
    for s in(-1,1):
        p,n=hit(s*x-r*.32,z+r*.42);ell(p,(r*.27,r*.1,r*.27),h)
def cheeks(x,z,h):
    m=mat(h,.6,.2,0)
    for s in(-1,1):stick(s*x,z,(.16,.11,.012),m,.004)
def body(h):
    m=mat(h,.75,.05,0);fuse([ell((0,.12,-2.12),(1.22,.85,1.12),m)],m)
    bpy.ops.mesh.primitive_torus_add(major_radius=.52,minor_radius=.25,location=(0,.08,-.98),major_segments=72,minor_segments=28,rotation=(math.radians(4),0,0));o=bpy.context.object;o.scale=(1.12,1,.92);fin(o,m)
def head(m,ears,s=(1.1,.95,.95)):return fuse([ell((0,0,0),s,m)]+ears,m)
def mask(m,h):
    # tilkinin beyaz yanakları: z < .62|x| - .40 olan yer
    t=m.node_tree;N=t.nodes.new;L=t.links.new;p=[n for n in t.nodes if n.type=='BSDF_PRINCIPLED'][0]
    g=N('ShaderNodeNewGeometry');x=N('ShaderNodeSeparateXYZ');L(g.outputs['Position'],x.inputs[0])
    ab=N('ShaderNodeMath');ab.operation='ABSOLUTE';L(x.outputs[0],ab.inputs[0])
    mu=N('ShaderNodeMath');mu.operation='MULTIPLY_ADD';L(ab.outputs[0],mu.inputs[0]);mu.inputs[1].default_value=.62;mu.inputs[2].default_value=-.40
    su=N('ShaderNodeMath');su.operation='SUBTRACT';L(mu.outputs[0],su.inputs[0]);L(x.outputs[2],su.inputs[1])
    r=N('ShaderNodeValToRGB');L(su.outputs[0],r.inputs[0]);e=r.color_ramp.elements;e[0].position=0;e[0].color=p.inputs['Base Color'].default_value;e[1].position=.02;e[1].color=lin(h);L(r.outputs[0],p.inputs['Base Color'])
def kedi():
    a=mat('#e8a25f');inn=mat('#f0b9a8');cr=mat('#fbeedd');dk=mat('#c97a3c');ink=mat(INK,.4,0,.2);body('#5a4b94')
    head(a,sum([ear(s*.66,.84,.44,.74,20,a) for s in(-1,1)],[]))
    for s in(-1,1):fuse(ear(s*.665,.82,.27,.5,20,inn,-.12,.35,.08),inn,.025,8)
    for x,l in((-.2,.17),(0,.24),(.2,.17)):stick(x,.66,(.05,l,.03),dk,.005)
    ell((0,-.72,-.32),(.42,.3,.29),cr);eyes(.44,.04);stick(0,-.17,(.095,.065,.06),mat('#d9738a',.3),.01);smile(-.27,ink);cheeks(.72,-.26,'#e8936b')
def tilki():
    a=mat('#d9603c');cr=mat('#fbeee0');dk=mat('#33222c');ink=mat(INK,.4,0,.2);body('#2f6b6b')
    head(a,sum([ear(s*.66,.9,.46,.92,17,a) for s in(-1,1)],[])+[ell((0,-.62,-.32),(.4,.5,.27),a)],(1.1,.92,.9))
    for s in(-1,1):fuse(ear(s*.665,.88,.27,.64,17,dk,-.13,.35,.08),dk,.025,8)
    mask(a,'#fbeee0');eyes(.42,.1)
    stick(0,-.2,(.15,.11,.1),mat(INK,.15,0,.8),.02);smile(-.36,ink,.15,.08)
def panda():
    a=mat('#f4f1ee');bk=mat('#2a2734',.45);ink=mat(INK,.4,0,.2);body('#b7607f')
    head(a,[],(1.16,.96,.98))
    for s in(-1,1):ell((s*.82,.1,.78),(.33,.24,.33),bk)
    for s in(-1,1):stick(s*.45,.02,(.23,.3,.05),bk,.005,s*-28 if False else s*28)
    m=mat(INK,.05,0,1);h=mat('#ffffff',.2,0,0);w=mat('#f7f4ff',.15,0,.6)
    for s in(-1,1):stick(s*.42,.05,(.115,.125,.05),w,.0);stick(s*.41,.045,(.083,.093,.05),m,.0)
    for s in(-1,1):p,n=hit(s*.41-.03,.085);ell(p,(.028,.012,.028),h)
    ell((0,-.8,-.32),(.32,.2,.22),a);stick(0,-.2,(.12,.08,.07),m,.01);smile(-.31,ink,.15,.08);cheeks(.76,-.28,'#efc3c8')
def kurbaga():
    a=mat('#6fae7c');lt=mat('#d8e8b4');ink=mat('#22402f',.4,0,.2);body('#d0a044')
    head(a,[ell((s*.56,-.12,.72),(.4,.38,.4),a) for s in(-1,1)],(1.2,.95,.84))
    w=mat('#fbf8f2',.12,0,.7);m=mat(INK,.05,0,1);h=mat('#ffffff',.2,0,0)
    for s in(-1,1):stick(s*.55,.78,(.27,.27,.13),w,.03)
    for s in(-1,1):stick(s*.5,.77,(.15,.165,.05),m,.01)
    for s in(-1,1):p,n=hit(s*.5-.05,.84);ell(p,(.042,.016,.042),h)
    line([(-.62,-.1),(-.42,-.27),(-.15,-.36),(.15,-.36),(.42,-.27),(.62,-.1)],ink,.032)
    for s in(-1,1):stick(s*.09,.12,(.028,.036,.02),ink)
def tavsan():
    a=mat('#efe4ea');inn=mat('#e59ab0');ink=mat(INK,.4,0,.2);body('#8f7ad6')
    E=[((-.4,.08,1.02),(0,-9,0)),((.44,.08,1.0),(0,14,0))]
    head(a,[ell(l,(.24,.17,.66),a,r) for l,r in E],(1.08,.94,.92))
    for l,r in E:ell((l[0],l[1]-.125,l[2]+.02),(.13,.08,.48),inn,r)
    eyes(.44,.02);
    for s in(-1,1):ell((s*.15,-.84,-.33),(.2,.15,.16),a)
    stick(0,-.19,(.085,.06,.06),mat('#d9738a',.3),.01)
    smile(-.27,ink,.15,.09);cheeks(.7,-.26,'#efbccb')
def ayi():
    a=mat('#9a6a4b');inn=mat('#d9a988');cr=mat('#e9c7a5');ink=mat(INK,.4,0,.2);body('#3f5f9c')
    head(a,[ell((s*.8,.08,.72),(.34,.24,.34),a) for s in(-1,1)],(1.14,.95,.96))
    for s in(-1,1):ell((s*.81,-.1,.72),(.2,.12,.2),inn)
    ell((0,-.74,-.3),(.44,.34,.32),cr);eyes(.44,.08);stick(0,-.13,(.16,.11,.09),mat(INK,.15,0,.8),.02);smile(-.29,ink)
def kopek():
    a=mat('#e6c79c');dk=mat('#8a5a3c');cr=mat('#fbf1e2');ink=mat(INK,.4,0,.2);body('#b5483f')
    head(a,[],(1.1,.95,.97))
    for s in(-1,1):fuse([ell((s*1.0,-.08,.3),(.25,.2,.62),dk,(0,s*-14,0)),ell((s*.86,-.02,.72),(.26,.2,.24),dk)],dk)
    stick(.44,.1,(.3,.34,.03),dk,.012)
    ell((0,-.76,-.32),(.42,.34,.31),cr);eyes(.42,.07);stick(0,-.15,(.16,.115,.09),mat(INK,.15,0,.8),.02);smile(-.31,ink)
    ell((0,-1.0,-.52),(.09,.06,.12),mat('#e27d8d',.35,.15,.4))
def aslan():
    a=mat('#eab35c');mn=mat('#a8592f');cr=mat('#fbeedd');ink=mat(INK,.4,0,.2);body('#3f7d6d')
    n=13;fuse([ell((math.sin(i/n*2*math.pi)*1.03,.22,math.cos(i/n*2*math.pi)*.98),(.36,.36,.36),mn) for i in range(n)]+[ell((0,.3,0),(1.1,.55,1.05),mn)],mn)
    head(a,[ell((s*.66,-.14,.76),(.22,.2,.22),a) for s in(-1,1)],(.96,.92,.9))
    for s in(-1,1):ell((s*.66,-.3,.77),(.12,.08,.12),cr)
    for s in(-1,1):ell((s*.16,-.82,-.32),(.23,.18,.19),cr)
    eyes(.38,.06);stick(0,-.15,(.14,.1,.08),mat('#7a3b30',.3,0,.5),.01);smile(-.29,ink,.15,.09);cheeks(.64,-.2,'#e8935f')
def koala():
    a=mat('#a3a8ba');inn=mat('#ecc6cf');ink=mat(INK,.4,0,.2);body('#c98a3f')
    head(a,[ell((s*1.0,.08,.5),(.46,.26,.45),a) for s in(-1,1)],(1.06,.95,.96))
    for s in(-1,1):ell((s*1.03,-.12,.48),(.28,.12,.28),inn)
    eyes(.46,.08);ell((0,-.93,-.1),(.19,.15,.29),mat('#2c2a38',.25,0,.6));smile(-.42,ink,.14,.07);cheeks(.7,-.28,'#e2a5b1')
def penguen():
    a=mat('#2f3b63');w=mat('#f6f2ee');o=mat('#eda04a',.4);body('#7fb0d8')
    head(a,[ell((0,.05,.98),(.1,.1,.18),a,(0,18,0))],(1.08,.95,.97))
    fuse([ell((s*.36,-.3,-.02),(.5,.66,.56),w) for s in(-1,1)]+[ell((0,-.3,-.36),(.72,.64,.44),w)],w)
    eyes(.38,.08);fuse([ell((0,-.98,-.18),(.2,.2,.1),o),ell((0,-.95,-.26),(.14,.14,.07),o)],o,.02,6);cheeks(.6,-.2,'#f0a9b4')
def maymun():
    a=mat('#7c4f3a');f=mat('#eec39c');ink=mat(INK,.4,0,.2);body('#5b8f4c')
    head(a,[ell((s*1.08,.08,.05),(.34,.22,.36),a) for s in(-1,1)]+[ell((0,-.05,.98),(.16,.14,.16),a)],(1.06,.95,.97))
    for s in(-1,1):ell((s*1.1,-.1,.05),(.2,.1,.22),f)
    fuse([ell((s*.34,-.3,.1),(.42,.66,.42),f) for s in(-1,1)]+[ell((0,-.34,-.38),(.7,.68,.4),f)],f)
    eyes(.36,.1)
    for s in(-1,1):stick(s*.07,-.16,(.03,.04,.02),ink)
    line([(-.32,-.36),(-.16,-.47),(0,-.5),(.16,-.47),(.32,-.36)],ink,.026);cheeks(.6,-.22,'#e59a80')
def baykus():
    a=mat('#8d79b8');lt=mat('#efe3f2');o=mat('#eda04a',.4);body('#3a4f86')
    head(a,sum([ear(s*.66,.82,.36,.6,28,a) for s in(-1,1)],[]),(1.1,.95,.97))
    for s in(-1,1):ell((s*.4,-.46,.08),(.46,.46,.46),lt)
    m=mat(INK,.05,0,1);h=mat('#ffffff',.2,0,0);y=mat('#f2c25e',.2,0,.6)
    for s in(-1,1):stick(s*.4,.1,(.26,.26,.05),y,.0)
    for s in(-1,1):stick(s*.39,.1,(.17,.18,.06),m,.0)
    for s in(-1,1):p,n=hit(s*.39-.05,.17);ell(p,(.045,.018,.045),h)
    ell((0,-1.0,-.16),(.12,.14,.17),o)
def soru():
    f=bpy.data.fonts.load(os.getcwd()+'/assets/fonts/PlusJakartaSans_800ExtraBold.ttf');c=bpy.data.curves.new('t','FONT');c.body='?';c.font=f;c.size=3.3;c.align_x='CENTER';c.align_y='CENTER';c.extrude=.12;c.offset=-.085;c.bevel_depth=.1;c.bevel_resolution=8
    o=bpy.data.objects.new('t',c);bpy.context.scene.collection.objects.link(o);bpy.context.view_layer.objects.active=o;o.select_set(True);bpy.ops.object.convert(target='MESH');o=bpy.context.object
    o.rotation_euler=(math.radians(90),0,math.radians(-14));o.location=(0,0,-.1);fuse([o],mat('#dc88a6'),.028,7)
def tac():
    g=mat('#e2ad4c',.28,0,.5)
    for i in g.node_tree.nodes:
        if i.type=='BSDF_PRINCIPLED':i.inputs['Metallic'].default_value=.35
    P=[];n=5
    for i in range(72):
        a=i/72*2*math.pi;k=abs(((i/72*n)%1)-.5)*2;P+=[ell((math.sin(a)*(1+.1*q*k),-math.cos(a)*(1+.1*q*k),-.35+q*(.25+.8*k)),.1,g) for q in(0,.14,.28,.42,.56,.7,.85,1)]
    for o in P:o.data.materials[0]=g
    fuse(P,g,.035,16)
    for i in range(n):
        a=i/n*2*math.pi;ell((math.sin(a)*1.1,-math.cos(a)*1.1,.82),.15,mat('#f3d9e4',.25,.1,.6))
def nokta(me):
    # harfin ayrı duran küçük parçası (İ'nin ve ?'nin noktası)
    adj={v.index:[] for v in me.vertices}
    for e in me.edges:a,b=e.vertices;adj[a].append(b);adj[b].append(a)
    left=set(adj);parts=[]
    while left:
        st=[left.pop()];q=set(st)
        while st:
            for j in adj[st.pop()]:
                if j in left:left.discard(j);q.add(j);st.append(j)
        parts.append(q)
    H=lambda q:max(me.vertices[i].co.y for i in q)-min(me.vertices[i].co.y for i in q)
    m=max(map(H,parts));return set().union(*[q for q in parts if H(q)<m*.5])
def satir(txt,z,size,gap,cols,tilt,dip=0,vox=.024):
    # hamur harfler: tek tek dizilir, hafif eğik ve zıplak dururlar
    f=bpy.data.fonts.load(os.getcwd()+'/assets/fonts/PlusJakartaSans_800ExtraBold.ttf');L=[];x=0
    for ch in txt:
        if ch==' ':x+=size*.3;continue
        c=bpy.data.curves.new('t','FONT');c.body=ch;c.font=f;c.size=size;c.extrude=.13;c.offset=-.045;c.bevel_depth=.085;c.bevel_resolution=8
        o=bpy.data.objects.new('t',c);bpy.context.scene.collection.objects.link(o);bpy.ops.object.select_all(action='DESELECT');bpy.context.view_layer.objects.active=o;o.select_set(True);bpy.ops.object.convert(target='MESH');o=bpy.context.object
        xs=[v.co.x for v in o.data.vertices];a,b=min(xs),max(xs)
        dot=nokta(o.data) if ch in 'İ?' else ()
        for v in o.data.vertices:
            # nokta gövdeye yapışmasın
            if v.index in dot:v.co.y+=.16 if ch=='İ' else -.13
            v.co.x-=(a+b)/2;v.co.y-=size*.35
        L.append((o,x+(b-a)/2));x+=b-a+gap
    x-=gap
    for i,(o,cx) in enumerate(L):
        u=(cx-x/2)/(x/2);o.rotation_euler=(math.radians(84),math.radians(tilt[i%len(tilt)]),0);o.location=(cx-x/2,0,z-dip*u*u+(.05 if i%2 else -.03));fuse([o],mat(cols[i%len(cols)],.42,.1,.3),.024,6)
def baslik():
    lv,kr,pk='#c3b2ff','#fff4e4','#f08fb0'
    satir('BUNU',.86,1.2,.13,[lv],[-5,4,-3,5]);satir('KİM YAZDI?',-.42,1.62,.14,[kr,kr,kr,lv,lv,lv,lv,lv,pk],[-5,3,-4,4,-3,5,-4,3,10],.16)
def isim():
    lv,kr,pk='#c3b2ff','#fff4e4','#f08fb0'
    satir('EMU KİM',0,1.75,.13,[lv,lv,lv,kr,kr,kr],[-4,3,-3,3,-4,4])
def yildiz():
    g=mat('#f0b545',.25,0,.6)
    v=[(math.sin(i*math.pi/5)*(1.45 if i%2==0 else .8),math.cos(i*math.pi/5)*(1.45 if i%2==0 else .8)) for i in range(10)]
    me=bpy.data.meshes.new('y');n=10
    me.from_pydata([(x,-.3,z) for x,z in v]+[(x,.3,z) for x,z in v]+[(0,-.62,0),(0,.62,0)],[],[(i,(i+1)%n,20) for i in range(n)]+[((i+1)%n+10,i+10,21) for i in range(n)]+[(i,i+10,(i+1)%n+10,(i+1)%n) for i in range(n)])
    o=bpy.data.objects.new('y',me);bpy.context.scene.collection.objects.link(o);fuse([o],g,.05,70);o=bpy.context.object;o.scale=(1.08,)*3;o.rotation_euler=(0,math.radians(8),math.radians(-8))
for n in names:
    reset();globals()[n]();bpy.context.scene.render.filepath=f'{out}/{n}.png';bpy.ops.render.render(write_still=True)
