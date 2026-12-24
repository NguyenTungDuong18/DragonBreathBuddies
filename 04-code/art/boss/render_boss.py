"""Ảnh duyệt trong Blender. blender -b --python art/boss/render_boss.py -- <chế độ> [thư mục ra]
 views: 4 góc + khuôn mặt + so cỡ với người cao 5 stud          pose <json>: tư thế từ dump_pose.luau (bone.Transform của Roblox)"""
import sys, os, math, json
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.abspath(os.path.join(HERE, '../..')); sys.path[:0] = [HERE]
import bpy, numpy as np
from mathutils import Matrix, Vector
import boss_geo as G, boss_moc as M, boss_small as Sm
from build_boss import make
lin = lambda c: np.where(np.asarray(c) <= .04045, np.asarray(c)/12.92, ((np.clip(c, 0, 1)+.055)/1.055)**2.4)

def mat(name, outline=False, soft=.16):
    """màu đỉnh gần phẳng, thêm chút sáng mềm; viền chỉ thấy mặt sau như trong Roblox"""
    m = bpy.data.materials.new(name); m.use_nodes = True; t = m.node_tree; t.nodes.clear(); N = t.nodes.new; o = N('ShaderNodeOutputMaterial'); e = N('ShaderNodeEmission'); a = N('ShaderNodeVertexColor'); a.layer_name = 'Col'; mx = N('ShaderNodeMixShader')
    t.links.new(a.outputs[0], e.inputs[0]); g = N('ShaderNodeNewGeometry'); tr = N('ShaderNodeBsdfTransparent')
    if outline: t.links.new(e.outputs[0], mx.inputs[1])
    else:
        d = N('ShaderNodeBsdfDiffuse'); t.links.new(a.outputs[0], d.inputs[0]); x2 = N('ShaderNodeMixShader'); x2.inputs[0].default_value = soft
        t.links.new(e.outputs[0], x2.inputs[1]); t.links.new(d.outputs[0], x2.inputs[2]); t.links.new(x2.outputs[0], mx.inputs[1])
    t.links.new(g.outputs['Backfacing'], mx.inputs[0]); t.links.new(tr.outputs[0], mx.inputs[2]); t.links.new(mx.outputs[0], o.inputs[0]); m.use_backface_culling = True; return m
def flat(name, c):
    m = bpy.data.materials.new(name); m.use_nodes = True; t = m.node_tree; t.nodes.clear(); e = t.nodes.new('ShaderNodeEmission'); o = t.nodes.new('ShaderNodeOutputMaterial'); e.inputs[0].default_value = (*lin(np.array(c)), 1); t.links.new(e.outputs[0], o.inputs[0]); return m

def obj_from(name, g, material, hull=False, col=None):
    V, F, N, K, B, W, O = g.out()
    if hull:
        vn = np.zeros_like(V); np.add.at(vn, F.reshape(-1), N.reshape(-1, 3)); vn = G.unit(vn); V = V+vn*O[:, None]; F = F[:, ::-1]; N = (-vn)[F]; K = np.tile(G.INK, (len(F), 1))
    me = bpy.data.meshes.new(name); me.from_pydata(V.tolist(), [], F.tolist()); me.polygons.foreach_set('use_smooth', np.ones(len(F), bool))
    a = me.color_attributes.new('Col', 'FLOAT_COLOR', 'CORNER'); c = np.repeat(lin(K), 3, 0); a.data.foreach_set('color', np.c_[c, np.ones(len(c))].astype(np.float32).ravel())
    me.normals_split_custom_set(N.reshape(-1, 3).tolist()); me.materials.append(material); o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o); return o, (V, F, B, W)

def scene(res=(900, 700), samples=10, bg=(.80, .87, .82)):
    bpy.ops.wm.read_factory_settings(use_empty=True); s = bpy.context.scene; s.render.engine = 'CYCLES'; s.cycles.device = 'CPU'; s.cycles.samples = samples; s.cycles.use_denoising = False; s.cycles.max_bounces = 2; s.cycles.transparent_max_bounces = 16
    s.render.resolution_x, s.render.resolution_y = res; s.view_settings.view_transform = 'Standard'; w = bpy.data.worlds.new('W'); s.world = w; w.use_nodes = True; w.node_tree.nodes['Background'].inputs[0].default_value = (*lin(np.array(bg)), 1)
    c = bpy.data.cameras.new('Cam'); co = bpy.data.objects.new('Cam', c); s.collection.objects.link(co); s.camera = co; l = bpy.data.lights.new('Key', 'SUN'); l.energy = 2.2; l.angle = .4
    lo = bpy.data.objects.new('Key', l); lo.rotation_euler = (math.radians(38), 0, math.radians(-30)); s.collection.objects.link(lo); return s
def aim(pos, target, lens=50):
    c = bpy.context.scene.camera; c.location = pos; c.rotation_euler = (Vector(target)-Vector(pos)).to_track_quat('-Z', 'Y').to_euler(); c.data.lens = lens
def shot(path): bpy.context.scene.render.filepath = path; bpy.ops.render.render(write_still=True)

def human(at=(18, -24, 0)):
    m = flat('Human', (.42, .45, .5)); parts = ((2, 1, 2, 0, 0, 3.0), (1.15, 1.15, 1, 0, 0, 4.5), (.9, .9, 2, .5, 0, 1.0), (.9, .9, 2, -.5, 0, 1.0))
    for sx, sy, sz, ox, oy, z in parts:
        bpy.ops.mesh.primitive_cube_add(size=1, location=(at[0]+ox, at[1]+oy, z)); o = bpy.context.object; o.scale = (sx, sy, sz); o.data.materials.append(m)
def ground(r=60):
    bpy.ops.mesh.primitive_circle_add(vertices=64, fill_type='NGON', radius=r, location=(0, 0, -.02)); bpy.context.object.data.materials.append(flat('Ground', (.55, .70, .52)))

def rig(g, name='Rig'):
    """bộ xương Blender từ đầu xương; trục xương song song trục mesh như trong Roblox"""
    ar = bpy.data.armatures.new(name); o = bpy.data.objects.new(name, ar); bpy.context.scene.collection.objects.link(o); bpy.context.view_layer.objects.active = o; bpy.ops.object.mode_set(mode='EDIT'); kids = {}
    for n, p in zip(g.names, g.parent): kids.setdefault(p, []).append(n)
    for n, p in zip(g.names, g.parent):
        e = ar.edit_bones.new(n); e.head = Vector(g.head[n]); k = kids.get(n)
        e.tail = Vector(g.head[k[0]]) if k and (Vector(g.head[k[0]])-e.head).length > 1e-3 else e.head+Vector((0, 0, .5))
        if p: e.parent = ar.edit_bones[p]
    bpy.ops.object.mode_set(mode='OBJECT'); return o
def skin(o, arm, g, V, B, W):
    for i, n in enumerate(g.names): o.vertex_groups.new(name=n)
    for v in range(len(V)):
        for k in range(4):
            if W[v, k] > 1e-3: o.vertex_groups[g.names[B[v, k]]].add([v], float(W[v, k]), 'REPLACE')
    o.parent = arm; m = o.modifiers.new('Rig', 'ARMATURE'); m.object = arm
def pose(arm, P):
    """P[xương] = (R 3x3, t) trong hệ mesh Blender: xoay quanh đầu xương, y như bone.Transform"""
    for b in arm.pose.bones:
        R, t = P.get(b.name, (Matrix.Identity(3), Vector())); r = b.bone.matrix_local.to_3x3(); M_ = (r.inverted()@R@r).to_4x4(); M_.translation = r.inverted()@t; b.matrix_basis = M_
    bpy.context.view_layer.update()

def views(out, res=(900, 700), samples=10, layers=('mesh', 'outline')):
    os.makedirs(out, exist_ok=True); s = scene(res, samples); ground(); human()
    g = make(M); h = make(M, hull=True); a, _ = obj_from('mesh', g, mat('body')); b, _ = obj_from('outline', h, mat('ol', True), True); b.visible_shadow = False
    if 'dark' in layers: d, _ = obj_from('dark', make(M, 'dark'), mat('dark'))
    if 'bloom' in layers: d, _ = obj_from('bloom', make(M, 'bloom'), mat('bloom'))
    for name, cam in (('truoc', ((0, -100, 18), (0, 0, 15.5), 62)), ('ben', ((100, 0, 16), (0, 0, 15), 62)), ('ba-phan-tu', ((70, -72, 28), (0, 0, 14.5), 62)), ('sau', ((-62, 70, 24), (0, 0, 15), 62)),
                      ('mat', ((12, -34, 25.5), (0, -4, 24), 55)), ('nguc-tay', ((26, -40, 14), (3, -4, 13), 60)), ('xa-150', ((0, -150, 14), (0, 0, 15), 38))):
        aim(*cam); shot(os.path.join(out, name+'.png'))
    print('xong views', out)

def poses(js, out, res=(640, 560), samples=6):
    """mỗi mục trong JSON của dump_pose.luau ra một ảnh; hiện lớp ác mộng, hoa theo độ rõ"""
    os.makedirs(out, exist_ok=True); C = np.array([[-1, 0, 0], [0, 0, 1], [0, 1, 0]], float)                  # Blender -> Roblox, tự nghịch đảo
    for it in json.load(open(js, encoding='utf8')):
        mod = dict(MocTinh=M, GocTreMa=Sm.Stump, ReTroi=Sm.Root)[it['kind']]; scene(res, samples); ground(); big = it['kind'] == 'MocTinh'; human((13, -17, 0) if big else (5, -3, 0))
        g = make(mod); arm = rig(g); lays = [('mesh', g, False)]+[('outline', make(mod, hull=True), True)]
        if big: lays += [(k, make(mod, k), False) for k in ('dark', 'bloom') if it[k] > .5]
        for nm, gg, hull in lays:
            o, (V, F, B, W) = obj_from(nm, gg, mat(nm, hull), hull); skin(o, arm, gg, V, B, W); o.visible_shadow = not hull
        P = {}
        for n, c in it['pose'].items(): P[n] = (Matrix((C.T@np.array(c[3:]).reshape(3, 3)@C).tolist()), Vector((C.T@np.array(c[:3])).tolist()))
        pose(arm, P); arm.location.z = it['sink'] or 0
        if big: aim((42, -92, 24), (0, -2, 17), 74)
        else: aim((14, -26, 10), (0, 0, 5), 50)
        shot(os.path.join(out, it['name']+'.png'))

if __name__ == '__main__':
    a = sys.argv[sys.argv.index('--')+1:]
    if a[0] == 'views': views(a[1], layers=tuple(a[2].split(',')) if len(a) > 2 else ('mesh', 'outline'))
    else: poses(a[1], a[2])
