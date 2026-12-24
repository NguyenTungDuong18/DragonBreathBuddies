"""Ảnh và phim duyệt cảnh lên rồng. python3 render_ride.py strip Youth|Adult [test] ; film Youth|Adult out.mp4
Dáng người và rồng lấy thẳng từ src/client/Rider/*.luau và *Animator.luau chạy bằng tools/lune."""
import sys, os, json, subprocess, tempfile, math
KIND = sys.argv[2]; HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.join(HERE, '..', '..'); sys.path.insert(0, os.path.join(ROOT, 'art', KIND.lower()))
import bpy, numpy as np
from mathutils import Matrix, Vector
if KIND == 'Adult': import render_adult as R
else: import render_youth as R
D = R.D
R.FONT = R.FONT or next((p for p in ('C:/Windows/Fonts/arialbd.ttf', 'C:/Windows/Fonts/arial.ttf') if os.path.exists(p)), None)
BOX = dict(LowerTorso=((0, .2, 0), (1.9, .44, .95)), UpperTorso=((0, .8, 0), (1.95, 1.62, .98)), Head=((0, .62, 0), (1.18, 1.18, 1.18)))
for s, x in (('Left', -1), ('Right', 1)):
    BOX.update({s+'UpperArm': ((x*.5, -.394, 0), (.9, 1.2, .9)), s+'LowerArm': ((0, -.259, 0), (.86, 1.08, .86)), s+'Hand': ((0, -.15, 0), (.88, .36, .88)), s+'UpperLeg': ((0, -.421, 0), (.92, 1.24, .94)), s+'LowerLeg': ((0, -.42, 0), (.88, 1.2, .9)), s+'Foot': ((0, -.13, -.08), (.92, .26, 1.1))})
SKIN = (.98, .80, .64)
COL = dict(Youth=dict(top=(.16, .62, .68), arm=(.98, .80, .64), leg=(.20, .27, .52), foot=(.97, .97, .97), hair=(.24, .15, .12)), Adult=dict(top=(.13, .20, .42), arm=(.90, .92, .96), leg=(.12, .13, .20), foot=(.86, .62, .20), hair=(.10, .09, .13)))[KIND]
def solid(name, c):
    m = bpy.data.materials.new(name); m.use_nodes = True; t = m.node_tree; t.nodes.clear(); N = t.nodes.new; e = N('ShaderNodeEmission'); d = N('ShaderNodeBsdfDiffuse'); x = N('ShaderNodeMixShader'); o = N('ShaderNodeOutputMaterial'); v = (*D.lin(np.array(c)), 1); e.inputs[0].default_value = v; d.inputs[0].default_value = v; x.inputs[0].default_value = .5; t.links.new(e.outputs[0], x.inputs[1]); t.links.new(d.outputs[0], x.inputs[2]); t.links.new(x.outputs[0], o.inputs[0]); return m
def person():
    mats = {}; get = lambda c: mats.setdefault(c, solid('P%d' % len(mats), c)); ink = D.mat('pInk', True); out = {}
    ia = None
    def cube(parent, loc, size, c, line=.05):
        nonlocal ia
        x, y, z = loc; w, h, dp = size; bpy.ops.mesh.primitive_cube_add(size=1, location=(-x, z, y)); o = bpy.context.object; o.scale = (w, dp, h); bpy.ops.object.transform_apply(location=False, rotation=False, scale=True); b = o.modifiers.new('b', 'BEVEL'); b.width = .07; b.segments = 2; o.data.materials.append(get(c)); o.parent = parent
        if line:
            q = o.copy(); q.data = o.data.copy(); bpy.context.scene.collection.objects.link(q); q.data.materials.clear(); q.data.materials.append(get((.07, .06, .10))); q.data.flip_normals(); k = 1; q.scale = tuple((a+2*line)/a for a in (w, dp, h)); q.data.materials[0] = LINE; q.visible_shadow = q.visible_diffuse = False
    LINE = bpy.data.materials.new('line'); LINE.use_nodes = True; t = LINE.node_tree; t.nodes.clear(); e = t.nodes.new('ShaderNodeEmission'); e.inputs[0].default_value = (*D.lin(np.array((.10, .08, .14))), 1); tr = t.nodes.new('ShaderNodeBsdfTransparent'); g = t.nodes.new('ShaderNodeNewGeometry'); x = t.nodes.new('ShaderNodeMixShader'); o = t.nodes.new('ShaderNodeOutputMaterial'); t.links.new(g.outputs['Backfacing'], x.inputs[0]); t.links.new(e.outputs[0], x.inputs[1]); t.links.new(tr.outputs[0], x.inputs[2]); t.links.new(x.outputs[0], o.inputs[0])
    for n, (c, s) in BOX.items():
        e = bpy.data.objects.new('J'+n, None); bpy.context.scene.collection.objects.link(e); out[n] = e
        col = COL['top'] if 'Torso' in n else SKIN if n in ('Head', 'LeftHand', 'RightHand') else COL['foot'] if 'Foot' in n else COL['leg'] if 'Leg' in n else COL['top'] if 'Upper' in n else COL['arm']
        if n.startswith('Right') and 'Hand' not in n: col = tuple(v*.82 for v in col)
        cube(e, c, s, col)
        if n == 'Head':
            cube(e, (0, 1.0, .06), (1.28, .52, 1.28), COL['hair']); cube(e, (0, .62, .42), (1.26, .9, .5), COL['hair'], 0)
            for x_ in (-.27, .27): cube(e, (x_, .60, -.60), (.16, .30, .06), (.12, .10, .16), 0)
        if n == 'UpperTorso' and KIND == 'Adult': cube(e, (0, .12, 0), (2.02, .24, 1.06), COL['foot'], 0)
    return out
def dump(fps, marks='', el='Fire', total=''):
    f = tempfile.mktemp('.json'); subprocess.run([os.path.join(ROOT, 'tools', 'lune.exe'), 'run', os.path.join(HERE, 'dump.luau'), KIND, str(fps), f, marks, el]+([str(total)] if total else []), check=True, cwd=ROOT); fr = json.load(open(f)); os.remove(f)
    for p in fr:
        p['pose'] = {k: R.conv(v) for k, v in p['pose'].items()}
        for k in ('world', 'target', 'seat', 'mouth', 'root'): p[k] = R.mat4(p[k])
        p['rider'] = {k: R.mat4(v) for k, v in p['rider'].items()}
    return fr
def put(rig, P, f): d, arm, *_ = rig; D.pose(arm, f['pose']); arm.matrix_world = f['world']; [setattr(P[k], 'matrix_world', m) for k, m in f['rider'].items()]; bpy.context.view_layer.update()
def world(res, samples, sky=(.80, .91, .97)):
    s, rigs = R.setup(['Fire'], res, samples); bpy.context.scene.world.node_tree.nodes['Background'].inputs[0].default_value = (*D.lin(np.array(sky)), 1)
    bpy.ops.mesh.primitive_circle_add(vertices=96, radius=600, fill_type='NGON', location=(0, 0, 0)); g = bpy.context.object; g.data.materials.append(solid('Ground', (.80, .86, .74))); g.data.materials[0].node_tree.nodes['Mix Shader'].inputs[0].default_value = .85
    return rigs['Fire'], person(), g
def head(f): return f['rider']['UpperTorso'].translation
SHOTS = dict(Youth=[(.12, 'Rồng chạy tới'), (.46, 'Vỗ cổ'), (.70, 'Lấy đà'), (.92, 'Chống tay nhảy lên'), (1.10, 'Ngồi xuống, nảy nhẹ'), (3.4, 'Chạy: nhún theo nhịp'), (5.6, 'Bay nhanh: rạp người'), (9.0, 'Chỉ tay khi phun hơi')],
    Adult=[(.36, 'Rồng hạ đầu làm cầu'), (.86, 'Chạy qua mõm'), (1.16, 'Lên cổ rồng'), (1.62, 'Rồng hất, người lộn nhào'), (2.16, 'Đáp một gối, đấm xuống'), (2.80, 'Đứng dậy giữa tiếng gầm'), (7.4, 'Bay nhanh: hạ thấp người'), (10.6, 'Chỉ tay ra lệnh phun hơi')])
def camera(f, i, kind, close=1.):
    T = f['target']; fw = -(T.to_3x3()@Vector((0, 1, 0))); fw.z = 0; fw.normalize(); rt = fw.cross(Vector((0, 0, 1))); h = head(f); base = T.translation
    if kind == 'Youth' and i == 7: c = h*.6+(base+Vector((0, 0, 2.6)))*.4; return c+(rt+fw*.35)*15*close+Vector((0, 0, 4.2)), c, 40
    if kind == 'Youth': c = h*.5+(base+Vector((0, 0, 2.6)))*.5; pos = c+(rt*-1.0+fw*.55)*15*close+Vector((0, 0, 4.2)); return pos, c, 40
    if i in (3, 4, 5): c = h*.6+(base+fw*4+Vector((0, 0, 8)))*.4+Vector((0, 0, .8)); pos = c+(rt*-1.0+fw*(.75 if i == 3 else -.12))*24*close+Vector((0, 0, 5)); return pos, c, 40
    if i < 6: c = h*.42+(base+fw*5+Vector((0, 0, 5.2)))*.58; pos = c+(rt*-1.0+fw*.42)*30*close+Vector((0, 0, 5.5)); return pos, c, 42
    if i == 6: c = h+Vector((0, 0, .3))+fw*1.5; return c-fw*5-rt*21*close+Vector((0, 0, 5)), c, 40
    c = h+Vector((0, 0, .8)); pos = c-fw*19*close-rt*(15 if i == 6 else 19)*close+Vector((0, 0, 6)); return pos, c+fw*3, 40
def strip(test=False, only=None):
    res, sm = ((440, 330), 4) if test else ((640, 480), 7); L = SHOTS[KIND]; fr = dump(60, ','.join(str(t) for t, _ in L)); rig, P, g = world(res, sm); ims = []
    for i, ((t, n), f) in enumerate(zip(L, fr)):
        if only and i not in only: continue
        put(rig, P, f); g.location.z = -60 if t > 5 else 0; pos, c, lens = camera(f, i, KIND); D.aim(tuple(pos), tuple(c), lens); im = R.grab(); ims.append(im); w = res[0]/640; dr = R.ImageDraw.Draw(im); ft = R.ImageFont.truetype(R.FONT, int(21*w)); t_ = f'{i+1}. {n}'; dr.rectangle((0, 0, dr.textlength(t_, font=ft)+28*w, 38*w), fill=(247, 249, 252)); dr.text((14*w, 7*w), t_, fill=(60, 66, 84), font=ft)
    o = R.tile(ims, 4 if len(ims) > 4 else 2)
    if not test: o = o.resize((2000, round(o.height*2000/o.width)), 3)
    o.save(os.environ.get('RIDE_OUT') or ('/tmp/ride_%s.png' % KIND if test else os.path.join(ROOT, 'renders', 'leo-rong-%s.png' % ('thieu-nien' if KIND == 'Youth' else 'truong-thanh'))))
def film(out, fps=15, res=(720, 406), sm=3):
    total = 1.3+4.2 if KIND == 'Youth' else 2.7+4.6; fr = dump(fps, total=total); rig, P, g = world(res, sm); tmp = tempfile.mkdtemp(); C = None; A = None
    # vài cột mốc để thấy tốc độ
    m = [solid('Pillar%d' % i, c) for i, c in enumerate(((.55, .72, .66), (.66, .79, .72)))]; rng = np.random.default_rng(3)
    for i in range(40):
        a, d = rng.uniform(0, 2*np.pi), rng.uniform(55, 190); h = rng.uniform(14, 46); bpy.ops.mesh.primitive_cone_add(vertices=8, radius1=h*.3, radius2=h*.14, depth=h, location=(d*math.cos(a), d*math.sin(a), h/2)); bpy.context.object.data.materials.append(m[i % 2])
    for i, f in enumerate(fr):
        put(rig, P, f); T = f['target']; fw = -(T.to_3x3()@Vector((0, 1, 0))); fw.z = 0; fw.normalize(); rt = fw.cross(Vector((0, 0, 1))); h = head(f); u = min(1, max(0, (f['t']-(1.25 if KIND == 'Youth' else 2.6))/1.2)); u = u*u*(3-2*u); big = KIND == 'Adult'; root = f['root'].translation
        c0 = (root*.5+(T.translation+fw*(4 if big else 0)+Vector((0, 0, 5 if big else 2.6)))*.5); p0 = c0+(rt*-1+fw*.45)*(33 if big else 15)+Vector((0, 0, 6 if big else 4)); c1 = root+Vector((0, 0, 1))+fw*(5 if big else 2); p1 = root-fw*(17 if big else 10)-rt*(13 if big else 7)+Vector((0, 0, 7 if big else 4)); c, p = c0.lerp(c1, u), p0.lerp(p1, u)
        k = 1 if C is None else .28; C = c if C is None else C.lerp(c, k); A = p if A is None else A.lerp(p, k); D.aim(tuple(A), tuple(C), 38); D.shot(os.path.join(tmp, f'{i:04d}.png'))
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-framerate', str(fps), '-i', os.path.join(tmp, '%04d.png'), '-c:v', 'libx264', '-pix_fmt', 'yuv420p', '-crf', '21', '-movflags', '+faststart', out], check=True)
if __name__ == '__main__':
    if sys.argv[1] == 'strip': strip('test' in sys.argv, [int(x) for x in sys.argv[4].split(',')] if len(sys.argv) > 4 else None)
    else: film(sys.argv[3])
