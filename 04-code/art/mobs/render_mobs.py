"""Ảnh duyệt quái ngoài Studio, dựng thẳng từ khối và ảnh nướng: blender -b --python render_mobs.py -- <Kind> <ảnh.png> [--lite] [--poses f.json]
 [--views "yaw,cao,xa,đích_z;..."] [--cols 3] [--res 560] [--tex thư_mục] [--area BiaRung|SuoiDomDom|RungSau] [--stage x,y: đứng giữa rừng, FOV 70, có người ở x,y]   (--poses: mỗi khung một ô, góc lấy từ view đầu; file do dump_pose.luau xuất)"""
import os, sys, math, json
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
from mathutils import Vector
import mobkit as K, build_mobs as D

def lin(c): c = np.clip(c, 0, 1); return np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4)
def image(name, a, data):
    h, w = a.shape[:2]; im = bpy.data.images.new(name, w, h, is_data=data); im.pixels.foreach_set(np.dstack([a, np.ones((h, w))])[::-1].astype(np.float32).ravel()); im.update(); return im
def material(B, lite):
    m = bpy.data.materials.new('M'); m.use_nodes = True; t = m.node_tree; b = next(n for n in t.nodes if n.type == 'BSDF_PRINCIPLED'); new = t.nodes.new; L = t.links.new; b.inputs['Roughness'].default_value = .85
    if 'Specular IOR Level' in b.inputs: b.inputs['Specular IOR Level'].default_value = .35
    if lite: a = new('ShaderNodeVertexColor'); a.layer_name = 'Col'; L(a.outputs[0], b.inputs['Base Color']); return m
    S = B['S']
    def tex(n, a, data): x = new('ShaderNodeTexImage'); x.image = image(n, a, data); return x.outputs[0]
    L(tex('col', B['col'], False), b.inputs['Base Color']); nz = np.sqrt(np.clip(1 - B['nx'] ** 2 - B['ny'] ** 2, 0, 1)); nm = new('ShaderNodeNormalMap'); L(tex('nrm', np.dstack([B['nx'], B['ny'], nz]) * .5 + .5, True), nm.inputs['Color']); L(nm.outputs[0], b.inputs['Normal']); L(tex('rgh', np.dstack([B['rgh']] * 3), True), b.inputs['Roughness'])
    L(tex('emi', B['col'] * B['emi'][..., None], False), b.inputs['Emission Color']); b.inputs['Emission Strength'].default_value = 2.6; return m

def area(name):
    """số ánh sáng của một khu trong LightRig.luau"""
    import re
    t = open(os.path.join(K.ROOT, 'src', 'shared', 'LightRig.luau'), encoding='utf-8').read(); t = t[t.index(name + ' = {'):]; t = t[:t.index('\n\t},')]; out = {k: [float(x) for x in v.split(',')] for k, v in re.findall(r'(\w+) = \{ ([\d., ]+) \}', t)}; out['brightness'] = float(re.search(r'brightness = ([\d.]+)', t)[1]); return out

def scene(res, place='BiaRung', stage=None):
    bpy.ops.wm.read_factory_settings(use_empty=True); s = bpy.context.scene
    for e in ('BLENDER_EEVEE', 'BLENDER_EEVEE_NEXT'):
        try: s.render.engine = e; break
        except TypeError: pass
    s.render.resolution_x, s.render.resolution_y = res; s.view_settings.view_transform = 'Standard'; s.eevee.taa_render_samples = 24
    look = area(place); w = bpy.data.worlds.new('W'); s.world = w; w.use_nodes = True; n = w.node_tree.nodes['Background']; sky = lin((np.array(look['outdoor']) + look['ambient']) / 510); n.inputs[0].default_value = (*sky, 1); n.inputs[1].default_value = 1.15
    l = bpy.data.lights.new('L', 'SUN'); l.energy = look['brightness'] * 1.35; l.color = lin(np.array(look['tint']) / 255); l.angle = .05; o = bpy.data.objects.new('L', l); o.rotation_euler = Vector((-.63, .52, -.57) if stage else (.45, .62, -.57)).to_track_quat('-Z', 'Y').to_euler(); s.collection.objects.link(o)
    def flat(name, col): m = bpy.data.materials.new(name); m.use_nodes = True; b = next(n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED'); b.inputs['Base Color'].default_value = (*lin(K.rgb(col)), 1); b.inputs['Roughness'].default_value = 1; return m
    bpy.ops.mesh.primitive_plane_add(size=400); bpy.context.object.data.materials.append(flat('G', '4A4A30'))
    if stage:  # vài hàng tre sẫm phía sau và người cao 5 stud để so cỡ
        rs = np.random.RandomState(3); mats = [flat('T%d' % i, h) for i, h in enumerate(('4C5E30', '3A4A2A', '5F6634'))]
        for i in range(70): x, y = rs.uniform(-45, 45), rs.uniform(10, 50); bpy.ops.mesh.primitive_cylinder_add(vertices=10, radius=rs.uniform(.4, .8), depth=60, location=(x, y, 28), rotation=(rs.uniform(-.06, .06), rs.uniform(-.06, .06), 0)); bpy.context.object.data.materials.append(mats[i % 3])
        g = flat('P', '6E7480')
        for (w_, d, h), (px, pz) in (((2, 1, 2), (0, 3)), ((.96, .96, 2), (-.5, 1)), ((.96, .96, 2), (.5, 1)), ((.96, .96, 2), (-1.5, 3)), ((.96, .96, 2), (1.5, 3)), ((1.2, 1.2, 1.1), (0, 4.5))): bpy.ops.mesh.primitive_cube_add(size=1, location=(stage[0] + px, stage[1], pz)); o = bpy.context.object; o.scale = (w_, d, h); o.data.materials.append(g)
    c = bpy.data.cameras.new('C'); co = bpy.data.objects.new('C', c); s.collection.objects.link(co); s.camera = co; return s

A = np.array([[-1, 0, 0], [0, 0, 1], [0, 1, 0]], float)  # Roblox <-> Blender
def skin(mod, P, N, W, pose, base):
    """tư thế: {xương: 12 số CFrame Roblox}, base: gốc model (Roblox)"""
    if not pose: return P, N
    G = {}; head = {b[0]: np.array(b[2], float) for b in mod.BONES}; Q, M = np.zeros_like(P), np.zeros_like(N)
    for i, (n, p, h) in enumerate(mod.BONES):
        c = pose.get(n, [0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1]); R = A.T @ np.array(c[3:12]).reshape(3, 3) @ A; t = A.T @ np.array(c[:3]); L = np.eye(4); L[:3, :3] = R; L[:3, 3] = head[n] - (head[p] if p else 0) + t; G[n] = G[p] @ L if p else L
        w = W[:, i:i + 1]; Q += w * ((P - head[n]) @ G[n][:3, :3].T + G[n][:3, 3]); M += w * (N @ G[n][:3, :3].T)
    return Q + (np.array([-base[0], base[2], base[1]]) if base else 0), K.unit(M)

def body(P, N, C, U, mat):
    me = bpy.data.meshes.new('b'); me.from_pydata(P.tolist(), [], np.arange(len(P)).reshape(-1, 3).tolist()); me.polygons.foreach_set('use_smooth', np.ones(len(P) // 3, bool)); uv = me.uv_layers.new(); uv.data.foreach_set('uv', np.stack([U[:, 0], 1 - U[:, 1]], 1).astype(np.float32).ravel()); a = me.color_attributes.new('Col', 'FLOAT_COLOR', 'CORNER'); a.data.foreach_set('color', np.c_[lin(C), np.ones(len(C))].astype(np.float32).ravel()); me.normals_split_custom_set(N.tolist()); me.materials.append(mat); o = bpy.data.objects.new('b', me); bpy.context.scene.collection.objects.link(o); return o

def eye(p, size, tilt, rot, color, power):
    bpy.ops.mesh.primitive_uv_sphere_add(radius=.5, location=p, segments=14, ring_count=8); o = bpy.context.object; o.scale = size; o.rotation_euler = (0, math.radians(tilt), 0); m = bpy.data.materials.new('E'); m.use_nodes = True; b = next(n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED'); b.inputs['Base Color'].default_value = (0, 0, 0, 1); b.inputs['Emission Color'].default_value = (*lin(np.array(color)), 1); b.inputs['Emission Strength'].default_value = power; o.data.materials.append(m); return o

def main(a):
    arg = lambda k, d=None: a[a.index(k) + 1] if k in a else d; kind, out = a[0], a[1]; lite = '--lite' in a; ms, mod, ok = D.build(kind); B = K.bake(ms[0], D.SIZE[kind], D.REACH[kind]); print('mật độ', round(B['density']), 'dùng', round(B['used'], 2))
    if '--tex' in a: K.png(os.path.join(arg('--tex'), kind + '-mau.png'), B['col']); K.png(os.path.join(arg('--tex'), kind + '-phaptuyen.png'), np.dstack([B['nx'], B['ny'], np.sqrt(1 - np.clip(B['nx'] ** 2 + B['ny'] ** 2, 0, 1))]) * .5 + .5)
    res = int(arg('--res', 560)); stage = tuple(map(float, arg('--stage').split(','))) if '--stage' in a else None; s = scene((res, res), arg('--area', 'BiaRung'), stage); mat = material(B, lite); P, N, C, U, W = K.flatten(ms[lite], B, True); h = mod.META['height']; far = max(h * 2.3, mod.META['radius'] * 4.6)
    views = [tuple(map(float, v.split(','))) for v in arg('--views', f'0,8,{far},{h * .5};38,14,{far},{h * .5};90,8,{far},{h * .5};155,18,{far},{h * .5};-20,6,{far * .45},{h * .62};0,62,{far},{h * .5}').split(';')]
    frames = json.load(open(arg('--poses'))) if '--poses' in a else None; jobs = [(f, views[0]) for f in frames] if frames else [(None, v) for v in views]; files = []; objs = []; last = 0
    for i, (f, (yaw, el, dist, z)) in enumerate(jobs):
        if f is not last:
            for o in objs: bpy.data.objects.remove(o)
            Q, M = skin(mod, P, N, W, f and f['pose'], f and f['base']); objs = [body(Q, M, C, U, mat)]; last = f
            if f: objs += [eye(e['pos'], (e['size'][0], e['size'][2], e['size'][1]), 0, 0, e['color'], 4 * (1 - e['alpha'])) for e in f['eyes']]
            else: objs += [eye(q, sz, tilt, 0, (.66, .34, 1), 1.9) for _, q, sz, tilt in mod.META['eyes']]
        y, e = math.radians(yaw), math.radians(el); c = s.camera; c.data.lens = 50 if not stage else 25.7; c.location = (dist * math.sin(y) * math.cos(e), -dist * math.cos(y) * math.cos(e), z + dist * math.sin(e)); c.rotation_euler = (Vector((0, 0, z)) - c.location).to_track_quat('-Z', 'Y').to_euler(); s.render.filepath = os.path.join(bpy.app.tempdir, f'{i}.png'); bpy.ops.render.render(write_still=True); files.append(s.render.filepath)
    cols = int(arg('--cols', 3)); rows = (len(files) + cols - 1) // cols; G = np.zeros((rows * res, cols * res, 3))
    for i, p in enumerate(files): im = bpy.data.images.load(p); q = np.empty(res * res * 4, np.float32); im.pixels.foreach_get(q); r, c = i // cols, i % cols; G[r * res:(r + 1) * res, c * res:(c + 1) * res] = q.reshape(res, res, 4)[::-1, :, :3]
    K.png(out, G); print('ảnh', out)
if __name__ == '__main__': main(sys.argv[sys.argv.index('--') + 1:])
