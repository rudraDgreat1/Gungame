import bpy, math, os
from mathutils import Euler, Vector
bpy.ops.wm.open_mainfile(filepath='/tmp/chars/gungame_characters.blend')
sc=bpy.context.scene
NAMES=['Arya','Vinay','Anagh','Abhyudeet','Tan','Smit','Aryan','Rudransh']
OUT='/tmp/topdown'
sc.render.engine='BLENDER_EEVEE'
sc.render.film_transparent=True
sc.render.resolution_x=sc.render.resolution_y=192
sc.render.resolution_percentage=100
sc.render.image_settings.file_format='PNG'
sc.render.image_settings.color_mode='RGBA'
try: sc.view_settings.view_transform='Standard'
except: pass
# lights: hide preview stuff, add a moon-direction sun + soft top fill
vl=bpy.context.view_layer
def lc(name, layer=vl.layer_collection):
    if layer.name==name: return layer
    for c in layer.children:
        r=lc(name,c)
        if r: return r
lc('_Preview').exclude=True
sun=bpy.data.lights.new('GameSun','SUN'); sun.energy=3.2; sun.angle=math.radians(8)
so=bpy.data.objects.new('GameSun',sun); sc.collection.objects.link(so); so.rotation_euler=Euler((0.49,-0.31,0),'XYZ')
fill=bpy.data.lights.new('GameFill','SUN'); fill.energy=1.1; fill.color=(0.8,0.85,1.0)
fo=bpy.data.objects.new('GameFill',fill); sc.collection.objects.link(fo); fo.rotation_euler=(0,0,0)
if sc.world is None: sc.world=bpy.data.worlds.new('W')
sc.world.use_nodes=True
bg=sc.world.node_tree.nodes.get('Background')
if bg: bg.inputs[0].default_value=(0.25,0.25,0.3,1); bg.inputs[1].default_value=0.6
cam=bpy.data.cameras.new('GameCam'); cam.type='ORTHO'; cam.ortho_scale=2.4
co=bpy.data.objects.new('GameCam',cam); sc.collection.objects.link(co); sc.camera=co
for o in bpy.data.objects:
    if o.name.endswith('_NeonRing'): o.hide_render=True
for n in NAMES:
    for m in NAMES: lc(m).exclude = (m!=n)
    root=bpy.data.objects[n]; rig=bpy.data.objects[n+'_Rig']
    co.location=(root.location.x, root.location.y, 8.0); co.rotation_euler=(0,0,0)
    ad=rig.animation_data
    for kind,frames in [('walk',[1,4,7,10,13,16,19,22]),('idle',[1])]:
        act=bpy.data.actions[f'{n}_{kind.capitalize()}']
        ad.action=act
        try: ad.action_slot=act.slots[0]
        except Exception: pass
        for i,f in enumerate(frames):
            sc.frame_set(f)
            sc.render.filepath=f'{OUT}/{n.lower()}_{kind}_{i}.png'
            bpy.ops.render.render(write_still=True)
    print('done',n,flush=True)
