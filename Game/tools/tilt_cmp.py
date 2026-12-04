# Comparison renders: python3 tilt_cmp.py <pitch_deg> <ortho|persp> <out>
import bpy, math, sys
from mathutils import Vector
pitch=float(sys.argv[1]); mode=sys.argv[2]; out=sys.argv[3]
bpy.ops.wm.open_mainfile(filepath='/tmp/broken/alley_arena_cars.blend')
sc=bpy.context.scene
vl=bpy.context.view_layer
def lc(name, layer=vl.layer_collection):
    if layer.name==name: return layer
    for c in layer.children:
        x=lc(name,c)
        if x: return x
if lc('Car_Headlights'): lc('Car_Headlights').exclude=True
with bpy.data.libraries.load('/tmp/chars/gungame_characters.blend', link=False) as (src, dst):
    dst.collections=[c for c in src.collections if c in ('Arya','Tan')]
for name,pos,yaw in [('Arya',(-4,-3),0.6),('Tan',(5,4),3.6)]:
    c=bpy.data.collections[name]; sc.collection.children.link(c)
    for o in bpy.data.objects:
        if o.name.endswith('_NeonRing'): o.hide_render=True
    root=bpy.data.objects[name]
    e=bpy.data.objects.new('H_'+name,None); sc.collection.objects.link(e)
    e.location=(pos[0],pos[1],0); e.scale=(2.29,)*3; e.rotation_euler.z=yaw
    root.location=(0,0,0); root.parent=e
P=math.radians(pitch); K=math.cos(P); H=math.sin(P)
cam=sc.camera; target=Vector((0,0,0))
if mode=='ortho':
    d=80; cam.data.type='ORTHO'; cam.data.ortho_scale=46.25
else:
    cam.data.type='PERSP'; cam.data.lens=35; cam.data.sensor_width=36; cam.data.sensor_fit='HORIZONTAL'
    # distance so the centre row shows ~46 m across
    d=46.25/2/math.tan(math.atan(18/35))
cam.location=target+Vector((0,-d*H,d*K)); cam.rotation_euler=(P,0,0); cam.data.clip_end=1000
r=sc.render; r.resolution_x=1440; r.resolution_y=900; r.resolution_percentage=100
sc.eevee.taa_render_samples=32
r.filepath=out
bpy.ops.render.render(write_still=True)
print('DONE',out)
