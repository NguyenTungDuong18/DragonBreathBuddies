"""Ảnh và phim duyệt. python3 render_youth.py sheet Fire|Wind|Ice|Storm ; fly ; four ; film ; try '<json>' (thử nhanh)
Dáng lấy thẳng từ src/client/YouthAnimator.luau chạy bằng tools/lune, nên ảnh đúng với chuyển động trong game."""
import sys, os, json, subprocess, tempfile, math
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import youth_blend as D, build_youth as B, bpy, numpy as np
from mathutils import Matrix, Vector
from PIL import Image, ImageDraw, ImageFont
OUT = os.path.join(B.ROOT, 'renders'); NAME = dict(Fire='lua', Wind='gio', Ice='bang', Storm='set'); BG = (.93, .95, .97)
FONT = next((p for p in ('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf', '/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf') if os.path.exists(p)), None)
C = Matrix(((-1, 0, 0), (0, 0, 1), (0, 1, 0)))
def conv(c): t = Vector(c[:3]); R = Matrix((c[3:6], c[6:9], c[9:12])); return C.transposed()@R@C, C.transposed()@t
def mat4(c): R, t = conv(c); M = R.to_4x4(); M.translation = t; return M
def run(el, shots):
    f = tempfile.mktemp('.json'); subprocess.run([os.path.join(B.ROOT, 'tools/lune'), 'run', os.path.join(HERE, 'dump_pose.luau'), el, json.dumps(shots), f], check=True, cwd=B.ROOT); r = json.load(open(f)); os.remove(f)
    return [[dict(pose={k: conv(v) for k, v in p['pose'].items()}, world=mat4(p['world']), target=mat4(p['target']), seat=mat4(p['seat']), mouth=mat4(p['mouth'])) for p in s] for s in r]
def flat(name, c):
    m = bpy.data.materials.new(name); m.use_nodes = True; t = m.node_tree; t.nodes.clear(); e = t.nodes.new('ShaderNodeEmission'); o = t.nodes.new('ShaderNodeOutputMaterial'); e.inputs[0].default_value = (*D.lin(np.array(c)), 1); t.links.new(e.outputs[0], o.inputs[0]); return m
def disc(x, y, rx, ry, z=-.06): bpy.ops.mesh.primitive_circle_add(vertices=64, fill_type='NGON', location=(x, y, z)); o = bpy.context.object; o.scale = (rx, ry, 1); o.data.materials.append(flat('Shadow', (.84, .87, .905))); return o
def rider():
    """người khối cao 5 stud đang cưỡi; gốc = tâm HumanoidRootPart"""
    m = bpy.data.materials.new('Grey'); m.use_nodes = True; n = m.node_tree.nodes['Principled BSDF']; n.inputs['Base Color'].default_value = (.42, .45, .5, 1); n.inputs['Roughness'].default_value = 1; e = bpy.data.objects.new('Rider', None); bpy.context.scene.collection.objects.link(e)
    def box(size, loc, rot=(0, 0, 0)):
        bpy.ops.mesh.primitive_cube_add(size=1, location=loc, rotation=[math.radians(a) for a in rot]); o = bpy.context.object; o.scale = size; b = o.modifiers.new('b', 'BEVEL'); b.width = .06; b.segments = 2; o.data.materials.append(m); o.parent = e
    box((2, 1, 2), (0, 0, 0)); box((1.15, 1.15, 1), (0, 0, 1.5))
    for s in (1, -1): box((.92, .92, 1.95), (s*1.02, -.42, -1.42), (-32, -s*20, 0)); box((.92, .92, 1.95), (s*1.42, -.72, .12), (-62, 0, s*-14))
    return e
def label(im, t, pos=(26, 20), size=30): ImageDraw.Draw(im).text(pos, t, fill=(74, 82, 100), font=ImageFont.truetype(FONT, size) if FONT else None)
def grab(): p = tempfile.mktemp('.png'); D.shot(p); im = Image.open(p).convert('RGB'); os.remove(p); return im
def setup(els, res, samples): s = D.scene(res, samples, BG); m = dict(body=D.mat('b'), outline=D.mat('o', True)); return s, {e: D.build(e, m) for e in els}
def put(R, f, at=None, yaw=0.):
    """đặt rồng theo khung hình; at = dời tâm thân về đây"""
    d, arm, body, ol = R; D.pose(arm, f['pose']); M = f['world'].copy()
    if at is not None: M = Matrix.Translation(Vector(at))@Matrix.Rotation(math.radians(yaw), 4, 'Z')@Matrix.Rotation(-f['target'].to_euler('ZXY').z, 4, 'Z')@Matrix.Translation(-f['target'].translation)@M
    arm.matrix_world = M; bpy.context.view_layer.update(); return M@f['world'].inverted()
def tile(ims, cols=2):
    W, H = ims[0].size; S = Image.new('RGB', (cols*W, H*((len(ims)+cols-1)//cols)))
    for i, im in enumerate(ims): S.paste(im, (i % cols*W, i//cols*H))
    return S
IDLE = dict(state='Idle', time=.05, seed=0)
def try_(js, el='Fire', cam=None, res=(480, 360), out='/tmp/try.png', samples=5, ride=False):
    shots = json.loads(js); s, R = setup([el], res, samples); ims = []; e = rider() if ride else None
    for sh, fr in zip(shots, run(el, shots)):
        for f in fr:
            X = put(R[el], f, (0, 0, 3.0) if sh.get('air') else (0, 0, 0), sh.get('yaw', 0))
            if e: e.matrix_world = X@f['seat']
            D.aim(*(sh.get('cam') or cam or ((21, -21, 9), (0, .6, 3.0), 70))); im = grab(); label(im, sh.get('name', sh['state']), (8, 6), 14); ims.append(im)
    tile(ims, min(4, len(ims)) if len(ims) != 2 else 2).save(out)
def sheet(el, res=(1000, 750), samples=20):
    s, R = setup([el], res, samples); sh = disc(0, .3, 1.7, 3.2); e = rider(); hide = lambda v: [setattr(o, 'hide_render', v) for o in e.children]; ims = []; idle, look = (f[0] for f in run(el, [IDLE, dict(state='Idle', time=3.4)])); hide(True)
    for t, f, cam in (('Trước', idle, ((0, -40, 5.2), (0, 0, 3.55), 128)), ('Bên', idle, ((40, .9, 4.2), (0, .85, 3.35), 98)), ('Ba phần tư', look, ((19, -26, 8.5), (0, .5, 3.4), 92))): put(R[el], f); D.aim(*cam); im = grab(); label(im, t); ims.append(im)
    hide(False); X = put(R[el], idle); e.matrix_world = X@idle['seat']; D.aim((29, -14, 7.5), (0, .8, 3.6), 88); im = grab(); label(im, 'Chở nhân vật cao 5 stud'); ims.append(im); tile(ims).save(os.path.join(OUT, f'rong-thieu-nien-{NAME[el]}.png'))
def seascape(at):
    """biển Hạ Long tối giản để thấy tốc độ: núi đá vôi, mây, mặt nước"""
    rng = np.random.default_rng(4); sea = flat('Sea', (.50, .80, .84)); rk = [flat(f'Rock{i}', c) for i, c in enumerate(((.42, .62, .58), (.50, .70, .64), (.58, .76, .70)))]; cl = flat('Cloud', (.985, .99, 1.))
    bpy.ops.mesh.primitive_plane_add(size=2400, location=(*at[:2], -34)); bpy.context.object.data.materials.append(sea)
    for i in range(44):
        a, d = rng.uniform(0, 2*np.pi), rng.uniform(125, 360); h = rng.uniform(26, 74); w = h*rng.uniform(.26, .42); bpy.ops.mesh.primitive_cone_add(vertices=9, radius1=w, radius2=w*.5, depth=h, location=(at[0]+d*math.cos(a), at[1]+d*math.sin(a), -34+h/2)); o = bpy.context.object; o.rotation_euler.z = rng.uniform(0, 6); o.data.materials.append(rk[min(2, int((d-110)/85))])
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=w*.62, location=(o.location.x, o.location.y, -34+h*.97)); q = bpy.context.object; q.scale = (1, 1, .55); q.data.materials.append(rk[min(2, int((d-110)/85))])
    for i in range(26):
        a, d = rng.uniform(0, 2*np.pi), rng.uniform(42, 190); c = np.array([at[0]+d*math.cos(a), at[1]+d*math.sin(a), rng.uniform(-14, 38)])
        for j in range(4): r = rng.uniform(2, 5)*(1+d/120); bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=r, location=c+np.array([(j-1.5)*r*1.1, rng.uniform(-1, 1), rng.uniform(-.4, .6)*r])); o = bpy.context.object; o.scale.z = .55; o.data.materials.append(cl)
def film(res=(640, 360), samples=8, step=1, out=None, el='Fire', strip=False):
    warm = 1.2; shot = dict(state='Fly', time=warm+4.0, speed=36, air=True, path='curve', every=2, seed=5); s, R = setup([el], res, samples); D.lin; bpy.context.scene.world.node_tree.nodes['Background'].inputs[0].default_value = (*D.lin(np.array((.80, .92, .97))), 1)
    fr = run(el, [shot])[0][int(warm*30):]; P = np.array([f['target'].translation[:] for f in fr]); seascape(P[len(P)//2]); k = np.exp(-((np.arange(-30, 31)/11.)**2)); k /= k.sum(); Q = np.stack([np.convolve(np.pad(P[:, i], 30, mode='reflect', reflect_type='odd'), k, 'valid') for i in range(3)], 1); T = np.gradient(Q, axis=0); T /= np.linalg.norm(T, axis=1, keepdims=True); tmp = tempfile.mkdtemp(); ims = []
    for i in range(0, len(fr), step):
        f = fr[i]; put(R[el], f); u = i/len(fr); az = math.radians(48+64*u); fw = np.array([T[i][0], T[i][1], 0]); fw /= np.linalg.norm(fw); rt = np.array([fw[1], -fw[0], 0]); d = fw*math.cos(az)+rt*math.sin(az); c = Q[i]-T[i]*1.0; D.aim(tuple(c+d*24+np.array([0, 0, 5.5-4*u])), tuple(c), 50); im = grab()
        ims.append(im) if strip else im.save(os.path.join(tmp, f'{len(os.listdir(tmp)):04d}.png'))
    if strip: tile(ims, 4).save(out); return
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-framerate', str(30/step), '-i', os.path.join(tmp, '%04d.png'), '-c:v', 'libx264', '-pix_fmt', 'yuv420p', '-crf', '20', '-movflags', '+faststart', out or os.path.join(OUT, 'rong-thieu-nien-bay.mp4')], check=True)
def fly(res=(1000, 750), samples=20):
    """bốn dáng bay lấy thẳng từ YouthAnimator"""
    c = [(34, -20, 9), (0, 1.0, 3.2), 88]; L = [('Fire', 'Bay lượn', dict(state='Fly', time=2.35, speed=40, air=True, cam=[(30, -22, 9), (0, .9, 3.5), 98]), True), ('Wind', 'Nghiêng mình vào cua', dict(state='Fly', time=2.55, speed=42, turn=1.25, air=True, cam=[(27, -24, 17), (0, 1.0, 3.0), 104]), False),
         ('Ice', 'Lướt nhanh', dict(state='FlyFast', time=2.3, speed=62, climb=.18, air=True, cam=[(31, -23, 9), (0, 1.0, 3.2), 100]), False), ('Storm', 'Lơ lửng và phun hơi', dict(state='Hover', time=3.2, breath=1.0, air=True, cam=[(30, -26, 6), (0, .9, 3.45), 97]), False)]; ims = []
    for el, t, sh, ride in L:
        s, R = setup([el], res, samples); f = run(el, [sh])[0][0]; Xf = put(R[el], f, (0, 0, 3.))
        if ride: e = rider(); e.matrix_world = Xf@f['seat']
        D.aim(*sh['cam']); im = grab(); label(im, t); ims.append(im)
    tile(ims).save(os.path.join(OUT, 'rong-thieu-nien-bay.png'))
def four(res=(1920, 1080), samples=20):
    s, R = setup(list(NAME), res, samples)
    for i, (el, x, y, yaw, t) in enumerate((('Wind', -9.4, 2.0, 38, 3.1), ('Fire', -3.1, -2.6, 24, 3.4), ('Storm', 3.3, -2.6, -24, 2.2), ('Ice', 9.4, 2.0, -38, 4.0))):
        f = run(el, [dict(state='Idle', time=t, seed=i*7+2)])[0][0]; put(R[el], f, (x, y, 0), yaw); o = disc(x, y, 1.8, 3.4); o.rotation_euler.z = math.radians(yaw)
    D.aim((0, -40, 12), (0, 1.0, 3.15), 57); grab().save(os.path.join(OUT, 'bon-rong-thieu-nien.png'))
if __name__ == '__main__':
    a = sys.argv[1:]
    if a[0] == 'try': try_(a[1], *(a[2:3] or ['Fire']), ride='ride' in a)
    elif a[0] == 'sheet': [sheet(e) for e in a[1:]]
    elif a[0] == 'film': film()
    elif a[0] == 'fly': fly(*(((500, 375), 5) if 'test' in a else ()))
    elif a[0] == 'four': four(*(((960, 540), 5) if 'test' in a else ()))
    elif a[0] == 'strip': film((480, 270), 4, 10, '/tmp/strip.png', strip=True)
