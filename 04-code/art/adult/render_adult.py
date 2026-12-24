"""Ảnh và phim duyệt. python3 render_adult.py sheet Fire|Wind|Ice|Storm ; fly ; four ; film ; try '<json>' (thử nhanh)
Dáng lấy thẳng từ src/client/AdultAnimator.luau chạy bằng tools/lune, nên ảnh đúng với chuyển động trong game."""
import sys, os, json, subprocess, tempfile, math
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import adult_blend as D, build_adult as B, bpy, numpy as np
from mathutils import Matrix, Vector
from PIL import Image, ImageDraw, ImageFont
OUT = os.environ.get('RENDER_OUT') or os.path.join(B.ROOT, 'renders'); os.makedirs(OUT, exist_ok=True); NAME = dict(Fire='lua', Wind='gio', Ice='bang', Storm='set'); BG = (.93, .95, .97)
FONT = next((p for p in ('C:/Windows/Fonts/arialbd.ttf', '/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf', '/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf') if os.path.exists(p)), None)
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
IDLE = dict(state='Idle', time=.6, seed=0)
def try_(js, el='Fire', cam=None, res=(480, 360), out='/tmp/try.png', samples=5, ride=False):
    shots = json.loads(js); s, R = setup([el], res, samples); ims = []; e = rider() if ride else None
    for sh, fr in zip(shots, run(el, shots)):
        for f in fr:
            X = put(R[el], f, (0, 0, 3.0) if sh.get('air') else (0, 0, 0), sh.get('yaw', 0))
            if e: e.matrix_world = X@f['seat']
            D.aim(*(sh.get('cam') or cam or ((21, -21, 9), (0, .6, 3.0), 70))); im = grab(); label(im, sh.get('name', sh['state']), (8, 6), 14); ims.append(im)
    tile(ims, min(4, len(ims)) if len(ims) != 2 else 2).save(out)
def sheet(el, res=(660, 495), samples=16):
    s, R = setup([el], res, samples); sh = disc(0, 5, 4.4, 11); e = rider(); hide = lambda v: [setattr(o, 'hide_render', v) for o in e.children]; ims = []; idle, look = (f[0] for f in run(el, [IDLE, dict(state='Idle', time=3.2)])); hide(True)
    for t, f, cam in (('Trước', idle, ((0, -80, 9), (0, -2, 7.6), 125)), ('Bên', idle, ((90, 7.2, 10), (0, 7.2, 6.8), 88)), ('Ba phần tư', look, ((44, -48, 16), (0, 4.2, 6.6), 72)), ('Đầu', idle, ((13, -26, 13.4), (0, -5.4, 12.0), 112)), ('Nhìn từ dưới', idle, ((11, -27, 5.6), (0, -5.0, 11.2), 92))): put(R[el], f); D.aim(*cam); im = grab(); label(im, t, (18, 12), 24); ims.append(im)
    hide(False); X = put(R[el], idle); e.matrix_world = X@idle['seat']; D.aim((46, -18, 14), (0, .4, 7.4), 80); im = grab(); label(im, 'Chở nhân vật cao 5 stud', (18, 12), 24); ims.append(im); tile(ims, 3).save(os.path.join(OUT, f'rong-truong-thanh-{NAME[el]}.png'))
def four(res=(1920, 860), samples=16):
    s, R = setup(list(NAME), res, samples)
    for i, (el, x, y, yaw, t) in enumerate((('Wind', -16.6, 4.5, 30, 2.2), ('Fire', -6.0, -3.0, 16, 3.4), ('Storm', 6.2, -3.0, -16, 1.2), ('Ice', 18.6, 4.5, -36, 3.2))): f = run(el, [dict(state='Idle', time=t, seed=i*7+2)])[0][0]; put(R[el], f, (x, y, 0), yaw); a = math.radians(yaw); o = disc(x-5*math.sin(a), y+5*math.cos(a), 4, 10); o.rotation_euler.z = a
    D.aim((0, -80, 12), (.6, 0, 7.9), 59); grab().save(os.path.join(OUT, 'bon-rong-truong-thanh.png'))
def poses(name, L, res=(960, 640), samples=14):
    ims = []
    for el, t, sh, ride in L:
        s, R = setup([el], res, samples); f = run(el, [sh])[0][0]; air = sh.get('air'); Xf = put(R[el], f, (0, 0, 6.) if air else (0, 0, 0))
        if not air: disc(0, 5, 4.4, 11)
        if ride: e = rider(); e.matrix_world = Xf@f['seat']
        D.aim(*sh['cam']); im = grab(); label(im, t); ims.append(im)
    tile(ims).save(os.path.join(OUT, name))
def fly(): poses('rong-truong-thanh-bay.png', [('Fire', 'Bay lượn', dict(state='Fly', time=3.2, speed=45, air=True, ridden=True, cam=[(60, -44, 20), (0, 4.6, 6.4), 74]), True), ('Wind', 'Nghiêng mình vào cua', dict(state='Fly', time=2.6, speed=45, turn=.9, air=True, cam=[(40, -40, 44), (0, 5, 5), 68]), True),
    ('Ice', 'Lướt nhanh', dict(state='FlyFast', time=2.6, speed=60, climb=.12, air=True, cam=[(64, -30, 14), (0, 6, 5.0), 64]), False), ('Storm', 'Lơ lửng và phun hơi', dict(state='Hover', time=3.6, breath=1.2, air=True, cam=[(58, -50, 13), (0, 3.4, 5.6), 66]), False)])
def ground(): poses('rong-truong-thanh-dang.png', [('Fire', 'Gầm', dict(state='Roar', time=.78, cam=[(40, -56, 11), (0, 3, 8.4), 72]), False), ('Ice', 'Cúi mình mời lên lưng', dict(state='Bow', time=2.2, cam=[(52, -46, 22), (0, 2.5, 3.6), 70]), False),
    ('Storm', 'Ngoảnh đầu phun bên hông', dict(state='Idle', time=2.4, breath=1.4, aim=[-30, 3, 6], ridden=True, cam=[(56, -44, 18), (0, 4.6, 6.4), 72]), True), ('Wind', 'Chạy', dict(state='Run', time=1.75, speed=28, cam=[(76, -6, 12), (0, 6.4, 6.8), 72]), False)])
def grow(res=(1920, 860), samples=16):
    s, R = setup(['Fire'], res, samples); put(R['Fire'], run('Fire', [IDLE])[0][0]); m = dict(body=D.mat('b2'), outline=D.mat('o2', True)); g = bpy.data.materials.new('G'); g.use_nodes = True; g.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value = (.42, .45, .5, 1)
    for z, x, sz in ((1, .5, (.95, .95, 1.96)), (1, -.5, (.95, .95, 1.96)), (3, 0, (2, 1, 1.96)), (3, 1.5, (.95, .95, 1.96)), (3, -1.5, (.95, .95, 1.96)), (4.5, 0, (1.15, 1.15, 1))): bpy.ops.mesh.primitive_cube_add(size=1, location=(z*0-0, -28.6+x, z)); o = bpy.context.object; o.scale = (sz[1], sz[0], sz[2]); o.data.materials.append(g)
    for f, y in (('dragon/BabyDragons.blend', -23.8), ('youth/YouthDragons.blend', -16.8)):
        with bpy.data.libraries.load(os.path.join(B.ROOT, 'art', f)) as (a, b): b.objects = [n for n in a.objects if n.endswith('Fire') and not n.startswith('Rig')]
        for o in b.objects:
            if o.type != 'MESH': continue
            o.parent = None; o.modifiers.clear(); s.collection.objects.link(o); o.matrix_world = Matrix.Translation((0, y, 0)); o.data.materials.clear(); o.data.materials.append(m['outline' if 'utline' in o.name else 'body']); o.visible_shadow = 'utline' not in o.name
    D.aim((110, -3.2, 10), (0, -3.2, 6.6), 70); im = grab(); [label(im, t, (x, 780), 28) for t, x in (('Người chơi', 14), ('Bé', 260), ('Thiếu niên', 440), ('Trưởng thành (cấp 25)', 1080))]; im.save(os.path.join(OUT, 'lon-len.png'))
def compare(res=(960, 720), samples=14):
    """trước (phác thảo) và sau"""
    old = Image.open(os.path.join(OUT, 'phac-thao-truong-thanh-lua.png')).convert('RGB'); s, R = setup(['Fire'], res, samples); f = run('Fire', [IDLE])[0][0]; put(R['Fire'], f); ims = []
    for box, cam, t in (((1000, 0, 2000, 750), ((15, -28, 13.4), (0, -4.8, 11.6), 84), 'Đầu'), ((0, 0, 1000, 750), ((90, 7.2, 10), (0, 7.2, 6.8), 88), 'Bên')): a = old.crop(box); a.paste(BG_, (690, 10, 1000, 60)) if box[0] else None; a.paste(BG_, (0, 0, 260, 60)); a = a.resize(res); label(a, 'Phác thảo'); D.aim(*cam); b = grab(); label(b, 'Bản mới'); ims += [a, b]
    tile(ims).save(os.path.join(OUT, 'truong-thanh-truoc-sau.png'))
BG_ = tuple(int(255*c+.5) for c in BG)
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
    warm = 1.2; shot = dict(state='Fly', time=warm+4.0, speed=42, air=True, path='curve', every=2, seed=5); s, R = setup([el], res, samples); D.lin; bpy.context.scene.world.node_tree.nodes['Background'].inputs[0].default_value = (*D.lin(np.array((.80, .92, .97))), 1)
    fr = run(el, [shot])[0][int(warm*30):]; P = np.array([f['target'].translation[:] for f in fr]); seascape(P[len(P)//2]); k = np.exp(-((np.arange(-30, 31)/11.)**2)); k /= k.sum(); Q = np.stack([np.convolve(np.pad(P[:, i], 30, mode='reflect', reflect_type='odd'), k, 'valid') for i in range(3)], 1); T = np.gradient(Q, axis=0); T /= np.linalg.norm(T, axis=1, keepdims=True); tmp = tempfile.mkdtemp(); ims = []
    for i in range(0, len(fr), step):
        f = fr[i]; put(R[el], f); u = i/len(fr); az = math.radians(48+64*u); fw = np.array([T[i][0], T[i][1], 0]); fw /= np.linalg.norm(fw); rt = np.array([fw[1], -fw[0], 0]); d = fw*math.cos(az)+rt*math.sin(az); c = Q[i]-T[i]*4.5+np.array([0, 0, 1.5]); D.aim(tuple(c+d*58+np.array([0, 0, 13-9*u])), tuple(c), 52); im = grab()
        ims.append(im) if strip else im.save(os.path.join(tmp, f'{len(os.listdir(tmp)):04d}.png'))
    if strip: tile(ims, 4).save(out); return
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-framerate', str(30/step), '-i', os.path.join(tmp, '%04d.png'), '-c:v', 'libx264', '-pix_fmt', 'yuv420p', '-crf', '20', '-movflags', '+faststart', out or os.path.join(OUT, 'rong-truong-thanh-bay.mp4')], check=True)
if __name__ == '__main__':
    a = sys.argv[1:]
    if a[0] == 'try': try_(a[1], *(a[2:3] or ['Fire']), ride='ride' in a)
    elif a[0] == 'sheet': [sheet(e) for e in a[1:]]
    else: [globals()[x]() for x in a]
