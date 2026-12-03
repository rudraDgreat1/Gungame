import bpy,sys,json,math,random,time
from mathutils import Vector
src,outdir,outblend=sys.argv[1],sys.argv[2],sys.argv[3]
bpy.ops.wm.open_mainfile(filepath=src)
s=bpy.context.scene;r=s.render
random.seed(7)
cars=[o for o in s.objects if o.parent is None and o.name.startswith('Car_Parked')]
coll=bpy.data.collections.new('Cars_Broken');s.collection.children.link(coll)

def matcopy(m,kind):
    n=m.copy();n.name=m.name+'_Broken'
    if n.use_nodes:
        for nd in n.node_tree.nodes:
            if nd.type=='BSDF_PRINCIPLED':
                bc=nd.inputs['Base Color']
                if kind=='paint':
                    c=bc.default_value; bc.default_value=(c[0]*0.35+0.03,c[1]*0.32+0.025,c[2]*0.3+0.02,1)
                    nd.inputs['Roughness'].default_value=0.85
                    if 'Metallic' in nd.inputs: nd.inputs['Metallic'].default_value=0.1
                elif kind=='glass':
                    bc.default_value=(0.015,0.017,0.02,1); nd.inputs['Roughness'].default_value=0.95
                    if 'Transmission Weight' in nd.inputs: nd.inputs['Transmission Weight'].default_value=0
                    if 'Alpha' in nd.inputs: nd.inputs['Alpha'].default_value=1
                elif kind=='lamp':
                    bc.default_value=(0.03,0.03,0.03,1)
                    for k in ('Emission Strength',):
                        if k in nd.inputs: nd.inputs[k].default_value=0
                    if 'Emission Color' in nd.inputs: nd.inputs['Emission Color'].default_value=(0,0,0,1)
                elif kind=='tail':
                    bc.default_value=(0.06,0.01,0.01,1)
                    if 'Emission Strength' in nd.inputs: nd.inputs['Emission Strength'].default_value=0
            if nd.type=='EMISSION':
                nd.inputs['Strength'].default_value=0
    return n
cache={}
def damaged(m):
    if m is None: return m
    if m.name in cache: return cache[m.name]
    nm=m.name
    kind='paint' if 'Paint' in nm else 'glass' if 'Glass' in nm else 'lamp' if nm=='Headlight' else 'tail' if nm=='Taillight' else None
    cache[nm]=matcopy(m,kind) if kind else m
    return cache[nm]

def clone(o,parent):
    c=o.copy()
    if o.data: c.data=o.data.copy()
    c.name=o.name+'_Broken'
    coll.objects.link(c)
    c.parent=parent
    if parent: c.matrix_parent_inverse=o.matrix_parent_inverse.copy()
    if c.type=='MESH':
        for i,sl in enumerate(c.material_slots):
            if sl.material: sl.material=damaged(sl.material)
        if c.name.split('_Broken')[0].endswith('_Body') or c.name.split('_Broken')[0].endswith('_Roof'):
            sub=c.modifiers.new('Sub','SUBSURF');sub.subdivision_type='SIMPLE';sub.levels=3;sub.render_levels=3
            tex=bpy.data.textures.new(c.name+'_dent','CLOUDS');tex.noise_scale=0.35
            d=c.modifiers.new('Dents','DISPLACE');d.texture=tex;d.strength=0.14;d.mid_level=0.6
    for ch in o.children: clone(ch,c)
    return c

broken={}
for car in cars:
    b=clone(car,None)
    b.rotation_euler.x+=0.035; b.rotation_euler.y+=-0.03; b.rotation_euler.z+=0.04
    # debris: glass and metal bits around the car
    fwd=car.matrix_world.to_3x3()@Vector((1,0,0)); fwd.z=0; fwd.normalize()
    for i in range(14):
        bpy.ops.mesh.primitive_cube_add(size=1)
        d=bpy.context.active_object
        for cl in d.users_collection: cl.objects.unlink(d)
        coll.objects.link(d)
        sz=random.uniform(0.05,0.16)
        d.scale=(sz,sz*random.uniform(0.5,1.5),0.02)
        ang=random.uniform(0,2*math.pi); rad=random.uniform(1.3,2.6)
        off=Vector((math.cos(ang),math.sin(ang),0))*rad + fwd*random.uniform(0.3,1.2)
        d.location=car.location+off; d.location.z=0.02
        d.rotation_euler.z=random.uniform(0,6.3)
        m=cache.get('Car_Glass') or bpy.data.materials.new('Debris')
        d.data.materials.append(m if random.random()<0.6 else bpy.data.materials.get('Tire_Rubber') or m)
        d.name=car.name+'_Debris%d'%i
        d.parent=b; d.matrix_parent_inverse=b.matrix_world.inverted()
    broken[car.name]=b

def set_hidden(root,h):
    for o in [root]+list(root.children_recursive):
        o.hide_render=h; o.hide_viewport=h

S=60.0
r.resolution_percentage=50
r.use_border=True; r.use_crop_to_border=True
regions={}
dg=bpy.context.evaluated_depsgraph_get()
for car in cars:
    pts=[]
    for o in [car]+list(car.children_recursive):
        if o.type=='MESH':
            for c in o.bound_box:
                w=o.matrix_world@Vector(c); pts.append((w.x,w.y))
    x0=min(p[0] for p in pts)-1.6;x1=max(p[0] for p in pts)+1.6;y0=min(p[1] for p in pts)-1.6;y1=max(p[1] for p in pts)+1.6
    # snap to the 2400 px grid
    px0=math.floor((x0+30)/S*2400);px1=math.ceil((x1+30)/S*2400)
    py0=math.floor((30-y1)/S*2400);py1=math.ceil((30-y0)/S*2400)
    regions[car.name]=(px0,py0,px1,py1)

def render(name):
    for car in cars:
        px0,py0,px1,py1=regions[car.name]
        r.border_min_x=px0/2400;r.border_max_x=px1/2400
        r.border_min_y=1-py1/2400;r.border_max_y=1-py0/2400
        r.filepath='%s/%s_%s.png'%(outdir,car.name,name)
        t=time.time();bpy.ops.render.render(write_still=True);print('rendered',car.name,name,round(time.time()-t,1),flush=True)

for car in cars: set_hidden(broken[car.name],True)
render('intact')
for car in cars:
    set_hidden(car,True); set_hidden(broken[car.name],False)
render('broken')
json.dump(regions,open(outdir+'/regions.json','w'))

# ---- leave the saved copy in a useful state:
# intact cars visible with bright headlights + spot lights, broken versions in a hidden collection
for car in cars: set_hidden(car,False); set_hidden(broken[car.name],True)
coll.hide_render=True; coll.hide_viewport=True
hl=bpy.data.materials.get('Headlight')
if hl and hl.use_nodes:
    for nd in hl.node_tree.nodes:
        if nd.type=='BSDF_PRINCIPLED':
            if 'Emission Color' in nd.inputs: nd.inputs['Emission Color'].default_value=(1,0.93,0.75,1)
            if 'Emission Strength' in nd.inputs: nd.inputs['Emission Strength'].default_value=25
        if nd.type=='EMISSION': nd.inputs['Strength'].default_value=25
lights_coll=bpy.data.collections.new('Car_Headlights');s.collection.children.link(lights_coll)
for car in cars:
    for h in [c for c in car.children_recursive if c.type=='MESH' and any(m and m.name=='Headlight' for m in c.data.materials)]:
        ld=bpy.data.lights.new(h.name+'_Beam','SPOT');ld.energy=600;ld.spot_size=math.radians(45);ld.spot_blend=0.6;ld.color=(1,0.93,0.75)
        lo=bpy.data.objects.new(h.name+'_Beam',ld);lights_coll.objects.link(lo)
        fwd=car.matrix_world.to_3x3()@Vector((1,0,0));fwd.normalize()
        lo.location=h.matrix_world.translation+fwd*0.1
        lo.rotation_euler=(fwd.to_track_quat('-Z','Y')@__import__('mathutils').Quaternion((1,0,0),math.radians(-12))).to_euler()
r.use_border=False;r.resolution_percentage=100
bpy.ops.wm.save_as_mainfile(filepath=outblend)
print('SAVED',outblend)
