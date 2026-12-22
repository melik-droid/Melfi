"""Draws the page's 3D objects, one transparent PNG a run, with Blender's Python module.

  python3.13 -m venv /tmp/art && /tmp/art/bin/pip install bpy
  /tmp/art/bin/python site/art.py NAME OUT.png PIXELS SAMPLES
  cwebp -q 86 -alpha_q 95 OUT.png -o site/public/img/FILE.webp

NAME to file, with the PIXELS used:
  hero:kart hero:takvim hero:para hero:a hero:b      900   kart takvim para a b
  yaprak:bos yaprak:dolu                             460   bos dolu
  kart                                               760   ckart
  zil                                                640   zil
  son:kart son:takvim son:laptop son:zil son:para son:paralar  1500  s-kart ... s-paralar

Run them one after another: two renders at once on one GPU have given pictures
with a broken background. The tilts of `yaprak` and `kart` are repeated as
matrix() in style.css, where the page writes on them.
"""
import json, math, sys

import bpy
from mathutils import Vector
which,out,px,samples=sys.argv[-4],sys.argv[-3],int(sys.argv[-2]),int(sys.argv[-1])
bpy.ops.wm.read_factory_settings(use_empty=True)
S=bpy.context.scene
def lin(h):
    v=[int(h[i:i+2],16)/255 for i in (1,3,5)]
    return [x/12.92 if x<=.04045 else ((x+.055)/1.055)**2.4 for x in v]+[1]
def mat(h,rough=.32,coat=.35,sss=.0):
    m=bpy.data.materials.new(h); m.use_nodes=True; b=m.node_tree.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value=lin(h); b.inputs['Roughness'].default_value=rough
    b.inputs['Coat Weight'].default_value=coat; b.inputs['Coat Roughness'].default_value=.18
    if sss: b.inputs['Subsurface Weight'].default_value=sss; b.inputs['Subsurface Radius'].default_value=(.3,.35,.5); b.inputs['Subsurface Scale'].default_value=.25
    return m
COB=mat('#2D5BE3'); DEEP=mat('#1B3FB0'); PALE=mat('#C5D3FB',.4,.2); WHITE=mat('#F5F7FF',.38,.25,.15); MID=mat('#6E8FF2',.36,.3)
def group(loc=(0,0,0),rot=(0,0,0),parent=None,scale=1):
    e=bpy.data.objects.new('g',None); S.collection.objects.link(e); e.location=loc; e.rotation_euler=[math.radians(a) for a in rot]; e.scale=(scale,)*3; e.parent=parent; return e
def rr(w,h,r,n=14):
    p=[]
    for cx,cy,a in ((w/2-r,h/2-r,0),(-w/2+r,h/2-r,90),(-w/2+r,-h/2+r,180),(w/2-r,-h/2+r,270)):
        p+=[(cx+r*math.cos(math.radians(a+90*i/n)),cy+r*math.sin(math.radians(a+90*i/n))) for i in range(n+1)]
    return p
def slab(w,h,d,r,b,loc,m,par,rot=(0,0,0)):
    c=bpy.data.curves.new('s','CURVE'); c.dimensions='2D'; c.fill_mode='BOTH'
    pts=rr(w-2*b,h-2*b,max(r-b,.004)); sp=c.splines.new('POLY'); sp.points.add(len(pts)-1); sp.use_cyclic_u=True
    for q,(x,y) in zip(sp.points,pts): q.co=(x,y,0,1)
    c.extrude=d/2-b; c.bevel_depth=b; c.bevel_resolution=8
    o=bpy.data.objects.new('s',c); S.collection.objects.link(o); o.location=loc; o.rotation_euler=[math.radians(a) for a in rot]; o.parent=par; c.materials.append(m); return o
def mesh(v,f,m,par,loc=(0,0,0),rot=(0,0,0),sub=2):
    me=bpy.data.meshes.new('m'); me.from_pydata(v,[],f); me.update(); o=bpy.data.objects.new('m',me); S.collection.objects.link(o)
    for p in me.polygons: p.use_smooth=True
    me.materials.append(m); o.parent=par; o.location=loc; o.rotation_euler=[math.radians(a) for a in rot]
    if sub: s=o.modifiers.new('s','SUBSURF'); s.levels=s.render_levels=sub
    return o
def lathe(prof,m,par,seg=64,**k):
    v=[];f=[];n=len(prof)
    for i in range(seg):
        a=2*math.pi*i/seg; v+=[(r*math.cos(a),y,r*math.sin(a)) for r,y in prof]
    for i in range(seg):
        for j in range(n-1):
            a,b=i*n+j,((i+1)%seg)*n+j; f.append((a,a+1,b+1,b))
    return mesh(v,f,m,par,**k)
def ball(r,m,par,loc,scale=(1,1,1)):
    bpy.ops.mesh.primitive_uv_sphere_add(radius=r,segments=64,ring_count=32); o=bpy.context.object; o.parent=par; o.location=loc; o.scale=scale
    for p in o.data.polygons: p.use_smooth=True
    o.data.materials.append(m); return o
def torus(R,r,m,par,loc,rot):
    bpy.ops.mesh.primitive_torus_add(major_radius=R,minor_radius=r,major_segments=64,minor_segments=24); o=bpy.context.object; o.parent=par; o.location=loc; o.rotation_euler=[math.radians(a) for a in rot]
    for p in o.data.polygons: p.use_smooth=True
    o.data.materials.append(m); return o
def text(t,size,d,b,loc,m,par):
    c=bpy.data.curves.new('t','FONT'); c.body=t; c.font=bpy.data.fonts.load('/Users/melik/Desktop/melfi/assets/fonts/inter/Inter-Bold.ttf'); c.size=size; c.align_x='CENTER'; c.align_y='CENTER'; c.extrude=d; c.bevel_depth=b; c.bevel_resolution=5
    o=bpy.data.objects.new('t',c); S.collection.objects.link(o); o.location=loc; o.parent=par; c.materials.append(m); return o
def lira(k,z,m,w=.052,s=1):
    def tube(pts):
        c=bpy.data.curves.new('l','CURVE'); c.dimensions='3D'; c.bevel_depth=w; c.bevel_resolution=8
        sp=c.splines.new('POLY'); sp.points.add(len(pts)-1)
        for q,(x,y) in zip(sp.points,pts): q.co=(x*s,y*s,0,1)
        o=bpy.data.objects.new('l',c); S.collection.objects.link(o); o.parent=k; o.location=(0,0,z); c.materials.append(m)
        for x,y in (pts[0],pts[-1]): ball(w,m,k,(x*s,y*s,z))
    tube([(-.1,.36),(-.1,-.22)]+[(-.02+.33*math.sin(t),-.02-.31*math.cos(t)) for t in [math.radians(d) for d in range(-14,92,6)]])
    tube([(-.27,.0),(.17,.2)]); tube([(-.27,-.16),(.17,.04)])
def coin(loc,rot,par,scale=1,body=COB,ring=MID,sign=WHITE):
    k=group(loc,rot,par,scale)
    lathe([(0,-.16),(.6,-.16),(.72,-.13),(.76,0),(.72,.13),(.6,.16),(0,.16)],body,k,rot=(90,0,0),sub=2)
    torus(.6,.045,ring,k,(0,0,.155),(0,0,0)); lira(k,.2,sign); return k
def tree(o):
    out=[o]
    for c in bpy.data.objects:
        if c.parent==o: out+=tree(c)
    return out
def ccard(par,loc,rot,body,stripe,chip,sc=1):
    c=group(loc,rot,par,sc); slab(3.5,2.25,.2,.32,.085,(0,0,0),body,c)
    slab(3.5,.42,.05,.02,.02,(0,.55,.095),stripe,c); slab(.62,.46,.1,.13,.045,(-1.15,-.3,.12),chip,c)
    slab(.9,.14,.06,.07,.028,(.95,-.72,.11),stripe,c); slab(.5,.14,.06,.07,.028,(-1.2,-.78,.11),stripe,c); return c
ortho=0
name,layer=(which.split(':')+[''])[:2]
if name=='hero':
    root=group((0,-.05,0),(0,0,0)); root.scale=(.8,.8,.8)
    kart=ccard(root,(-1.75,1.25,-1.7),(6,24,17),MID,PALE,WHITE,.98)
    g=group((.1,-.1,0),(15,-23,6),root)
    slab(4.5,4.2,.62,.62,.2,(0,0,0),WHITE,g); slab(4.5,1.0,.7,.46,.2,(0,1.62,.03),PALE,g)
    for x in (-1.2,1.2): slab(.3,.9,.3,.15,.14,(x,2.08,.42),WHITE,g)
    for r in range(4):
        for c in range(5):
            if r==3 and c==4: continue
            i=r*5+c
            # Days that passed are pressed in, those to come stand out.
            past=i<12
            slab(.56,.44,.12 if past else .22,.17,.05 if past else .08,(-1.64+c*.82,.72-r*.66,.32 if past else .37),MID if past else PALE,g)
    k=coin((1.72,-1.42,.86),(-4,12,-8),g,1.12)
    a=coin((-2.5,-1.75,1.3),(18,34,12),root,.62,WHITE,PALE,COB)
    b=coin((2.75,1.75,.4),(-14,-32,-16),root,.46,WHITE,PALE,COB)
    parts={'kart':kart,'takvim':g,'para':k,'a':a,'b':b}
    if layer:
        show=set(tree(parts[layer]))-(set(tree(k)) if layer=='takvim' else set())
        for o in bpy.data.objects:
            if o.type in('MESH','CURVE','FONT') and o not in show: o.visible_camera=False
elif name in('zil','son'):
    def bell(par,loc,rot,sc):
        g=group(loc,rot,par); g.scale=(1.06*sc,.88*sc,1.06*sc)
        lathe([(0,1.42),(.32,1.4),(.68,1.24),(.9,.92),(.98,.45),(1.03,-.1),(1.14,-.55),(1.36,-.86),(1.5,-1.0),(1.52,-1.17),(1.44,-1.3),(1.3,-1.33),(1.18,-1.22),(.98,-.9),(.85,0),(.5,.9),(0,1.05)],WHITE,g)
        torus(1.07,.07,PALE,g,(0,-.28,0),(90,0,0)); ball(.27,PALE,g,(0,1.56,0),(1,1.1,1)); ball(.42,MID,g,(0,-1.42,0),(1,1.1,1)); return g
    if name=='zil': g=bell(None,(0,0,0),(-20,0,14),1.12)
    else:
        root=group((0,0,0),(0,0,0)); root.scale=(.455,.455,.455)
        kart=ccard(root,(-4.15,1.25,-1.9),(6,24,15),MID,PALE,WHITE,1.05)
        t=group((-2.75,-.35,.1),(13,18,7),root,.86)
        slab(4.5,4.2,.62,.62,.2,(0,0,0),WHITE,t); slab(4.5,1.0,.7,.46,.2,(0,1.62,.03),PALE,t)
        for x in (-1.2,1.2): slab(.3,.9,.3,.15,.14,(x,2.08,.42),WHITE,t)
        # Month end: every day has passed but the last.
        for i in range(20):
            r,c=divmod(i,5); last=i==19
            slab(.56,.44,.22 if last else .12,.17,.08 if last else .05,(-1.64+c*.82,.72-r*.66,.37 if last else .32),COB if last else PALE,t)
        l=group((1.3,.75,-3.6),(18,-14,-2),root,1.2)
        slab(3.9,2.62,.2,.26,.09,(0,.62,-1.1),PALE,l,(-10,0,0)); slab(3.56,2.28,.06,.16,.028,(0,.64,-.985),WHITE,l,(-10,0,0))
        slab(4.1,2.5,.24,.3,.11,(0,-.82,.2),PALE,l,(-90,0,0)); slab(3.3,1.15,.04,.12,.018,(0,-.69,-.15),MID,l,(-90,0,0)); slab(1.15,.62,.04,.1,.018,(0,-.69,.95),WHITE,l,(-90,0,0))
        q=group((0,.64,-.94),(-10,0,0),l)
        for i,h in enumerate((1.5,.9,1.2,.55,1.0)): slab(.34,h,.14,.15,.06,(-1.12+i*.56,-.8+h/2,.02),COB if i==4 else PALE,q)
        z=bell(root,(4.3,.1,.3),(-20,0,-13),.98)
        p1=coin((-.55,-1.75,1.6),(-4,14,-8),root,.95)
        p2=coin((5.35,2.1,-.6),(14,-30,12),root,.5,WHITE,PALE,COB)
        p3=coin((-5.35,-1.6,.6),(18,34,12),root,.55,WHITE,PALE,COB)
        parts={'kart':[kart],'takvim':[t],'laptop':[l],'zil':[z],'para':[p1],'paralar':[p2,p3]}
        if layer:
            show=set(sum((tree(o) for o in parts[layer]),[]))
            for o in bpy.data.objects:
                if o.type in('MESH','CURVE','FONT') and o not in show: o.visible_camera=False
elif name in('yaprak','kart'):
    ortho=1
    if name=='yaprak':
        full=layer=='dolu'; g=group((0,0,0),(10,-24,3))
        slab(2.5,2.9,.5,.46,.17,(0,0,0),COB if full else WHITE,g)
        slab(2.5,.82,.57,.38,.17,(0,1.04,.02),DEEP if full else PALE,g)
        for x in (-.62,.62): slab(.22,.62,.22,.11,.1,(x,1.42,.34),WHITE,g)
    else: g=ccard(None,(0,0,0),(14,-26,7),COB,DEEP,WHITE,1)
    bpy.context.view_layer.update(); R=g.matrix_world.to_3x3(); print('MATRIX',name,json.dumps([round(v,5) for v in (R[0][0],-R[1][0],-R[0][1],R[1][1])]),'Z',[round(R[0][2],5),round(R[1][2],5)])
cam=bpy.data.cameras.new('c'); cam.lens=85; co=bpy.data.objects.new('c',cam); S.collection.objects.link(co); co.location=(0,0,13.2); S.camera=co
def area(loc,size,e,col=(1,1,1)):
    l=bpy.data.lights.new('l','AREA'); l.size=size; l.energy=e; l.color=col; o=bpy.data.objects.new('l',l); S.collection.objects.link(o); o.location=loc; o.rotation_euler=(-Vector(loc)).to_track_quat('-Z','Y').to_euler()
area((-4.5,6.5,6),4.5,620); area((6,1,5),5,170,(.86,.91,1)); area((0,-6,4),6,90,(.8,.87,1)); area((2,5,-5),4,260)
w=bpy.data.worlds.new('w'); S.world=w; w.use_nodes=True; bg=w.node_tree.nodes.get('Background') or w.node_tree.nodes.new('ShaderNodeBackground'); bg.inputs[0].default_value=(.9,.94,1,1); bg.inputs[1].default_value=.55
S.render.engine='CYCLES'; S.cycles.samples=samples; S.cycles.use_denoising=True
try:
    pr=bpy.context.preferences.addons['cycles'].preferences; pr.compute_device_type='METAL'; pr.get_devices(); [setattr(d,'use',True) for d in pr.devices]; S.cycles.device='GPU'
except Exception as e: print('cpu',e)
S.render.film_transparent=True; S.view_settings.view_transform='Standard'; S.render.resolution_x=S.render.resolution_y=px; S.render.image_settings.file_format='PNG'; S.render.image_settings.color_mode='RGBA'; S.render.filepath=out
if ortho: cam.type='ORTHO'; cam.ortho_scale=3.3 if name=='yaprak' else 3.9
if name=='hero': S.render.resolution_x=int(px*1.12)
if name=='son': S.render.resolution_y=int(px*.5)
bpy.ops.render.render(write_still=True)
