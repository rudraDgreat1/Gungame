# Faster: 16 instances of the character (one per aim direction) in a 4x4 grid,
# one render per animation frame. Output /tmp/tiltgrid/<name>_<frame>.png (640x640)
import bpy, math, os, sys, time
from mathutils import Euler, Vector
bpy.ops.wm.open_mainfile(filepath='/tmp/chars/gungame_characters.blend')
sc=bpy.context.scene
ALL=['Arya','Vinay','Anagh','Abhyudeet','Tan','Smit','Aryan','Rudransh']
NAMES=[n for n in ALL if n in sys.argv[1:]] or ALL
OUT='/tmp/tiltgrid'; os.makedirs(OUT,exist_ok=True)
PITCH=math.radians(float(os.environ.get('PITCH','55'))); K=math.cos(PITCH); H=math.sin(PITCH)
CELL=192; PXM=96.0; CM=CELL/PXM; N=4
sc.render.engine='BLENDER_EEVEE'
sc.render.film_transparent=True
sc.render.resolution_x=sc.render.resolution_y=CELL*N
sc.render.resolution_percentage=100
sc.render.image_settings.file_format='PNG'
sc.render.image_settings.color_mode='RGBA'
sc.eevee.taa_render_samples=16
try: sc.view_settings.view_transform='Standard'
except: pass
vl=bpy.context.view_layer
def lc(name, layer=vl.layer_collection):
    if layer.name==name: return layer
    for c in layer.children:
        r=lc(name,c)
        if r: return r
lc('_Preview').exclude=True
for m in ALL: lc(m).exclude=True
sun=bpy.data.lights.new('GameSun','SUN'); sun.energy=3.2; sun.angle=math.radians(8)
so=bpy.data.objects.new('GameSun',sun); sc.collection.objects.link(so); so.rotation_euler=Euler((0.49,-0.31,0),'XYZ')
fill=bpy.data.lights.new('GameFill','SUN'); fill.energy=1.1; fill.color=(0.8,0.85,1.0)
fo=bpy.data.objects.new('GameFill',fill); sc.collection.objects.link(fo); fo.rotation_euler=(0.6,0,0)
if sc.world is None: sc.world=bpy.data.worlds.new('W')
sc.world.use_nodes=True
bg=sc.world.node_tree.nodes.get('Background')
if bg: bg.inputs[0].default_value=(0.25,0.25,0.3,1); bg.inputs[1].default_value=0.6
cam=bpy.data.cameras.new('GameCam'); cam.type='ORTHO'; cam.ortho_scale=CM*N
co=bpy.data.objects.new('GameCam',cam); sc.collection.objects.link(co); sc.camera=co
for o in bpy.data.objects:
    if o.name.endswith('_NeonRing'): o.hide_render=True
CENTER_Z=0.6
# grid origin far from the source characters
O=Vector((100,100,0))
up=Vector((0,K,H))
target=O+Vector((0,0,CENTER_Z))
co.location=target+Vector((0,-20*H,20*K)); co.rotation_euler=(PITCH,0,0)
def cell_pos(d):
    cx=(d%N)-(N-1)/2; cy=(d//N)-(N-1)/2      # screen cell offset (cy down)
    return O+Vector((cx*CM, -cy*CM/K, 0))
for n in NAMES:
    col=bpy.data.collections[n]; root=bpy.data.objects[n]; rig=bpy.data.objects[n+'_Rig']
    col.instance_offset=Vector((root.location.x,root.location.y,0))
    base=root.rotation_euler.z
    inst=[]
    for d in range(16):
        a=d*math.tau/16.0
        e=bpy.data.objects.new(f'I_{n}_{d}',None); sc.collection.objects.link(e)
        e.instance_type='COLLECTION'; e.instance_collection=col
        e.location=cell_pos(d); e.rotation_euler=(0,0,-(a+math.pi/2))
        inst.append(e)
    ad=rig.animation_data; t=time.time()
    for kind,frames in [('walk',[1,4,7,10,13,16,19,22]),('idle',[1])]:
        act=bpy.data.actions[f'{n}_{kind.capitalize()}']
        ad.action=act
        try: ad.action_slot=act.slots[0]
        except Exception: pass
        for i,f in enumerate(frames):
            sc.frame_set(f)
            idx=i if kind=='walk' else 8
            sc.render.filepath=f'{OUT}/{n.lower()}_{idx}.png'
            bpy.ops.render.render(write_still=True)
    for e in inst: bpy.data.objects.remove(e)
    print('done',n,round(time.time()-t),flush=True)
