"""Ảnh duyệt quái: blender -b --python render_mobs.py -- <Kind> <sheet|seq|stand> [--poses file.json] [--out đường_dẫn.jpg] [--samples 14]
 sheet: 6 góc nhìn ở dáng nghỉ (hoặc dáng đầu của file poses). seq: lưới các khung từ file poses (chuỗi gồng - đánh - trúng - tan).
 stand: đứng cạnh người cao 5 stud và rồng bé cao 3. File poses do art/mobs/dump_pose.luau xuất ra từ chính MobAnimator."""
import os, sys, math, json, tempfile
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
from mathutils import Matrix, Vector
import mobkit as K
import build_mobs as B

BG = (.93, .95, .97)
C = Matrix(((-1, 0, 0), (0, 0, 1), (0, 1, 0)))
def lin(c): return K.lin(np.array(c))

def scene(res, samples):
    bpy.ops.wm.read_factory_settings(use_empty=True); s = bpy.context.scene; s.render.engine = 'CYCLES'; s.cycles.device = 'CPU'; s.cycles.samples = samples; s.cycles.use_denoising = False
    s.cycles.max_bounces = 3; s.cycles.transparent_max_bounces = 24; s.render.resolution_x, s.render.resolution_y = res; s.view_settings.view_transform = 'Standard'
    w = bpy.data.worlds.new('W'); s.world = w; w.use_nodes = True; w.node_tree.nodes['Background'].inputs[0].default_value = (*lin(BG), 1)
    c = bpy.data.cameras.new('Cam'); co = bpy.data.objects.new('Cam', c); s.collection.objects.link(co); s.camera = co
    l = bpy.data.lights.new('Key', 'SUN'); l.energy = 2.2; l.angle = .4; lo = bpy.data.objects.new('Key', l); lo.rotation_euler = (math.radians(38), 0, math.radians(-30)); s.collection.objects.link(lo)
    return s

def aim(pos, target, lens=60):
    c = bpy.context.scene.camera; c.location = pos; c.rotation_euler = (Vector(target) - Vector(pos)).to_track_quat('-Z', 'Y').to_euler(); c.data.lens = lens

def orbit(target, dist, yaw, elev, lens=60):
    y, e = math.radians(yaw), math.radians(elev); aim((target[0] + dist * math.sin(y) * math.cos(e), target[1] - dist * math.cos(y) * math.cos(e), target[2] + dist * math.sin(e)), target, lens)

def shot(path): bpy.context.scene.render.filepath = path; bpy.ops.render.render(write_still=True)

def pose(arm, P):
    """P[xương] = 12 số của CFrame Roblox (x,y,z,r00..r22): xoay quanh đầu xương, hệ trục song song với mesh"""
    for b in arm.pose.bones:
        c = P.get(b.name)
        if c is None: R, t = Matrix.Identity(3), Vector()
        else: R = C.transposed() @ Matrix((c[3:6], c[6:9], c[9:12])) @ C; t = C.transposed() @ Vector(c[:3])
        r = b.bone.matrix_local.to_3x3(); M = (r.inverted() @ R @ r).to_4x4(); M.translation = r.inverted() @ t; b.matrix_basis = M
    bpy.context.view_layer.update()

def emissive(name, color):
    m = bpy.data.materials.new(name); m.use_nodes = True; t = m.node_tree; t.nodes.clear(); e = t.nodes.new('ShaderNodeEmission'); o = t.nodes.new('ShaderNodeOutputMaterial')
    e.inputs[0].default_value = (*lin(color), 1); t.links.new(e.outputs[0], o.inputs[0]); return m

def sphere(loc, r, mat):
    bpy.ops.mesh.primitive_uv_sphere_add(radius=r, location=loc, segments=12, ring_count=8); o = bpy.context.object; o.data.materials.append(mat); bpy.ops.object.shade_smooth(); return o

def figure(x, y):
    """người khối kiểu Roblox cao 5 stud"""
    m = bpy.data.materials.new('Grey'); m.use_nodes = True; m.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value = (.42, .45, .5, 1); m.node_tree.nodes['Principled BSDF'].inputs['Roughness'].default_value = 1
    for (w, d, h), (px, pz) in (((2, 1, 2), (0, 3)), ((.96, .96, 1.96), (-.5, 1)), ((.96, .96, 1.96), (.5, 1)), ((.96, .96, 1.96), (-1.5, 3)), ((.96, .96, 1.96), (1.5, 3)), ((1.15, 1.15, 1.0), (0, 4.5))):
        bpy.ops.mesh.primitive_cube_add(size=1, location=(x + px, y, pz)); o = bpy.context.object; o.scale = (w, d, h); b = o.modifiers.new('b', 'BEVEL'); b.width = .06; b.segments = 2; o.data.materials.append(m)

def baby(x, y):
    """rồng bé cao 3 stud, chỉ để so cỡ: thân dài hình trứng + đầu"""
    m = emissive('Baby', (.95, .55, .25))
    for loc, r in (((x, y, 1.2), (1.0, 1.7, 1.0)), ((x, y - 1.5, 2.3), (.8, .8, .75)), ((x, y + 2.2, .6), (.4, 1.2, .35))):
        bpy.ops.mesh.primitive_uv_sphere_add(radius=1, location=loc, segments=14, ring_count=8); o = bpy.context.object; o.scale = r; o.data.materials.append(m); bpy.ops.object.shade_smooth()

def grid(paths, cols, out):
    ims = []
    for p in paths:
        im = bpy.data.images.load(p); w, h = im.size; ims.append(np.array(im.pixels[:], np.float32).reshape(h, w, 4)); bpy.data.images.remove(im)
    h, w = ims[0].shape[:2]; rows = (len(ims) + cols - 1) // cols; G = np.ones((rows * h, cols * w, 4), np.float32)
    for i, a in enumerate(ims): r, c = i // cols, i % cols; G[(rows - 1 - r) * h:(rows - r) * h, c * w:(c + 1) * w] = a
    img = bpy.data.images.new('grid', cols * w, rows * h); img.pixels = G.ravel().tolist(); img.file_format = 'JPEG'; img.filepath_raw = out; img.save(); print('ảnh', out)

def setup(kind, res, samples, look=None):
    s = scene(res, samples); body, hull, bones, meta = B.build(kind)
    col = bpy.data.collections.new(kind); s.collection.children.link(col); arm = K.armature('Rig' + kind, bones, col)
    ob = K.blender_object(body, kind, K.material('b'), col, bones); oi = K.blender_object(hull, kind + 'Ink', K.material('o', True), col, bones, B.INK)
    for o in (ob, oi): o.parent = arm; m = o.modifiers.new('Rig', 'ARMATURE'); m.object = arm
    oi.visible_shadow = oi.visible_diffuse = False
    return s, arm, meta

def main(a):
    kind, mode = a[0], a[1]; arg = lambda k, d=None: a[a.index(k) + 1] if k in a else d
    out = arg('--out', os.path.join(B.K.ROOT, '..', '05-hinh-duyet', 'moc7', f'quai-{kind}.jpg')); samples = int(arg('--samples', 14)); poses = json.load(open(arg('--poses'))) if '--poses' in a else None
    tmp = tempfile.mkdtemp(); files = []
    W, H = (640, 640)
    s, arm, meta = setup(kind, (W, H), samples); h = meta['height']; ctr = (0, 0, h * .5); dist = max(h * 2.55, meta['radius'] * 6.4)
    eye = emissive('Eye', (.78, .55, 1.0)); eyes = []
    def place_eyes(frame):
        for o in eyes: bpy.data.objects.remove(o)
        eyes.clear()
        for e in (frame or {}).get('eyes', []):
            eyes.append(sphere(Vector(e['pos']), e['size'] * .5, emissive('E', e['color'])))
    if mode == 'sheet':
        P = poses[0]['pose'] if poses else {}; pose(arm, P); place_eyes(poses[0] if poses else dict(eyes=[dict(pos=q, size=z, color=(.8, .62, 1)) for _, q, z in meta['eyes']]))
        for i, (yaw, el) in enumerate(((0, 8), (40, 14), (90, 8), (160, 14), (-45, 35), (0, 70))):
            orbit(ctr, dist, yaw, el); f = os.path.join(tmp, f'{i}.png'); shot(f); files.append(f)
        grid(files, 3, out)
    elif mode == 'seq':
        yaw = float(arg('--yaw', 35)); cols = int(arg('--cols', 4))
        for i, fr in enumerate(poses):
            pose(arm, fr['pose']); arm.location = Vector((-fr['base'][0], fr['base'][2], fr['base'][1])) if 'base' in fr else Vector(); place_eyes(fr)
            orbit(ctr, dist * float(arg('--zoom', 1)), yaw, 12); f = os.path.join(tmp, f'{i}.png'); shot(f); files.append(f)
        grid(files, cols, out)
    elif mode == 'stand':
        pose(arm, poses[0]['pose'] if poses else {}); figure(-(meta['radius'] + 3), 0); baby(meta['radius'] + 3.2, 0)
        place_eyes(poses[0] if poses else None)
        span = meta['radius'] + 8; s.render.resolution_x, s.render.resolution_y = 1400, 700
        aim((0, -span * 2.4, max(h, 5) * .45), (0, 0, max(h, 5) * .4), 50); shot(out)
main(sys.argv[sys.argv.index('--') + 1:])
