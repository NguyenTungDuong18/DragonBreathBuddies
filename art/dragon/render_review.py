"""Ảnh duyệt cho chủ dự án: python3 render_review.py [Fire Wind Ice Storm] [sheet] [face] [poses] [group]
Dáng thử lấy thẳng từ src/client/DragonAnimator.luau (chạy bằng lune), nên ảnh đúng với chuyển động trong game."""
import sys, os, json, subprocess, tempfile
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import dragon_blend as D, build_dragon as B, bpy, numpy as np
from mathutils import Matrix, Vector
from PIL import Image, ImageDraw, ImageFont
OUT = os.path.join(B.ROOT, 'renders'); NAME = dict(Fire='rong-be-lua', Wind='rong-be-gio', Ice='rong-be-bang', Storm='rong-be-set'); TITLE = dict(Fire='Than Hồng', Wind='Sáo Trúc', Ice='Sương Sớm', Storm='Tia Chớp'); BG = (.93, .95, .97)
FONT = next((p for p in ('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf', '/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf') if os.path.exists(p)), None)
C = Matrix(((-1, 0, 0), (0, 0, 1), (0, 1, 0)))
def conv(c): t = Vector(c[:3]); R = Matrix((c[3:6], c[6:9], c[9:12])); return C.transposed()@R@C, C.transposed()@t
def poses(el, shots):
    f = tempfile.mktemp('.json'); subprocess.run([os.path.join(B.ROOT, 'tools/lune'), 'run', os.path.join(HERE, 'dump_pose.luau'), el, json.dumps(shots), f], check=True, cwd=B.ROOT); return [{k: conv(v) for k, v in p.items()} for p in json.load(open(f))]
def flat(name, c):
    m = bpy.data.materials.new(name); m.use_nodes = True; t = m.node_tree; t.nodes.clear(); e = t.nodes.new('ShaderNodeEmission'); o = t.nodes.new('ShaderNodeOutputMaterial'); e.inputs[0].default_value = (*D.lin(np.array(c)), 1); t.links.new(e.outputs[0], o.inputs[0]); return m
def disc(x, y, rx, ry):
    bpy.ops.mesh.primitive_circle_add(vertices=64, fill_type='NGON', location=(x, y, -.05)); o = bpy.context.object; o.scale = (rx, ry, 1); o.data.materials.append(flat('Shadow', (.84, .87, .905))); return o
def figure(x, y):
    """người khối kiểu Roblox cao 5 stud để so cỡ"""
    m = bpy.data.materials.new('Grey'); m.use_nodes = True; m.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value = (.42, .45, .5, 1); m.node_tree.nodes['Principled BSDF'].inputs['Roughness'].default_value = 1; r = []
    for (w, d, h), (px, pz) in (((2, 1, 2), (0, 3)), ((.96, .96, 1.96), (-.5, 1)), ((.96, .96, 1.96), (.5, 1)), ((.96, .96, 1.96), (-1.5, 3)), ((.96, .96, 1.96), (1.5, 3)), ((1.15, 1.15, 1.0), (0, 4.5))):
        bpy.ops.mesh.primitive_cube_add(size=1, location=(x+px, y, pz)); o = bpy.context.object; o.scale = (w, d, h); b = o.modifiers.new('b', 'BEVEL'); b.width = .06; b.segments = 2; o.data.materials.append(m); r.append(o)
    return r
def label(im, t, pos=(26, 20), size=30): ImageDraw.Draw(im).text(pos, t, fill=(74, 82, 100), font=ImageFont.truetype(FONT, size) if FONT else None)
def grab(): p = tempfile.mktemp('.png'); D.shot(p); im = Image.open(p).convert('RGB'); os.remove(p); return im
def main(a):
    """dựng cả bốn bé một lần, cùng thứ tự với build_dragon.py để lưới giống hệt bản xuất"""
    W, H = 1000, 750; s = D.scene((W, H), 24, BG); m = dict(body=D.mat('b'), outline=D.mat('o', True)); R = {el: D.build(el, m) for el in B.SPEC}
    show = lambda on: [setattr(o, 'hide_render', el not in on) for el, r in R.items() for o in r[2:4]]
    for el in [x for x in a if x in B.SPEC]: show([el]); one(el, a, s, R[el][1], W, H)
    if 'group' in a:
        show(list(R)); s.render.resolution_x, s.render.resolution_y = 1920, 860
        for i, (el, t, tw) in enumerate((('Fire', 4.4, 38), ('Ice', 1.2, 33), ('Wind', 3.1, 33), ('Storm', 5.2, 16))):
            x = (i-1.5)*2.55; arm = R[el][1]; D.pose(arm, poses(el, [dict(state='Idle', time=t)])[0]); arm.location.x = x; arm.rotation_euler.z = np.radians(tw); o = disc(x+.10, .15, 1.05, 1.6); o.rotation_euler.z = np.radians(tw)
        D.aim((0, -17, 4.0), (0.12, 0, 1.52), 56); im = grab()
        for i, el in enumerate(('Fire', 'Ice', 'Wind', 'Storm')): ImageDraw.Draw(im).text((960+(i-1.5)*463, 818), TITLE[el], fill=(74, 82, 100), font=ImageFont.truetype(FONT, 28) if FONT else None, anchor='mm')
        im.save(os.path.join(OUT, 'bon-rong-be.png'))
def one(el, a, s, arm, W, H):
    s.render.resolution_x, s.render.resolution_y = W, H; sh = disc(0, .15, 1.15, 1.75)
    idle, look, run, breath, happy, sleep = poses(el, [dict(state='Idle', time=.05), dict(state='Idle', time=4.4), dict(state='Run', time=1.5, speed=16, turn=1.2, phase=1.25), dict(state='Breath', time=1.2), dict(state='Happy', time=1.8), dict(state='Sleep', time=6)])
    if 'sheet' in a:
        ims = []
        for t, p, cam in (('Trước', idle, ((0, -12, 1.9), (0, 0, 1.50), 88)), ('Bên', idle, ((12, 0, 1.9), (0, .15, 1.45), 80)), ('Ba phần tư', look, ((6.5, -9, 3.6), (0, .1, 1.42), 79))):
            D.pose(arm, p); D.aim(*cam); im = grab(); label(im, t); ims.append(im)
        f = figure(-1.45, .3); arm.location.x = 1.6; s2 = disc(-1.45, .3, 1.5, .8); sh.location.x = 1.6; D.aim((1.5, -15, 3.8), (-.1, 0, 2.6), 64); im = grab(); label(im, 'Cạnh nhân vật cao 5 stud'); ims.append(im)
        for o in f+[s2]: bpy.data.objects.remove(o)
        arm.location.x = 0; sh.location.x = 0; S = Image.new('RGB', (2*W, 2*H))
        for i, im in enumerate(ims): S.paste(im, (i % 2*W, i//2*H))
        S.save(os.path.join(OUT, NAME[el]+'.png'))
    if 'face' in a: s.render.resolution_x, s.render.resolution_y = 1600, 1200; D.pose(arm, look); D.aim((2.3, -7, 2.7), (0, -1.0, 2.12), 98); grab().save(os.path.join(OUT, NAME[el]+'-can-mat.png')); s.render.resolution_x, s.render.resolution_y = W, H
    if 'poses' in a:
        ims = []
        for t, p, cam in (('Chạy', run, ((6.5, -9, 3.4), (0, .1, 1.55), 76)), ('Thổi hơi, há miệng', breath, ((6.5, -9, 3.0), (0, 0, 1.45), 76)), ('Vui, nhảy cẫng', happy, ((5.5, -9.6, 3.2), (0, .1, 1.80), 76)), ('Ngủ cuộn tròn', sleep, ((7.5, -7.5, 5.0), (0, 0, .85), 84))):
            D.pose(arm, p); D.aim(*cam); im = grab(); label(im, t); ims.append(im)
        S = Image.new('RGB', (2*W, 2*H))
        for i, im in enumerate(ims): S.paste(im, (i % 2*W, i//2*H))
        S.save(os.path.join(OUT, f'{NAME[el]}-dang.png'))
    bpy.data.objects.remove(sh)
main(sys.argv[1:])
