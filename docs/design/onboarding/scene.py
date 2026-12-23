"""Draws the first launch's 3D objects (takvim, zil, cihaz), one transparent PNG a
run, with Blender's Python module. See README.md beside this file.

  python scene.py NAME OUT.png PIXELS SAMPLES
"""
import bpy, sys, math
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
if which=='takvim':
    g=group(rot=(16,-24,5))
    slab(3.5,3.4,.62,.62,.2,(0,0,0),WHITE,g)
    slab(3.5,.98,.7,.46,.2,(0,1.22,.03),PALE,g)
    for x in (-.85,.85):
        slab(.3,.86,.3,.15,.14,(x,1.66,.42),WHITE,g)
    for r in range(3):
        for c in range(4):
            if r==2 and c>=2: continue
            slab(.5,.42,.2,.17,.08,(-1.11+c*.74,.38-r*.66,.36),PALE,g)
    k=group((.98,-1.0,.72),(-4,10,-8),g)
    lathe([(0,-.16),(.6,-.16),(.72,-.13),(.76,0),(.72,.13),(.6,.16),(0,.16)],COB,k,rot=(90,0,0),sub=2)
    torus(.6,.045,MID,k,(0,0,.155),(0,0,0))
    def tube(pts,z=.2):
        c=bpy.data.curves.new('l','CURVE'); c.dimensions='3D'; c.bevel_depth=.052; c.bevel_resolution=8; c.use_fill_caps=True
        sp=c.splines.new('POLY'); sp.points.add(len(pts)-1)
        for q,(x,y) in zip(sp.points,pts): q.co=(x,y,0,1)
        o=bpy.data.objects.new('l',c); S.collection.objects.link(o); o.parent=k; o.location=(0,0,z); c.materials.append(WHITE)
        for x,y in (pts[0],pts[-1]): ball(.052,WHITE,k,(x,y,z))
    tube([(-.1,.36),(-.1,-.22)]+[(-.02+.33*math.sin(t)-.0,-.02-.31*math.cos(t)) for t in [math.radians(d) for d in range(-14,92,6)]])
    tube([(-.27,.0),(.17,.2)]); tube([(-.27,-.16),(.17,.04)])
if which=='zil':
    c=group((.75,.5,-1.5),(8,-20,-14)); slab(3.5,2.25,.24,.34,.1,(0,0,0),WHITE,c)
    slab(3.5,.42,.05,.02,.02,(0,.52,.115),PALE,c); slab(.62,.46,.1,.13,.045,(-1.15,-.42,.14),COB,c); slab(.9,.16,.06,.08,.03,(.95,-.6,.13),PALE,c)
    g=group((-.3,.12,.5),(-20,0,14)); g.scale=(1.06,.88,1.06)
    lathe([(0,1.42),(.32,1.4),(.68,1.24),(.9,.92),(.98,.45),(1.03,-.1),(1.14,-.55),(1.36,-.86),(1.5,-1.0),(1.52,-1.17),(1.44,-1.3),(1.3,-1.33),(1.18,-1.22),(.98,-.9),(.85,0),(.5,.9),(0,1.05)],COB,g)
    ball(.27,COB,g,(0,1.56,0),(1,1.1,1)); ball(.42,COB,g,(0,-1.42,0),(1,1.1,1))
if which=='cihaz':
    g=group((-.6,.28,-.7),(20,16,-2))
    slab(3.9,2.62,.2,.26,.09,(0,.62,-1.1),COB,g,(-10,0,0)); slab(3.56,2.28,.06,.16,.028,(0,.64,-.985),WHITE,g,(-10,0,0))
    slab(4.1,2.5,.24,.3,.11,(0,-.82,.2),COB,g,(-90,0,0)); slab(3.3,1.15,.04,.12,.018,(0,-.69,-.15),DEEP,g,(-90,0,0)); slab(1.15,.62,.04,.1,.018,(0,-.69,.95),MID,g,(-90,0,0))
    s=group((0,.64,-.94),(-10,0,0),g)
    for i,h in enumerate((1.5,.9,1.2,.55,1.0)):
        slab(.34,h,.14,.15,.06,(-1.12+i*.56,-.8+h/2,.02),COB if i==4 else PALE,s)
    p=group((1.42,-.5,1.2),(8,-20,-5)); slab(1.42,2.72,.26,.32,.11,(0,0,0),COB,p); slab(1.2,2.48,.06,.22,.028,(0,0,.125),WHITE,p)
    for i,h in enumerate((1.05,.63,.84,.38,.7)):
        slab(.16,h,.1,.075,.04,(-.4+i*.2,-.35+h/2,.16),COB if i==4 else PALE,p)
    slab(.72,.16,.08,.075,.035,(-.12,-.72,.16),PALE,p); slab(.42,.05,.04,.02,.015,(0,1.08,.15),PALE,p)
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
bpy.ops.render.render(write_still=True)
