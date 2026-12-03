import bpy,sys,json,re
bpy.ops.wm.open_mainfile(filepath=sys.argv[1])
S=32.0
out=[]
for o in bpy.context.scene.objects:
    if o.parent is None and o.name.startswith('Car'):
        heads=[c for c in o.children_recursive if c.type=='MESH' and any(m and m.name=='Headlight' for m in c.data.materials)]
        fwd=o.matrix_world.to_3x3()@__import__('mathutils').Vector((1,0,0))
        pts=[]
        for h in heads:
            w=h.matrix_world.translation
            pts.append(((w.x+30)*S,(30-w.y)*S))
        out.append({"name":o.name,"lights":pts,"dir":(fwd.x,-fwd.y)})
json.dump(out,open('/tmp/cars.json','w'))
for c in out: print(c['name'],len(c['lights']),[tuple(round(v) for v in p) for p in c['lights']],tuple(round(v,2) for v in c['dir']))
