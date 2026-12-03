import bpy,sys,json,mathutils
from mathutils.geometry import convex_hull_2d
bpy.ops.wm.open_mainfile(filepath=sys.argv[1])
s=bpy.context.scene
cam=s.camera
print("CAM",cam.data.type,cam.data.ortho_scale,tuple(cam.location),s.render.resolution_x)
dg=bpy.context.evaluated_depsgraph_get()
skip_coll={'Arena_Ground','Arena_Lines'}
out=[]
for o in s.objects:
    if o.parent is not None: continue
    if o.type not in ('MESH','EMPTY'): continue
    if set(c.name for c in o.users_collection)&skip_coll: continue
    if 'Manhole' in o.name or 'ArmGrp' in o.name: continue
    pts=[];zmax=0
    for d in [o]+list(o.children_recursive):
        if d.type!='MESH' or d.hide_render: continue
        if 'Light' in d.name: continue
        e=d.evaluated_get(dg);m=e.to_mesh()
        for v in m.vertices:
            w=d.matrix_world@v.co
            pts.append((w.x,w.y));zmax=max(zmax,w.z)
        e.to_mesh_clear()
    if not pts: continue
    idx=convex_hull_2d(pts)
    hull=[pts[i] for i in idx]
    out.append({"name":o.name,"h":round(zmax,2),"hull":[[round(x,3),round(y,3)] for x,y in hull]})
json.dump({"ortho":cam.data.ortho_scale,"cam":list(cam.location),"objs":out},open(sys.argv[2],'w'))
print(len(out))
from collections import Counter
print(Counter(o['name'].split('_')[0] for o in out))
