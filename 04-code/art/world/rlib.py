"""Dựng lại cảnh thật (mesh đã đóng gói, khối và Terrain do dump.luau xuất) trong Blender để chụp ảnh duyệt."""
import bpy, re, math, os, sys, numpy as np
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'lib')); import meshzip
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..'))
C2B = np.array([[-1, 0, 0], [0, 0, 1], [0, 1, 0]], float)      # roblox -> blender
_cache = {}
def load(name):
    if name not in _cache:
        s = open(f"{os.environ.get('MESHDIR', ROOT + '/src/shared/MeshData')}/{name}.luau").read(); out = {}
        for part in ('mesh', 'outline'):
            i = s.find(part + '={')
            if i < 0: continue
            b = s[i:s.find('}', i)]; g = lambda k, t: meshzip.read(b, k, t)
            out[part] = (g('pos', '<i2').reshape(-1, 3) * float(re.search('scale=([^,]*)', b).group(1)), g('col', 'u1').reshape(-1, 4)[:, :3] / 255., g('tri', '<u2').reshape(-1, 3).astype(int), g('nrm', 'i1').reshape(-1, 3) / 127.)
        b = s[s.find('mesh={'):s.find('}', s.find('mesh={'))]; k = re.search(r'skin="(\w+)"', s); out['skin'] = (k.group(1), meshzip.read(b, 'uv', '<f4').reshape(-1, 2)) if k else None
        _cache[name] = out
    return _cache[name]
def lin(c): c = np.asarray(c, float); return np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4)
def reset():
    _skins.clear()
    bpy.ops.wm.read_factory_settings(use_empty=True)
def material(name, kind='flat', alpha=1.0, fog=None):
    """fog = (màu, gần, xa, mức tối đa): giả lập Atmosphere theo khoảng cách"""
    mt = bpy.data.materials.new(name); mt.use_nodes = True; N, L = mt.node_tree.nodes, mt.node_tree.links; N.clear(); at = N.new('ShaderNodeAttribute'); at.attribute_name = 'Col'; o = N.new('ShaderNodeOutputMaterial')
    if kind == 'glow': b = N.new('ShaderNodeEmission'); b.inputs[1].default_value = 1.25
    else: b = N.new('ShaderNodeBsdfDiffuse')
    L.new(at.outputs[0], b.inputs[0]); s = b.outputs[0]
    if kind == 'water':
        gl = N.new('ShaderNodeBsdfGlossy'); gl.inputs['Roughness'].default_value = .12; fr = N.new('ShaderNodeFresnel'); fr.inputs[0].default_value = 1.25; mx = N.new('ShaderNodeMixShader'); L.new(fr.outputs[0], mx.inputs[0]); L.new(s, mx.inputs[1]); L.new(gl.outputs[0], mx.inputs[2]); s = mx.outputs[0]
    if fog:
        col, near, far, mxv = fog; cd = N.new('ShaderNodeCameraData'); mr = N.new('ShaderNodeMapRange'); mr.inputs[1].default_value = near; mr.inputs[2].default_value = far; mr.inputs[4].default_value = mxv; mr.interpolation_type = 'SMOOTHSTEP'; L.new(cd.outputs['View Distance'], mr.inputs[0])
        e = N.new('ShaderNodeEmission'); e.inputs[0].default_value = (*lin(np.array(col) / 255.), 1); mx = N.new('ShaderNodeMixShader'); L.new(mr.outputs[0], mx.inputs[0]); L.new(s, mx.inputs[1]); L.new(e.outputs[0], mx.inputs[2]); s = mx.outputs[0]
    tr = N.new('ShaderNodeBsdfTransparent'); mx = N.new('ShaderNodeMixShader')
    if alpha < 1: mx.inputs[0].default_value = 1 - alpha
    else: geo = N.new('ShaderNodeNewGeometry'); L.new(geo.outputs['Backfacing'], mx.inputs[0])
    L.new(s, mx.inputs[1]); L.new(tr.outputs[0], mx.inputs[2]); L.new(mx.outputs[0], o.inputs[0]); return mt
_skins = {}
def skinned(kind, fog=None):
    """vật liệu nhân màu đỉnh với ảnh art/world/tex/<kind>.png; ảnh lá có nền trong"""
    if (kind, fog) in _skins: return _skins[kind, fog]
    mt = material('skin' + kind, fog=fog); N, L = mt.node_tree.nodes, mt.node_tree.links; tex = f'{ROOT}/art/world/tex/{kind}.png'; at = next(n for n in N if n.type == 'ATTRIBUTE'); sh = next(n for n in N if n.type == 'BSDF_DIFFUSE'); mx = N.new('ShaderNodeVectorMath'); mx.operation = 'MULTIPLY'; mx.inputs[1].default_value = (1, 1, 1); L.new(at.outputs[0], mx.inputs[0]); L.new(mx.outputs[0], sh.inputs[0])
    if os.path.exists(tex): im = N.new('ShaderNodeTexImage'); im.image = bpy.data.images.load(tex); L.new(im.outputs[0], mx.inputs[1])      # SceneTrim chỉ có ảnh pháp tuyến
    if kind == 'TreeLeaf':
        o = next(n for n in N if n.type == 'OUTPUT_MATERIAL'); src = next(n for n in N if n.type == 'MIX_SHADER' and n.outputs[0].links and n.outputs[0].links[0].to_node == o); th = N.new('ShaderNodeMath'); th.operation = 'LESS_THAN'; th.inputs[1].default_value = .5; L.new(im.outputs[1], th.inputs[0]); L.new(th.outputs[0], src.inputs[0])
        tr = N.new('ShaderNodeBsdfTranslucent'); ad = N.new('ShaderNodeAddShader'); to = sh.outputs[0].links[0].to_socket; L.new(mx.outputs[0], tr.inputs[0]); L.new(sh.outputs[0], ad.inputs[0]); L.new(tr.outputs[0], ad.inputs[1]); L.new(ad.outputs[0], to)      # thẻ lá sáng cả hai mặt như DoubleSided
    elif os.path.exists(f'{ROOT}/art/world/tex/{kind}N.png'):
        ni = N.new('ShaderNodeTexImage'); ni.image = bpy.data.images.load(f'{ROOT}/art/world/tex/{kind}N.png'); ni.image.colorspace_settings.name = 'Non-Color'; nm = N.new('ShaderNodeNormalMap'); L.new(ni.outputs[0], nm.inputs[1]); L.new(nm.outputs[0], sh.inputs['Normal'])
    _skins[kind, fog] = mt; return mt
def obj(name, V, T, C, mat, smooth=False, N=None, uv=None):
    """V Roblox (n,3); T tam giác; C màu sRGB mỗi đỉnh hoặc một màu"""
    me = bpy.data.meshes.new(name); V = np.asarray(V, float) @ C2B.T; me.vertices.add(len(V)); me.vertices.foreach_set('co', V.reshape(-1).astype(np.float32)); T = np.asarray(T, np.int32); me.loops.add(len(T) * 3); me.loops.foreach_set('vertex_index', T.reshape(-1)); me.polygons.add(len(T)); me.polygons.foreach_set('loop_start', np.arange(len(T), dtype=np.int32) * 3); me.update(calc_edges=True)
    a = me.color_attributes.new('Col', 'FLOAT_COLOR', 'POINT'); C = lin(C); c = np.ones((len(V), 4), np.float32); c[:, :3] = C; a.data.foreach_set('color', c.reshape(-1))
    if smooth: me.polygons.foreach_set('use_smooth', [True] * len(T))
    if uv is not None: l = me.uv_layers.new(name='UV'); l.data.foreach_set('uv', (np.asarray(uv)[T.reshape(-1)] * [1, -1] + [0, 1]).astype(np.float32).reshape(-1))
    if N is not None: me.polygons.foreach_set('use_smooth', [True] * len(T)); me.normals_split_custom_set_from_vertices((np.asarray(N, float) @ C2B.T).tolist())
    me.materials.append(mat); ob = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(ob)
    if name.endswith('_vien'): ob.visible_shadow = ob.visible_diffuse = ob.visible_glossy = False
    return ob
def render(path, eye, at, fov=70, size=(960, 540), spp=8, threads=2, sun=(.45, 1, .55), sun_e=3.0, sky=((.62, .84, .96), (.30, .60, .88)), amb=1.0, ortho=None, exposure=0.0):
    """eye, at: Roblox. fov là góc dọc như Roblox. sky = (chân trời, đỉnh)"""
    sc = bpy.context.scene; sc.render.engine = 'CYCLES'; sc.cycles.device = 'CPU'; sc.cycles.samples = spp; sc.cycles.use_denoising = True; sc.cycles.max_bounces = 3; sc.cycles.transparent_max_bounces = 24; sc.render.threads_mode = 'FIXED'; sc.render.threads = threads
    sc.render.resolution_x, sc.render.resolution_y = size; sc.view_settings.view_transform = 'Standard'; sc.view_settings.exposure = exposure; sc.render.filepath = path; sc.render.image_settings.file_format = 'PNG'
    from mathutils import Vector, Matrix
    b = lambda v: Vector(C2B @ np.asarray(v, float)); cam = bpy.data.cameras.new('c'); co = bpy.data.objects.new('c', cam); sc.collection.objects.link(co); d = b(at) - b(eye); co.location = b(eye); co.rotation_euler = d.to_track_quat('-Z', 'Y').to_euler(); cam.clip_end = 5000; sc.camera = co
    if ortho: cam.type = 'ORTHO'; cam.ortho_scale = ortho
    else: cam.sensor_fit = 'VERTICAL'; cam.angle = math.radians(fov)
    if sun_e: l = bpy.data.lights.new('s', 'SUN'); l.energy = sun_e; l.angle = .02; l.color = (1, .96, .88); lo = bpy.data.objects.new('s', l); sc.collection.objects.link(lo); lo.rotation_euler = (-b(sun)).to_track_quat('-Z', 'Y').to_euler()
    w = bpy.data.worlds.new('w'); sc.world = w; w.use_nodes = True; N, L = w.node_tree.nodes, w.node_tree.links; N.clear(); g = N.new('ShaderNodeTexCoord'); sp = N.new('ShaderNodeSeparateXYZ'); mr = N.new('ShaderNodeMapRange'); mr.inputs[1].default_value = -.02; mr.inputs[2].default_value = .55; mx = N.new('ShaderNodeMix'); mx.data_type = 'RGBA'
    L.new(g.outputs['Generated'], sp.inputs[0]); L.new(sp.outputs[2], mr.inputs[0]); L.new(mr.outputs[0], mx.inputs['Factor']); mx.inputs[6].default_value = (*lin(sky[0]), 1); mx.inputs[7].default_value = (*lin(sky[1]), 1); bg = N.new('ShaderNodeBackground'); L.new(mx.outputs[2], bg.inputs[0]); bg.inputs[1].default_value = amb; o = N.new('ShaderNodeOutputWorld'); L.new(bg.outputs[0], o.inputs[0])
    bpy.ops.render.render(write_still=True)
    bpy.data.objects.remove(co); [bpy.data.objects.remove(x) for x in list(sc.objects) if x.type == 'LIGHT' and x.name.startswith('s')]
