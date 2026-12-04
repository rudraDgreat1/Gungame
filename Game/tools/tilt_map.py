# Render the Alley Arena from the tilted game camera.
# Outputs in /tmp/tilt/: bg.png (intact cars), bg_broken.png (wrecks),
# alpha.png / alpha_broken.png (props only, ground held out), meta.json
import bpy, math, sys, json, os, time
from mathutils import Vector
OUT='/tmp/tilt'; os.makedirs(OUT, exist_ok=True)
import os as _o
PITCH_DEG=float(_o.environ.get('PITCH','55')); PITCH=math.radians(PITCH_DEG); K=math.cos(PITCH); H=math.sin(PITCH)
PXM=float(_o.environ.get('PXM','48')); HALF=30.0; TOP=4.0*H
which=sys.argv[1:] or ['bg','bg_broken','alpha','alpha_broken']
bpy.ops.wm.open_mainfile(filepath='/tmp/broken/alley_arena_cars.blend')
sc=bpy.context.scene; r=sc.render
cam=sc.camera
up=Vector((0,K,H)); d=60.0
cam.location=Vector((0,-d*H,d*K))+up*(TOP/2); cam.rotation_euler=(PITCH,0,0)
cam.data.type='ORTHO'; cam.data.ortho_scale=2*HALF; cam.data.clip_end=500
r.resolution_x=int(2*HALF*PXM); r.resolution_y=int(round((2*HALF*K+TOP)*PXM)); r.resolution_percentage=100
json.dump({'pitch':PITCH_DEG,'K':K,'H':H,'pxm':PXM,'top_px':TOP*PXM,'w':r.resolution_x,'h':r.resolution_y},open(OUT+'/meta.json','w'))
vl=bpy.context.view_layer
def lc(name, layer=vl.layer_collection):
    if layer.name==name: return layer
    for c in layer.children:
        x=lc(name,c)
        if x: return x
intact=[o for o in sc.objects if o.parent is None and o.name.startswith('Car_Parked') and not o.name.endswith('_Broken')]
def tree(o):
    yield o
    for c in o.children: yield from tree(c)
beam=lambda o: o is not None and '_Beam' in o.name
orig={o.name:o.hide_render for car in intact for o in tree(car)}
def set_cars(broken):
    bc=bpy.data.collections['Cars_Broken']; bc.hide_render = not broken; bc.hide_viewport = not broken
    lc('Cars_Broken').exclude = not broken
    for o in [x for x in bpy.data.objects if bc.name in [c.name for c in x.users_collection]]:
        if o is not None:
            o.hide_render = (not broken) or beam(o); o.hide_viewport = o.hide_render
    for car in intact:
        for o in tree(car): o.hide_render = True if broken else orig[o.name]
    lh=lc('Car_Headlights')
    if lh: lh.exclude = True   # beams are drawn by the game (CarLights)
def set_alpha(on):
    r.film_transparent=on
    for n in ('Arena_Ground','Arena_Lines'):
        x=lc(n)
        if x: x.holdout=on
    sc.eevee.taa_render_samples = 4 if on else base_samples
base_samples=sc.eevee.taa_render_samples
print('samples',base_samples,'res',r.resolution_x,r.resolution_y)
r.image_settings.file_format='PNG'; r.image_settings.color_mode='RGBA'
from bpy_extras.object_utils import world_to_camera_view
def car_border(car):
    pts=[]
    for o in tree(car):
        if o.type=='MESH':
            for c in o.bound_box: pts.append(o.matrix_world@Vector(c))
    cx=sum(p.x for p in pts)/len(pts); cy=sum(p.y for p in pts)/len(pts)
    for dx in (-3.5,3.5):
        for dy in (-3.5,3.5): pts.append(Vector((cx+dx,cy+dy,0)))
    uv=[world_to_camera_view(sc,cam,p) for p in pts]
    return (max(0,min(u.x for u in uv)),min(1,max(u.x for u in uv)),max(0,min(u.y for u in uv)),min(1,max(u.y for u in uv)))
if 'bg_broken_cars' in which:
    set_cars(True); set_alpha(False)
    bpy.context.view_layer.update()
    r.use_border=True; r.use_crop_to_border=False
    for i,car in enumerate(intact):
        if '_Beam' in car.name: continue
        b=car_border(car); print('border',car.name,[round(v,3) for v in b],flush=True)
        if b[1]-b[0]<0.01 or b[3]-b[2]<0.01: continue
        r.border_min_x,r.border_max_x,r.border_min_y,r.border_max_y=b
        r.filepath=OUT+'/bgb_%s.png'%car.name
        t=time.time(); bpy.ops.render.render(write_still=True); print('JOB car',car.name,round(time.time()-t),flush=True)
    r.use_border=False
    which=[w for w in which if w!='bg_broken_cars']
if 'debug' in which:
    set_cars(True)
    bc=bpy.data.collections['Cars_Broken']; L=lc('Cars_Broken')
    print('DBG coll', bc.hide_render, bc.hide_viewport, L.exclude, L.hide_viewport, L.holdout, L.indirect_only, [c.name for c in bpy.data.collections if bc.name in [x.name for x in c.children]], bc.name in [c.name for c in sc.collection.children])
    for o in list(bc.objects)[:4]:
        print('DBG', o.name, o.hide_render, o.hide_viewport, o.hide_get(), o.visible_get(), o.location[:], o.type, o.users_collection[0].name)
    dg=bpy.context.evaluated_depsgraph_get(); dg.update()
    names=[i.object.name for i in dg.object_instances]
    print('DBG evaluated broken', sum(1 for n in names if n.endswith('_Broken')), 'total', len(names))
    ob=bpy.data.objects['Car_Parked_B.003_Body_Broken'] if 'Car_Parked_B.003_Body_Broken' in bpy.data.objects else None
    print('DBG body', ob and (ob.matrix_world.translation[:], ob.dimensions[:], ob.parent and ob.parent.name, [m.type for m in ob.modifiers]))
    which=[]
for job in which:
    set_cars('broken' in job); set_alpha(job.startswith('alpha'))
    r.filepath=OUT+'/'+job+'.png'
    t=time.time(); bpy.ops.render.render(write_still=True); print('JOB',job,round(time.time()-t))
