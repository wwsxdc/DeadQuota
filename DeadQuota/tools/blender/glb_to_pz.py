"""Headless: GLB (Tripo3D) -> PZ world-item FBX + 1024px texture.
blender -b -P glb_to_pz.py -- <in.glb> <out.fbx> <out_texture.png> <longest_side_m> <target_tris> [long_axis=Y]
Conventions copied from vanilla WorldItems (FirstAid_Military / MoneyBox): Z-up, origin at base centre,
long side along Y, raw FBX coordinates in inches (vanilla kit is ~20 units long).
"""
import bpy, sys, math
from mathutils import Vector
a = sys.argv[sys.argv.index('--') + 1:]
src, dst, tex, longest, tris = a[0], a[1], a[2], float(a[3]), int(a[4])
mscale = float(a[5]) if len(a) > 5 else 0.075   # the `scale` used in DeadQuota_Items.txt for this model
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
ob = [o for o in bpy.data.objects if o.type == 'MESH']
bpy.context.view_layer.objects.active = ob[0]
for o in ob: o.select_set(True)
if len(ob) > 1: bpy.ops.object.join()
o = bpy.context.view_layer.objects.active
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
if o.dimensions.x > o.dimensions.y:               # long side -> Y
    o.rotation_euler.z = math.radians(90); bpy.ops.object.transform_apply(rotation=True)
# Calibrated in-game: on-screen size ~ 13.8 * raw * (scale/0.075) / UnitScaleFactor^2 metres. Vanilla files carry UnitScaleFactor 30.48
# (raw ~20), Blender always writes 1.0, so our raw numbers must be ~1/930 of vanilla's: raw = metres / 13.8 * (0.075/scale).
s = (longest / 13.8 * (0.075 / mscale)) / max(o.dimensions); o.scale = (s, s, s); bpy.ops.object.transform_apply(scale=True)
vs = [v.co for v in o.data.vertices]
cx = (min(v.x for v in vs) + max(v.x for v in vs)) / 2; cy = (min(v.y for v in vs) + max(v.y for v in vs)) / 2
for v in o.data.vertices: v.co -= Vector((cx, cy, min(w.z for w in vs)))
n = len(o.data.polygons)
if n > tris:
    bpy.ops.object.mode_set(mode='OBJECT')
    m = o.modifiers.new('d', 'DECIMATE'); m.ratio = tris / n
    bpy.ops.object.modifier_apply(modifier=m.name)
bpy.ops.object.shade_smooth()
print("INFO tris", len(o.data.polygons), "dims", [round(x, 3) for x in o.dimensions])
img = o.data.materials[0].node_tree.nodes.get('Image Texture').image
img.scale(1024, 1024); img.filepath_raw = tex; img.file_format = 'PNG'; img.save()
bpy.ops.export_scene.fbx(filepath=dst, use_selection=True, object_types={'MESH'}, global_scale=1.0,
    apply_unit_scale=False, bake_space_transform=False, axis_forward='-Z', axis_up='Y',
    path_mode='STRIP', mesh_smooth_type='FACE')
