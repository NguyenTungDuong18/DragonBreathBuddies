"""Ảnh duyệt trong Blender, ánh sáng theo LightRig.Looks.SanMocTinh. Cần bản nháp <tên>.pkl của build_boss.py --nhap.
 blender -b --python art/boss/render_boss.py -- <tệp.pkl> <thư mục ra> <góc,góc> [lớp,lớp] [json tư thế của dump_pose.luau]
 Có json: mỗi tư thế một ảnh <tên>-<góc>.png."""
import sys, os, math, json, pickle
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.abspath(os.path.join(HERE, '../..')); sys.path[:0] = [HERE]
import bpy, numpy as np
from mathutils import Matrix, Vector
lin = lambda c: np.where(np.asarray(c) <= .04045, np.asarray(c)/12.92, ((np.clip(c, 0, 1)+.055)/1.055)**2.4)
VIEWS = dict(truoc=((0, -70, 14), (0, 0, 19), 50), ba=((34, -52, 9), (0, -1, 19), 42), sau=((-40, 48, 18), (0, 0, 19), 42), mat=((9, -30, 21), (0, -4, 26), 50), mat2=((0, -26, 25), (0, -4, 26), 45), ben=((70, -4, 14), (0, 0, 19), 50), nguoi=((6, -44, 8.5), (0, 0, 17), 25.7), xa=((20, -130, 9), (0, 0, 16), 50), nguc=((8, -26, 13), (0, -3, 15), 50), chan=((26, -30, 5), (4, -4, 8), 45), nho=((9, -20, 7), (0, 0, 4.6), 50), nhomat=((3, -11, 6), (0, 0, 5), 50), cong=((0, -95, 6), (0, 0, 19), 35))

def scene(res=(900, 800), samples=24):
    bpy.ops.wm.read_factory_settings(use_empty=True); s = bpy.context.scene; s.render.engine = 'CYCLES'; p = bpy.context.preferences.addons['cycles'].preferences; p.compute_device_type = 'OPTIX'; p.get_devices(); [setattr(d, 'use', d.type == 'OPTIX') for d in p.devices]; s.cycles.device = 'GPU'; s.cycles.samples = samples; s.cycles.use_denoising = True; s.cycles.max_bounces = 2
    s.render.resolution_x, s.render.resolution_y = res; s.view_settings.view_transform = 'Standard'; w = bpy.data.worlds.new('W'); s.world = w; w.use_nodes = True; b = w.node_tree.nodes['Background']; b.inputs[0].default_value = (.30, .29, .36, 1); b.inputs[1].default_value = 1.15
    c = bpy.data.cameras.new('Cam'); c.clip_end = 500; co = bpy.data.objects.new('Cam', c); s.collection.objects.link(co); s.camera = co
    for n, e, col, r in (('Key', 3.4, (1., .93, .84), (55, 0, 40)), ('Fill', .5, (.7, .75, 1.), (30, 0, -120))): l = bpy.data.lights.new(n, 'SUN'); l.energy = e; l.angle = .03; l.color = col; o = bpy.data.objects.new(n, l); o.rotation_euler = [math.radians(a) for a in r]; s.collection.objects.link(o)
    bpy.ops.mesh.primitive_circle_add(vertices=64, fill_type='NGON', radius=200, location=(0, 0, 0)); bpy.context.object.data.materials.append(flat('Ground', (.20, .23, .15)))
def flat(name, c):
    m = bpy.data.materials.new(name); m.use_nodes = True; b = next(n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED'); b.inputs['Base Color'].default_value = (*lin(np.array(c)), 1); b.inputs['Roughness'].default_value = .9; return m
def mat(name, neon=False, B=None):
    m = bpy.data.materials.new(name); m.use_nodes = True; t = m.node_tree; b = next(n for n in t.nodes if n.type == 'BSDF_PRINCIPLED'); a = t.nodes.new('ShaderNodeVertexColor'); a.layer_name = 'Col'; b.inputs['Roughness'].default_value = .82
    if B is not None:
        S = B['S']; one = np.ones((S, S)); px = dict(mau=np.dstack([B['col'], one]), pt=np.dstack([B['nx']*.5+.5, B['ny']*.5+.5, np.sqrt(np.clip(1-B['nx']**2-B['ny']**2, 0, 1))*.5+.5, one]), nham=np.dstack([B['rgh']]*3+[one])); T = {}
        for k, a in px.items(): im = bpy.data.images.new(name+k, S, S); im.colorspace_settings.name = 'sRGB' if k == 'mau' else 'Non-Color'; im.pixels.foreach_set(a[::-1].astype(np.float32).ravel()); T[k] = t.nodes.new('ShaderNodeTexImage'); T[k].image = im
        n = t.nodes.new('ShaderNodeNormalMap'); n.uv_map = 'UV'; t.links.new(T['pt'].outputs[0], n.inputs['Color']); t.links.new(n.outputs[0], b.inputs['Normal']); t.links.new(T['mau'].outputs[0], b.inputs['Base Color']); t.links.new(T['nham'].outputs[0], b.inputs['Roughness']); return m
    if neon: t.links.new(a.outputs[0], b.inputs['Emission Color']); b.inputs['Emission Strength'].default_value = 3.; b.inputs['Base Color'].default_value = (0, 0, 0, 1)
    else: t.links.new(a.outputs[0], b.inputs['Base Color'])
    return m
def obj(name, d, neon=False):
    V, F, N, K, _, UV, B = d; me = bpy.data.meshes.new(name); me.from_pydata(V.tolist(), [], F.tolist()); me.polygons.foreach_set('use_smooth', np.ones(len(F), bool)); a = me.color_attributes.new('Col', 'FLOAT_COLOR', 'CORNER'); c = lin(K.reshape(-1, 3)); a.data.foreach_set('color', np.c_[c, np.ones(len(c))].astype(np.float32).ravel())
    me.uv_layers.new(name='UV').data.foreach_set('uv', UV.astype(np.float32).ravel()); me.normals_split_custom_set(N.reshape(-1, 3).tolist()); me.materials.append(bpy.data.materials.get(name) or mat(name, neon, B)); o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o); return o
def view(v, path):
    p, t, l = VIEWS[v]; c = bpy.context.scene.camera; c.location = p; c.rotation_euler = (Vector(t)-Vector(p)).to_track_quat('-Z', 'Y').to_euler(); c.data.lens = l; bpy.context.scene.render.filepath = path; bpy.ops.render.render(write_still=True)
def posed(d, bones, it):
    """áp tư thế (bone.Transform của Roblox) lên một lớp: trộn tuyến tính theo trọng số, như Roblox"""
    A = np.array([[-1, 0, 0], [0, 0, 1], [0, 1, 0]], float); names = [b[0] for b in bones]; W = []
    for n, p, h in bones: c = it['pose'][n]; m = np.eye(4); m[:3, :3] = A.T@np.array(c[3:]).reshape(3, 3)@A; m[:3, 3] = np.array(h)-(np.array(bones[names.index(p)][2]) if p else 0)+A.T@np.array(c[:3]); W.append(W[names.index(p)]@m if p else m)
    S = []
    for m, b in zip(W, bones): q = np.eye(4); q[:3, 3] = -np.array(b[2], float); S.append(m@q)
    S = np.array(S); S[:, 2, 3] += it.get('sink') or 0; V, F, N, K, w, UV, B = d; T = np.einsum('vb,bij->vij', w, S); return np.einsum('vij,vj->vi', T[:, :3, :3], V)+T[:, :3, 3], F, np.einsum('fcij,fcj->fci', T[:, :3, :3][F], N), K, w, UV, B
def human(at=(16, -20, 0)):
    m = flat('Human', (.42, .45, .5))
    for sx, sy, sz, ox, z in ((2, 1, 2, 0, 3.0), (1.15, 1.15, 1, 0, 4.5), (.9, .9, 2, .5, 1.0), (.9, .9, 2, -.5, 1.0)): bpy.ops.mesh.primitive_cube_add(size=1, location=(at[0]+ox, at[1], z)); o = bpy.context.object; o.scale = (sx, sy, sz); o.data.materials.append(m)

def main(a):
    bones, L = pickle.load(open(a[0], 'rb')); out, views = a[1], a[2].split(','); show = a[3].split(',') if len(a) > 3 and a[3] else [k for k in L if k not in ('cracks', 'bloom')]; poses = json.load(open(a[4], encoding='utf8')) if len(a) > 4 else [None]; scene(); human((3, -30, 0)); os.makedirs(out, exist_ok=True)
    for it in poses:
        lay = show if it is None else [k for k in L if k not in ('dark', 'eyes', 'cracks', 'bloom') or it.get(k, k in ('dark', 'eyes')) > .3]; made = [obj(k, L[k] if it is None else posed(L[k], bones, it), k in ('eyes', 'cracks')) for k in lay if k in L]
        for v in views: view(v, os.path.join(out, (it['name']+'-' if it else '')+v+'.png'))
        for o in made: bpy.data.objects.remove(o)
if __name__ == '__main__': main(sys.argv[sys.argv.index('--')+1:])
