"""Headless: raw_screamer_back.glb -> static DirectX .X mesh in Bip01_Spine1 bone space (vanilla static-clothes format).
blender -b -P screamer_back_to_x.py -- <in.glb> <out.X> <out_tex.png> <width> <tris> <out_offset>
Bone frame measured from vanilla models_X/Female_Skirt.x: bone +X = up the spine, +Y = character's left, +Z = forward,
so the back is bone -Z. glb: X=width, Y=depth (spine ridge faces -Y = outward), Z=height.
"""
import bpy, sys
a = sys.argv[sys.argv.index('--') + 1:]
src, dst, tex = a[0], a[1], a[2]
width, tris, embed = float(a[3]), int(a[4]), float(a[5])
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
ob = [o for o in bpy.data.objects if o.type == 'MESH']
bpy.context.view_layer.objects.active = ob[0]
for o in ob: o.select_set(True)
if len(ob) > 1: bpy.ops.object.join()
o = bpy.context.view_layer.objects.active
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
n = len(o.data.polygons)
if n > tris:
    m = o.modifiers.new('d', 'DECIMATE'); m.ratio = tris / n; bpy.ops.object.modifier_apply(modifier=m.name)
me = o.data
me.calc_loop_triangles()
s = width / o.dimensions.x
xs = [v.co.x for v in me.vertices]; zs = [v.co.z for v in me.vertices]
cx = (min(xs) + max(xs)) / 2; cz = (min(zs) + max(zs)) / 2
# glb (x,y,z) -> bone-local (lx,ly,lz) = (z, x, y)
V = [((v.co.z - cz) * s, (v.co.x - cx) * s, v.co.y * s) for v in me.vertices]
# align the CORE plate (central strip), not the farthest tentacle tip, with the back surface
core = sorted(p[2] for p in V if abs(p[1]) < 0.12 * width)
core_back = core[int(len(core) * 0.9)] if core else max(p[2] for p in V)
shift = -embed - core_back
print("INFO z all", round(min(p[2] for p in V), 3), round(max(p[2] for p in V), 3), "core p90", round(core_back, 3))
V = [(p[0], p[1], p[2] + shift) for p in V]
uvl = me.uv_layers.active.data
# split per-loop so UVs stay exact
verts, uvs, faces = [], [], []
for t in me.loop_triangles:
    f = []
    for li, vi in zip(t.loops, t.vertices):
        f.append(len(verts)); verts.append(V[vi]); u = uvl[li].uv; uvs.append((u.x, 1.0 - u.y))
    faces.append(f)
def normal(p, q, r):
    ux, uy, uz = q[0]-p[0], q[1]-p[1], q[2]-p[2]; vx, vy, vz = r[0]-p[0], r[1]-p[1], r[2]-p[2]
    nx, ny, nz = uy*vz-uz*vy, uz*vx-ux*vz, ux*vy-uy*vx
    l = (nx*nx+ny*ny+nz*nz) ** 0.5 or 1.0
    return (nx/l, ny/l, nz/l)
# double-sided: second copy with reversed winding, so it is visible whichever way the engine culls
N = len(verts)
verts2 = verts + verts; uvs2 = uvs + uvs
faces2 = faces + [[f[0]+N, f[2]+N, f[1]+N] for f in faces]
nrm = [(0, 0, 0)] * (2 * N)
for f in faces:
    nn = normal(verts[f[0]], verts[f[1]], verts[f[2]])
    for i in f: nrm[i] = nn; nrm[i + N] = (-nn[0], -nn[1], -nn[2])
name = "DQ_ScreamerBack"
L = ["xof 0303txt 0032", "", f"Frame {name} {{", "", " FrameTransformMatrix {",
     "  1.000000,0.000000,0.000000,0.000000,0.000000,1.000000,0.000000,0.000000,0.000000,0.000000,1.000000,0.000000,0.000000,0.000000,0.000000,1.000000;;",
     " }", "", f" Mesh {name} {{", f"  {len(verts2)};"]
L += [f"  {x:.6f};{y:.6f};{z:.6f};{',' if i < len(verts2)-1 else ';'}" for i, (x, y, z) in enumerate(verts2)]
L += [f"  {len(faces2)};"]
L += [f"  3;{f[0]},{f[1]},{f[2]}{';,' if i < len(faces2)-1 else ';;'}" for i, f in enumerate(faces2)]
L += ["", "  MeshNormals {", f"   {len(nrm)};"]
L += [f"   {x:.6f};{y:.6f};{z:.6f};{',' if i < len(nrm)-1 else ';'}" for i, (x, y, z) in enumerate(nrm)]
L += [f"   {len(faces2)};"]
L += [f"   3;{f[0]},{f[1]},{f[2]}{';,' if i < len(faces2)-1 else ';;'}" for i, f in enumerate(faces2)]
L += ["  }", "", "  MeshTextureCoords {", f"   {len(uvs2)};"]
L += [f"   {u:.6f};{v:.6f};{',' if i < len(uvs2)-1 else ';'}" for i, (u, v) in enumerate(uvs2)]
L += ["  }", "", "  MeshMaterialList {", "   1;", f"   {len(faces2)};"]
L += [f"   0{',' if i < len(faces2)-1 else ';'}" for i in range(len(faces2))]
L += ["   Material DQ_ScreamerBack_mat {", "    1.000000;1.000000;1.000000;1.000000;;", "    100.000000;", "    0.000000;0.000000;0.000000;;", "    0.000000;0.000000;0.000000;;", "   }", "  }", " }", "}", ""]
open(dst, 'w', newline='\r\n').write("\n".join(L))
img = o.data.materials[0].node_tree.nodes.get('Image Texture').image
img.scale(1024, 1024); img.filepath_raw = tex; img.file_format = 'PNG'; img.save()
print("INFO verts", len(verts2), "faces", len(faces2), "size", [round(v, 3) for v in o.dimensions], "shift", round(shift, 3))
