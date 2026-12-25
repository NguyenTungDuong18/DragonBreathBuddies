"""Ảnh duyệt trong Blender (gần giống ánh sáng rừng trong Roblox: nắng xiên, trời dịu, bóng đổ).
 blender -b --python art/boss/render_boss.py -- views <mức> <thư mục ra> [góc,góc] [lớp,lớp]
 blender -b --python art/boss/render_boss.py -- pose <json của dump_pose.luau> <thư mục ra> [góc]"""
import sys, os, math, json
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.abspath(os.path.join(HERE, '../..')); sys.path[:0] = [HERE]
import bpy, numpy as np
from mathutils import Matrix, Vector
lin = lambda c: np.where(np.asarray(c) <= .04045, np.asarray(c)/12.92, ((np.clip(c, 0, 1)+.055)/1.055)**2.4)
VIEWS = dict(truoc=((0, -70, 14), (0, 0, 19), 50), ba=((34, -52, 9), (0, -1, 19), 42), sau=((-40, 48, 18), (0, 0, 19), 42), mat=((9, -30, 21), (0, -4, 26), 50), mat2=((0, -26, 25), (0, -4, 26), 45), ben=((70, -4, 14), (0, 0, 19), 50), nguoi=((6, -44, 8.5), (0, 0, 17), 25.7), xa=((20, -130, 9), (0, 0, 16), 50), nguc=((8, -26, 13), (0, -3, 15), 50), chan=((26, -30, 5), (4, -4, 8), 45), cong=((0, -95, 6), (0, 0, 19), 35))

def scene2(res=(900, 800), samples=24):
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
def obj(name, g, neon=False, shift=0, skin=None):
    V, F = np.concatenate(g.V), np.concatenate(g.F); N = np.concatenate(g.N); K = np.concatenate(g.C); me = bpy.data.meshes.new(name); me.from_pydata(V.tolist(), [], F.tolist()); me.polygons.foreach_set('use_smooth', np.ones(len(F), bool)); a = me.color_attributes.new('Col', 'FLOAT_COLOR', 'CORNER'); c = lin(K.reshape(-1, 3)); a.data.foreach_set('color', np.c_[c, np.ones(len(c))].astype(np.float32).ravel())
    if skin: me.uv_layers.new(name='UV').data.foreach_set('uv', skin[0].astype(np.float32).ravel())
    me.normals_split_custom_set(N.reshape(-1, 3).tolist()); me.materials.append(mat(name, neon, skin and skin[1])); o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o); o.location.x = shift; return o
def view(v, path):
    p, t, l = VIEWS[v]; c = bpy.context.scene.camera; c.location = p; c.rotation_euler = (Vector(t)-Vector(p)).to_track_quat('-Z', 'Y').to_euler(); c.data.lens = l; bpy.context.scene.render.filepath = path; bpy.ops.render.render(write_still=True)
def human(at=(16, -20, 0)):
    m = flat('Human', (.42, .45, .5))
    for sx, sy, sz, ox, z in ((2, 1, 2, 0, 3.0), (1.15, 1.15, 1, 0, 4.5), (.9, .9, 2, .5, 1.0), (.9, .9, 2, -.5, 1.0)): bpy.ops.mesh.primitive_cube_add(size=1, location=(at[0]+ox, at[1], z)); o = bpy.context.object; o.scale = (sx, sy, sz); o.data.materials.append(m)
