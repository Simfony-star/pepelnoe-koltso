import bpy
from mathutils import Vector
import os

ROOT = r"C:\Users\Simfony\Desktop\ms"
p = os.path.join(ROOT, "assets", "models", "harvester_0.glb")
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=p)
objs = list(bpy.data.objects)
print("TOTAL", len(objs))
names = {o.name for o in objs}
for o in objs:
    par = o.parent.name if o.parent else None
    if o.parent is not None and o.parent.name not in names:
        print("DANGLING", o.name, par)
# reachability
roots = [o for o in objs if o.parent is None]
print("ROOTS", [o.name for o in roots])
seen = set()


def walk(o):
    if o.name in seen:
        print("DUP-REACH", o.name)
        return
    seen.add(o.name)
    for c in [x for x in objs if x.parent == o]:
        walk(c)


for r in roots:
    walk(r)
print("REACHED", len(seen), "OF", len(objs))
print("UNREACHED", sorted(names - seen))
for n in sorted(names - seen):
    o = bpy.data.objects[n]
    print("  ", n, "type=", o.type, "parent=", o.parent.name if o.parent else None,
          "in_scene=", n in bpy.context.scene.objects,
          "users_collection=", [c.name for c in o.users_collection])
print("SCENE OBJECTS", len(bpy.context.scene.objects))
print("DATA OBJECTS", len(bpy.data.objects))
print("MESHES", len(bpy.data.meshes), "ARMATURES", len(bpy.data.armatures))
