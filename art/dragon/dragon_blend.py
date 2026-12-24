"""Phần Blender: tạo mesh, xương, viền, vật liệu, cảnh; xuất FBX và Luau; tạo dáng thử và render."""
import bpy, os, math, sys, time
import numpy as np
from mathutils import Matrix, Vector
import build_dragon as B
HERE, ROOT = B.HERE, B.ROOT
lin = lambda c: np.where(c <= .04045, c/12.92, ((np.clip(c, 0, 1)+.055)/1.055)**2.4)

def mat(name, outline=False, soft=.16):
    """Màu đỉnh gần như phẳng + chút sáng mềm (giống SmoothPlastic). Viền: chỉ thấy mặt sau như Roblox."""
    m = bpy.data.materials.new(name); m.use_nodes = True; t = m.node_tree; t.nodes.clear(); N = t.nodes.new; o = N('ShaderNodeOutputMaterial'); e = N('ShaderNodeEmission'); a = N('ShaderNodeVertexColor'); a.layer_name = 'Col'; mx = N('ShaderNodeMixShader')
    t.links.new(a.outputs[0], e.inputs[0])
    g = N('ShaderNodeNewGeometry'); tr = N('ShaderNodeBsdfTransparent')
    if outline: t.links.new(e.outputs[0], mx.inputs[1])
    else:
        d = N('ShaderNodeBsdfDiffuse'); t.links.new(a.outputs[0], d.inputs[0]); x2 = N('ShaderNodeMixShader'); x2.inputs[0].default_value = soft; t.links.new(e.outputs[0], x2.inputs[1]); t.links.new(d.outputs[0], x2.inputs[2]); t.links.new(x2.outputs[0], mx.inputs[1])
    t.links.new(g.outputs['Backfacing'], mx.inputs[0]); t.links.new(tr.outputs[0], mx.inputs[2]); t.links.new(mx.outputs[0], o.inputs[0]); m.use_backface_culling = True; return m

def mesh_obj(name, V, F, C, N, W, material, col):
    me = bpy.data.meshes.new(name); me.from_pydata(V.tolist(), [], F.tolist()); me.polygons.foreach_set('use_smooth', np.ones(len(F), bool))
    a = me.color_attributes.new('Col', 'FLOAT_COLOR', 'CORNER'); a.data.foreach_set('color', np.c_[lin(C.reshape(-1, 3)), np.ones(len(F)*3)].astype(np.float32).ravel()); me.color_attributes.active_color = a
    me.normals_split_custom_set(N.reshape(-1, 3).tolist()); me.materials.append(material); o = bpy.data.objects.new(name, me); col.objects.link(o)
    for i, b in enumerate(B.BN):
        g = o.vertex_groups.new(name=b); w = W[:, i]
        for v in np.where(w > 1e-3)[0]: g.add([int(v)], float(w[v]), 'REPLACE')
    return o
def hull(V, F, N, W, O, r):
    """vỏ lộn ngược, nét dày mỏng theo O (0 = bỏ); đỉnh trùng vị trí và trọng số được hàn lại cho nhẹ"""
    k = (O[F] > 0).any(1); F, N = F[k], N[k]; _, inv = np.unique(np.round(V, 4), axis=0, return_inverse=True); inv = inv.reshape(-1); S = np.zeros((inv.max()+1, 3))
    for i in range(3): np.add.at(S, inv[F[:, i]], N[:, i])
    n = S[inv]; n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9); X = V+n*(O*r)[:, None]
    _, first, w = np.unique(np.round(np.c_[X, W*.1], 4), axis=0, return_index=True, return_inverse=True); F = w.reshape(-1)[F][:, ::-1]; F = F[(F[:, 0] != F[:, 1]) & (F[:, 1] != F[:, 2]) & (F[:, 0] != F[:, 2])]
    return X[first], F, -n[first], W[first]
def clean(V, F, C, N, W):
    """gộp dữ liệu, tối đa 4 xương mỗi đỉnh"""
    i = np.argsort(-W, 1)[:, 4:]; W = W.copy(); np.put_along_axis(W, i, 0, 1); W[W < .012] = 0; W /= W.sum(1, keepdims=True); return V, F, C, N, W

def rig(name, d, col):
    ar = bpy.data.armatures.new(name); o = bpy.data.objects.new(name, ar); col.objects.link(o); bpy.context.view_layer.objects.active = o; bpy.ops.object.mode_set(mode='EDIT'); J = {k: Vector(v) for k, v in d.J.items()}
    ends = dict(Root=J['Hips'], Hips=J['Tail1'], Chest=J['Neck'], Neck=J['Head'], Head=Vector((0, -.89, 2.46)), Jaw=Vector((0, -1.64, 1.58)), Tail1=J['Tail2'], Tail2=J['Tail3'], Tail3=J['Tail4'], Tail4=J['Tail5'], Tail5=J['Tail5']+Vector((0, -.1, .35)), ManeC=J['ManeC']+Vector((0, .6, .2)))
    for b, p in B.BONES:
        e = ar.edit_bones.new(b); e.head = J[b]; s = -1 if b[-1] == 'R' else 1
        e.tail = ends.get(b) or J[b]+Vector({'M': (s*.2, .6, 0), 'W': (s*.5, 0, 0), 'E': (s*.05, -.1, 0), 'L': (0, 0, -.6)}[b[0]])
        if b == 'Root': e.tail = J[b]+Vector((0, .3, 0))
        if p: e.parent = ar.edit_bones[p]
    bpy.ops.object.mode_set(mode='OBJECT'); ar.display_type = 'STICK'; o.show_in_front = True; return o
def build(el, mats):
    t = time.time(); d = B.Dragon(el); V, F, C, N, W = clean(*d.g.out()); col = bpy.data.collections.new('Baby'+el); bpy.context.scene.collection.children.link(col); arm = rig('Rig'+el, d, col)
    body = mesh_obj('Dragon'+el, V, F, C, N, W, mats['body'], col); HV, HF, HN, HW = hull(V, F, N, W, np.concatenate(d.g.O), B.OUTLINE); HF = HF[~(d.b.d(HV) < -.02)[HF].all(1)]; ink = np.broadcast_to(np.array(d.k['out3']), (len(HF), 3, 3)); ol = mesh_obj('Outline'+el, HV, HF, ink, HN[HF], HW, mats['outline'], col)
    for o in (body, ol): o.parent = arm; m = o.modifiers.new('Rig', 'ARMATURE'); m.object = arm
    ol.hide_select = True; ol.visible_shadow = ol.visible_diffuse = False;      # như CastShadow = false trong Roblox
    print(el, 'tris', len(F), 'outline', len(HF), d.g.tag, f'{time.time()-t:.1f}s'); return d, arm, body, ol
def scene(res=(800, 600), samples=12, bg=(.93, .95, .97)):
    bpy.ops.wm.read_factory_settings(use_empty=True); s = bpy.context.scene; s.render.engine = 'CYCLES'; s.cycles.device = 'CPU'; s.cycles.samples = samples; s.cycles.use_denoising = False; s.cycles.max_bounces = 3; s.cycles.transparent_max_bounces = 24
    s.render.resolution_x, s.render.resolution_y = res; s.view_settings.view_transform = 'Standard'; s.view_settings.look = 'None'; w = bpy.data.worlds.new('W'); s.world = w; w.use_nodes = True; n = w.node_tree; n.nodes['Background'].inputs[0].default_value = (*lin(np.array(bg)), 1)
    c = bpy.data.cameras.new('Cam'); c.lens = 70; co = bpy.data.objects.new('Cam', c); s.collection.objects.link(co); s.camera = co; l = bpy.data.lights.new('Key', 'SUN'); l.energy = 2.2; l.angle = .4; lo = bpy.data.objects.new('Key', l); lo.rotation_euler = (math.radians(38), 0, math.radians(-30)); s.collection.objects.link(lo)
    return s
def aim(pos, target, lens=70, ortho=None):
    c = bpy.context.scene.camera; c.location = pos; c.rotation_euler = (Vector(target)-Vector(pos)).to_track_quat('-Z', 'Y').to_euler(); c.data.lens = lens
    if ortho: c.data.type = 'ORTHO'; c.data.ortho_scale = ortho
    else: c.data.type = 'PERSP'
def shot(path): bpy.context.scene.render.filepath = path; bpy.ops.render.render(write_still=True)
def pose(arm, P):
    """P[xương] = (Matrix 3x3 xoay, Vector dịch) trong hệ trục mesh (song song thế giới), giống bone.Transform ở Roblox"""
    for b in arm.pose.bones:
        R, t = P.get(b.name, (Matrix.Identity(3), Vector())); r = b.bone.matrix_local.to_3x3(); M = (r.inverted()@R@r).to_4x4(); M.translation = r.inverted()@t; b.matrix_basis = M
    bpy.context.view_layer.update()
def rot(x=0, y=0, z=0): return Matrix.Rotation(math.radians(z), 3, 'Z')@Matrix.Rotation(math.radians(y), 3, 'Y')@Matrix.Rotation(math.radians(x), 3, 'X')
def lids(d, k, happy=False):
    """k=0 mở, 1 nhắm. Mép trên ló ra trước rồi mới tới mép dưới"""
    o = {}
    for b, s in (('EyelidL', 1), ('EyelidR', -1)):
        n = Vector(d.lidn); n.x *= s; a = Vector((-n.y, n.x, 0)).normalized(); R = Matrix.Rotation(math.radians(22*math.sin(math.pi*k)), 3, a) if not happy else Matrix.Rotation(math.pi, 3, n); o[b] = (R, n*(d.HID+.012)*k)
    return o
def export(el, arm, body, ol):
    """meshpack ghi mesh + xương; phần outline lấy từ vỏ có nét dày mỏng ở trên (cùng định dạng với outline= của meshpack)"""
    import meshpack; name = 'DragonBaby'+el; p = meshpack.export([body], name, os.path.join(ROOT, 'src/shared/MeshData'), armature=arm)
    idx = {b: i for i, b in enumerate(n for n in bone_order(arm))}; P, N, K, U, Bi, W, T, _ = meshpack._collect([ol], arm, idx); t, nv, nt = meshpack._pack(P, N, K, U, Bi, W, T, False, True)
    s = open(p).read(); s = s.replace(',\nbones={', ',\noutline='+t+',\nbones={', 1); assert 'outline=' in s; open(p, 'w').write(s); print(name, 'outline verts', nv, 'tris', nt, 'KB', len(s)//1024)
def bone_order(arm):
    o = []
    def walk(b):
        o.append(b.name)
        for c in b.children: walk(c)
    for b in arm.data.bones:
        if not b.parent: walk(b)
    return o
def main(args):
    els = [a for a in args if a in B.SPEC] or list(B.SPEC); scene((1600, 1200), 32); mats = dict(body=mat('DragonVertexColor'), outline=mat('DragonOutline', True)); R = {}
    for i, el in enumerate(els): R[el] = build(el, mats)
    if '--fast' not in args:
        for el, (d, arm, body, ol) in R.items():
            export(el, arm, body, ol); bpy.ops.object.select_all(action='DESELECT'); body.select_set(True); arm.select_set(True); bpy.context.view_layer.objects.active = arm
            bpy.ops.export_scene.fbx(filepath=os.path.join(HERE, f'Baby{el}.fbx'), use_selection=True, object_types={'ARMATURE', 'MESH'}, colors_type='SRGB', add_leaf_bones=False, bake_anim=False, axis_forward='-Z', axis_up='Y')
        for i, el in enumerate(els): R[el][1].location.x = (i-.5*(len(els)-1))*2.6
        aim((3.6, -9, 4.2), (0, 0, 1.5), 50); bpy.ops.wm.save_as_mainfile(filepath=os.path.join(HERE, 'BabyDragons.blend'), compress=True)
        b1 = os.path.join(HERE, 'BabyDragons.blend1'); os.path.exists(b1) and os.remove(b1)
    return R
