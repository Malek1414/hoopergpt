"""HooperGPT Driveway v0 kit + v1 camera concept - first layout.

Builds the kit that puts a spare iPhone on top of a driveway backboard, the regulation hoop it
clamps to, and the v1 sealed camera on the same clamp. Exports one bed-oriented STL per printed
part and renders the stills for the design PDF.

  01 clamp body     02 clamp jaw      03 receiver (50 deg, detents 45/50/55)
  04 cradle         05 bumpers L/R    06 pole hook (painter's pole)
  07 cable clip     08 grip slider    + bought hardware, v1 concept

Run:
  blender --background --python cad/blender/driveway_v0/build_driveway_v0.py
  ... -- --stl-only            STLs + integrity gate, no renders
  ... -- --renders-only        renders, skip the STL export
  ... -- --only=hero,closeup   render a subset
  ... -- --preview             fast layout check (64 spp, 960x600)

Construction units are mm, Z up, Y = out of the board face toward the court, X = across the
board. Every modelled object hangs under one ROOT empty scaled 0.001, so cameras, lights and
depth of field work in metres. Photo shots render in Cycles (Metal GPU when available),
side_geometry in EEVEE. Renders use Bevel + Weighted Normal modifiers; STLs are exported from
the raw meshes, so the printed geometry is exactly what the parameters below say.
"""
import bpy, bmesh, math, sys, struct, subprocess, time
from pathlib import Path
from mathutils import Vector, Matrix

OUT = Path(__file__).resolve().parent
IMAGES, EXPORT = OUT / 'renders', OUT / 'STL'
REPO = OUT.parents[2]
ARGS = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
STL_ONLY, RENDERS_ONLY, PREVIEW = '--stl-only' in ARGS, '--renders-only' in ARGS, '--preview' in ARGS
ONLY = next((a.split('=', 1)[1].split(',') for a in ARGS if a.startswith('--only=')), None)
# --cam=x,y,z,tx,ty,tz,lens[,fstop]  overrides the camera of the --only shot (framing iterations)
CAM = next(([float(v) for v in a.split('=', 1)[1].split(',')] for a in ARGS if a.startswith('--cam=')), None)
ASSETS = OUT / 'assets'                     # Poly Haven CC0, see README
HDRI = ASSETS / 'suburban_parking_area_4k.exr'
HDRI_SUN_PHI = -38.5      # measured: brightest pixel at u=0.607 -> phi = 180 - 360 u (Blender equirect)

# ---------------------------------------------------------------- the hoop (consumer in-ground)
RIM_Z, RIM_ID, RIM_TUBE, RIM_CY = 3048.0, 457.0, 16.0, 381.0   # rim top, inner dia, tube, centre from face
BOARD_W, BOARD_BOT, BOARD_TOP = 1372.0, 2896.0, 3734.0          # 54" acrylic board
FRAME_D, FRAME_H = 40.0, 30.0                                   # aluminium frame profile
POLE_Y, POLE_TOP = -900.0, 3620.0
ARM_ZS = (3550.0, 3150.0)
FT_Y = 4570.0                     # free-throw line, from the board face
THREE_R = 6020.0                  # high-school 3-pt radius, from the rim centre

# ---------------------------------------------------------------- the kit
TILT = 50.0                       # lens axis below horizontal
VFOV = 68.0                       # ultra-wide, landscape 16:9
PLANE = math.radians(90 - TILT)   # cradle plane: rotation about X
C0 = Vector((0.0, -10.0, 3790.0))           # cradle origin: lower long edge, court face
M_CR = Matrix.Translation(C0) @ Matrix.Rotation(PLANE, 4, 'X')
U = Vector((0, math.cos(PLANE), math.sin(PLANE)))     # up the cradle plane (toward the court)
N = Vector((0, -math.sin(PLANE), math.cos(PLANE)))    # screen-side normal; the lens looks along -N
L, H, D, WALL = 189.0, 86.0, 17.0, 3.0      # cradle outer; pocket 165 x 80 x 14 + slider bay
PY, PZ = -30.0, 3756.0                      # receiver M6 pivot (y, z)
DETENT_R = 52.0                             # plunger radius from the pivot; holes every 5 deg
SCREW_Z = BOARD_TOP - FRAME_H / 2           # M8 thumbscrew axis, mid frame
LENS_LOCAL = Vector((66.5, 56.5, -1.0))     # ultra-wide, phone in orientation 1 (cradle frame)
LIFT = 110.0                                # pole_lift: cradle raised along U

SUN_EL, SUN_AZ = 6.0, 40.0      # sun lamp aligned to the HDRI sun (5.3 deg up)       # golden hour; azimuth from +Y toward -X
PARTS, BASE, COLLS = [], {}, {}

# ================================================================ helpers
def coll(name):
    if name not in COLLS:
        c = bpy.data.collections.new(name); bpy.context.scene.collection.children.link(c); COLLS[name] = c
    return COLLS[name]

def put(o, cname, m=None):
    for old in list(o.users_collection): old.objects.unlink(o)
    coll(cname).objects.link(o)
    if m is not None and hasattr(o.data, 'materials'):
        o.data.materials.clear(); o.data.materials.append(m)
    return o

def select_only(o):
    bpy.ops.object.select_all(action='DESELECT'); o.select_set(True)
    bpy.context.view_layer.objects.active = o

def apply_all(o):
    select_only(o); bpy.ops.object.transform_apply(location=True, rotation=True, scale=True); return o

def boolean(a, b, op):
    select_only(a)
    md = a.modifiers.new(op, 'BOOLEAN'); md.operation = op; md.object = b
    try: md.solver = 'EXACT'
    except TypeError: pass
    bpy.ops.object.modifier_apply(modifier=md.name)
    bpy.data.objects.remove(b, do_unlink=True); return a

def union(a, *bs):
    for b in bs: boolean(a, b, 'UNION')
    return a

def cut(a, *bs):
    for b in bs: boolean(a, b, 'DIFFERENCE')
    return a

def bx(name, x0, x1, y0, y1, z0, z1):
    bpy.ops.mesh.primitive_cube_add(size=1, location=((x0+x1)/2, (y0+y1)/2, (z0+z1)/2))
    o = bpy.context.object; o.name = name; o.scale = (x1-x0, y1-y0, z1-z0); return apply_all(o)

def cyl(name, d, a0, a1, axis='Z', at=(0.0, 0.0), n=64):
    """Cylinder along `axis` from a0 to a1; `at` = the other two coordinates in xyz order."""
    bpy.ops.mesh.primitive_cylinder_add(vertices=n, radius=d/2, depth=a1-a0)
    o = bpy.context.object; o.name = name; c = (a0+a1)/2
    if axis == 'X': o.rotation_euler = (0, math.pi/2, 0); o.location = (c, at[0], at[1])
    elif axis == 'Y': o.rotation_euler = (math.pi/2, 0, 0); o.location = (at[0], c, at[1])
    else: o.location = (at[0], at[1], c)
    return apply_all(o)

def mesh_obj(name, verts, faces, recalc=True):
    me = bpy.data.meshes.new(name); me.from_pydata(verts, [], faces); me.update()
    o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
    if recalc:
        bm = bmesh.new(); bm.from_mesh(me)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:]); bm.to_mesh(me); bm.free()
    return o

def prism(name, pts, a0, a1, axis):
    """Extrude a polygon along `axis`; pts are (y,z) for X, (x,z) for Y, (x,y) for Z."""
    def p3(u, v, a): return (a, u, v) if axis == 'X' else (u, a, v) if axis == 'Y' else (u, v, a)
    n = len(pts)
    verts = [p3(u, v, a) for a in (a0, a1) for (u, v) in pts]
    faces = [tuple(range(n)), tuple(range(n, 2*n))] + [(i, (i+1) % n, (i+1) % n + n, i+n) for i in range(n)]
    return mesh_obj(name, verts, faces)

def rr(name, w, h, r, z0, z1, xy=(0, 0), steps=12):
    """Rounded rectangle w x h in XY, extruded z0..z1."""
    r = max(0.01, min(r, w/2-.01, h/2-.01)); pts = []
    for cx, cy, a0 in ((w/2-r, h/2-r, 0), (-w/2+r, h/2-r, 90), (-w/2+r, -h/2+r, 180), (w/2-r, -h/2+r, 270)):
        for i in range(steps+1):
            a = math.radians(a0 + i*90/steps)
            pts.append((cx + r*math.cos(a) + xy[0], cy + r*math.sin(a) + xy[1]))
    return prism(name, pts, z0, z1, 'Z')

def xform(o, M):
    o.data.transform(M); o.data.update(); return o

def finish(o, width=1.0, segments=3, angle=35):
    """Render-only realism: rounded edges, smooth shading, weighted normals. STLs ignore it."""
    b = o.modifiers.new('bevel', 'BEVEL'); b.width = width; b.segments = segments
    b.limit_method = 'ANGLE'; b.angle_limit = math.radians(angle); b.use_clamp_overlap = True
    try: b.harden_normals = True
    except AttributeError: pass
    for p in o.data.polygons: p.use_smooth = True
    w = o.modifiers.new('wn', 'WEIGHTED_NORMAL'); w.keep_sharp = True
    return o

def smooth(o):
    for p in o.data.polygons: p.use_smooth = True
    return o

def curve(name, pts, r, kind='BEZIER', closed=False):
    cu = bpy.data.curves.new(name, 'CURVE'); cu.dimensions = '3D'; cu.bevel_depth = r
    cu.bevel_resolution = 4; cu.resolution_u = 24; cu.use_fill_caps = True
    if kind == 'BEZIER':
        sp = cu.splines.new('BEZIER'); sp.bezier_points.add(len(pts) - 1)
        for bp, p in zip(sp.bezier_points, pts):
            bp.co = p; bp.handle_left_type = bp.handle_right_type = 'AUTO'
    else:
        sp = cu.splines.new('POLY'); sp.points.add(len(pts) - 1)
        for pt, p in zip(sp.points, pts): pt.co = (*p, 1)
    sp.use_cyclic_u = closed
    o = bpy.data.objects.new(name, cu); bpy.context.scene.collection.objects.link(o); return o

def helix(name, x0, x1, y, z, r=3.4, turns=6, wire=0.55):
    n = turns * 18
    pts = [(x0 + (x1-x0)*i/n, y + r*math.cos(2*math.pi*turns*i/n), z + r*math.sin(2*math.pi*turns*i/n))
           for i in range(n+1)]
    return curve(name, pts, wire, 'POLY')

def text(name, body, size, cname, m, extrude=0.6):
    cu = bpy.data.curves.new(name, 'FONT'); cu.body = body; cu.size = size
    cu.align_x = 'CENTER'; cu.align_y = 'CENTER'; cu.extrude = extrude
    o = bpy.data.objects.new(name, cu); coll(cname).objects.link(o); o.data.materials.append(m)
    o.visible_shadow = False
    return o

def look_quat(loc, tgt):
    return (Vector(tgt) - Vector(loc)).to_track_quat('-Z', 'Y')

# ================================================================ materials
MAT = {}

def new_mat(name):
    m = bpy.data.materials.new(name)
    try: m.use_nodes = True
    except Exception: pass
    MAT[name] = m; return m

def P(m): return m.node_tree.nodes['Principled BSDF']

def nn(m, kind, **inputs):
    n = m.node_tree.nodes.new(kind)
    for k, v in inputs.items(): n.inputs[k.replace('_', ' ')].default_value = v
    return n

def ln(m, a, b): m.node_tree.links.new(a, b)

def sock(sockets, name):
    return next(s for s in sockets if s.name == name and s.enabled)

def principled(name, rgb, rough=0.5, metal=0.0, **extra):
    m = new_mat(name); p = P(m)
    p.inputs['Base Color'].default_value = (*rgb, 1)
    p.inputs['Roughness'].default_value = rough
    p.inputs['Metallic'].default_value = metal
    for k, v in extra.items(): p.inputs[k.replace('_', ' ')].default_value = v
    m.diffuse_color = (*rgb, 1)
    return m

def ocoords(m): return m.node_tree.nodes.new('ShaderNodeTexCoord').outputs['Object']

def bump(m, height, strength, distance):
    b = nn(m, 'ShaderNodeBump', Strength=strength, Distance=distance)
    ln(m, height, b.inputs['Height']); ln(m, b.outputs['Normal'], P(m).inputs['Normal']); return b

def noise(m, vec, scale, detail=4.0, rough=0.5):
    n = nn(m, 'ShaderNodeTexNoise', Scale=scale, Detail=detail, Roughness=rough); ln(m, vec, n.inputs['Vector']); return n

def remap(m, val, a, b, c, d):
    r = nn(m, 'ShaderNodeMapRange', From_Min=a, From_Max=b, To_Min=c, To_Max=d)
    ln(m, val, r.inputs['Value']); return r.outputs['Result']

def mix_rgb(m, fac, c1, c2):
    x = m.node_tree.nodes.new('ShaderNodeMix'); x.data_type = 'RGBA'
    ln(m, fac, sock(x.inputs, 'Factor'))
    for s, c in ((sock(x.inputs, 'A'), c1), (sock(x.inputs, 'B'), c2)):
        if isinstance(c, tuple): s.default_value = (*c, 1)
        else: ln(m, c, s)
    return sock(x.outputs, 'Result')

def math_node(m, op, a, b=None, c=None):
    n = m.node_tree.nodes.new('ShaderNodeMath'); n.operation = op
    for i, v in enumerate((a, b, c)):
        if v is None: continue
        if isinstance(v, (int, float)): n.inputs[i].default_value = v
        else: ln(m, v, n.inputs[i])
    return n.outputs[0]

def mat_asa(name, rgb, bands, wear=False):
    """Printed ASA: matte, 0.2 mm layer lines across the print direction, slight colour and
    roughness variation; `wear` lightens the sharpest edges (handled, scuffed orange parts)."""
    m = principled(name, rgb, 0.56, Sheen_Weight=0.25, Sheen_Roughness=0.4, Coat_Weight=0.04, Coat_Roughness=0.6)
    oc = ocoords(m)
    w = m.node_tree.nodes.new('ShaderNodeTexWave'); w.wave_type = 'BANDS'; w.bands_direction = bands
    w.inputs['Scale'].default_value = 2*math.pi / (20*0.2)
    w.inputs['Distortion'].default_value = 0.3; w.inputs['Detail'].default_value = 1.0
    ln(m, oc, w.inputs['Vector'])
    grain = noise(m, oc, 0.9, 4)
    h = math_node(m, 'MULTIPLY_ADD', grain.outputs['Fac'], 0.4, w.outputs['Fac'])
    bump(m, h, 0.28, 0.00003)
    blotch = noise(m, oc, 0.012, 4).outputs['Fac']
    col = mix_rgb(m, remap(m, blotch, 0.3, 0.7, 0, 1), tuple(c*0.94 for c in rgb), tuple(min(1, c*1.04) for c in rgb))
    rough = remap(m, noise(m, oc, 0.025, 3).outputs['Fac'], 0.3, 0.7, 0.5, 0.64)
    if wear:
        geo = m.node_tree.nodes.new('ShaderNodeNewGeometry')
        edge = remap(m, geo.outputs['Pointiness'], 0.53, 0.60, 0.0, 1.0)
        patchy = remap(m, noise(m, oc, 0.09, 6).outputs['Fac'], 0.45, 0.62, 0.0, 1.0)
        k = math_node(m, 'MULTIPLY', edge, patchy)
        col = mix_rgb(m, k, col, (0.93, 0.52, 0.36))
        rough = math_node(m, 'MULTIPLY_ADD', k, 0.2, rough)
    ln(m, col, P(m).inputs['Base Color']); ln(m, rough, P(m).inputs['Roughness'])
    return m

def mat_alu(name, axis):
    m = principled(name, (0.66, 0.67, 0.69), 0.3, 1.0, Anisotropic=0.6)
    oc = ocoords(m)
    mp = m.node_tree.nodes.new('ShaderNodeMapping')
    mp.inputs['Scale'].default_value = {'X': (0.002, 1, 1), 'Y': (1, 0.002, 1), 'Z': (1, 1, 0.002)}[axis]
    ln(m, oc, mp.inputs['Vector'])
    n = noise(m, mp.outputs['Vector'], 4.0, 10, 0.6)
    ln(m, remap(m, n.outputs['Fac'], 0.35, 0.65, 0.24, 0.44), P(m).inputs['Roughness'])
    bump(m, n.outputs['Fac'], 0.12, 0.00004)
    return m

def mat_powder(name, rgb, rough=0.42):
    m = principled(name, rgb, rough, Coat_Weight=0.15, Coat_Roughness=0.3)
    bump(m, noise(m, ocoords(m), 0.6, 3).outputs['Fac'], 0.12, 0.0002)
    return m

def mat_emit(name, rgb, strength):
    m = new_mat(name); nodes = m.node_tree.nodes
    out = next(n for n in nodes if n.type == 'OUTPUT_MATERIAL')
    for n in list(nodes):
        if n.type == 'BSDF_PRINCIPLED': nodes.remove(n)
    e = nodes.new('ShaderNodeEmission'); e.inputs['Color'].default_value = (*rgb, 1)
    e.inputs['Strength'].default_value = strength
    m.node_tree.links.new(e.outputs[0], out.inputs['Surface'])
    m.diffuse_color = (*rgb, 1); return m

def uv_tiles(o, size):
    """UVs in tile units straight from the mm coordinates (top faces XY, sides by their plane)."""
    me = o.data; bm = bmesh.new(); bm.from_mesh(me)
    uv = bm.loops.layers.uv.verify()
    for f in bm.faces:
        n = f.normal
        for lp in f.loops:
            c = lp.vert.co
            if abs(n.z) > 0.7: lp[uv].uv = (c.x/size, c.y/size)
            elif abs(n.x) > abs(n.y): lp[uv].uv = (c.y/size, c.z/size)
            else: lp[uv].uv = (c.x/size, c.z/size)
    bm.to_mesh(me); bm.free(); return o

def img(m, stem, colour):
    t = m.node_tree.nodes.new('ShaderNodeTexImage')
    t.image = bpy.data.images.load(str(ASSETS / f'{stem}_2k.jpg'), check_existing=True)
    if not colour: t.image.colorspace_settings.name = 'Non-Color'
    t.interpolation = 'Cubic'
    ln(m, m.node_tree.nodes.new('ShaderNodeUVMap').outputs['UV'], t.inputs['Vector'])
    return t

def mat_pbr(name, stem, *, hue=0.5, sat=1.0, val=1.0, macro=0.12, normal=1.0, rough_k=1.0, extra=None, tint=(1, 1, 1)):
    """Poly Haven diffuse / roughness / GL normal / displacement on the mesh UVs, plus a large-scale
    brightness variation so a 2.5 m tile never reads as a repeat. `extra(m, col, height)` may
    add detail (joints, chalk) before the sockets are wired."""
    m = principled(name, (0.5, 0.5, 0.5), 0.8)
    hs = nn(m, 'ShaderNodeHueSaturation', Hue=hue, Saturation=sat, Value=val)
    ln(m, img(m, f'{stem}_diff', True).outputs['Color'], hs.inputs['Color'])
    k = remap(m, noise(m, ocoords(m), 0.00022, 3, 0.5).outputs['Fac'], 0.3, 0.7, 1.0 - macro, 1.0 + macro*0.4)
    mul = m.node_tree.nodes.new('ShaderNodeMix'); mul.data_type = 'RGBA'; mul.blend_type = 'MULTIPLY'
    sock(mul.inputs, 'Factor').default_value = 1.0
    ln(m, hs.outputs['Color'], sock(mul.inputs, 'A')); ln(m, k, sock(mul.inputs, 'B'))
    col, height = sock(mul.outputs, 'Result'), img(m, f'{stem}_disp', False).outputs['Color']
    if extra: col, height = extra(m, col, height)
    if tint != (1, 1, 1):
        tn = m.node_tree.nodes.new('ShaderNodeMix'); tn.data_type = 'RGBA'; tn.blend_type = 'MULTIPLY'
        sock(tn.inputs, 'Factor').default_value = 1.0; sock(tn.inputs, 'B').default_value = (*tint, 1)
        ln(m, col, sock(tn.inputs, 'A')); col = sock(tn.outputs, 'Result')
    ln(m, col, P(m).inputs['Base Color'])
    r = math_node(m, 'MULTIPLY', img(m, f'{stem}_rough', False).outputs['Color'], rough_k)
    ln(m, r, P(m).inputs['Roughness'])
    nm = nn(m, 'ShaderNodeNormalMap', Strength=normal)
    ln(m, img(m, f'{stem}_nor_gl', False).outputs['Color'], nm.inputs['Color'])
    b = nn(m, 'ShaderNodeBump', Strength=0.35, Distance=0.002)
    ln(m, height, b.inputs['Height']); ln(m, nm.outputs['Normal'], b.inputs['Normal'])
    ln(m, b.outputs['Normal'], P(m).inputs['Normal'])
    return m

def mat_driveway():
    def joints(m, col, height):
        sep = m.node_tree.nodes.new('ShaderNodeSeparateXYZ'); ln(m, ocoords(m), sep.inputs[0])
        # saw-cut control joints: across every 3 m, and one down the middle
        jy = math_node(m, 'LESS_THAN', math_node(m, 'PINGPONG', sock(sep.outputs, 'Y'), 1500.0), 4.0)
        jx = math_node(m, 'LESS_THAN', math_node(m, 'ABSOLUTE', sock(sep.outputs, 'X')), 4.0)
        joint = math_node(m, 'MAXIMUM', jy, jx)
        # chalk free-throw mark: a short scuffed line, 15 ft from the board
        cy_ = math_node(m, 'LESS_THAN', math_node(m, 'ABSOLUTE', math_node(m, 'SUBTRACT', sock(sep.outputs, 'Y'), FT_Y)), 22.0)
        cx_ = math_node(m, 'LESS_THAN', math_node(m, 'ABSOLUTE', sock(sep.outputs, 'X')), 260.0)
        scuff = remap(m, noise(m, ocoords(m), 0.03, 6).outputs['Fac'], 0.4, 0.6, 0.15, 0.75)
        chalk = math_node(m, 'MULTIPLY', math_node(m, 'MULTIPLY', cy_, cx_), scuff)
        col = mix_rgb(m, joint, col, (0.09, 0.088, 0.085))
        col = mix_rgb(m, chalk, col, (0.92, 0.92, 0.9))
        return col, math_node(m, 'MULTIPLY_ADD', joint, -1.0, height)
    return mat_pbr('driveway concrete', 'brushed_concrete', sat=0.4, val=1.25, macro=0.14, extra=joints, tint=(1.06, 1.0, 0.9))

def mat_lawn():
    return mat_pbr('lawn', 'grass_ground', hue=0.55, sat=1.25, val=0.85, macro=0.25, normal=1.4, rough_k=1.1)

def mat_ball():
    m = principled('basketball', (0.62, 0.17, 0.035), 0.55, Sheen_Weight=0.2)
    oc = ocoords(m); sep = m.node_tree.nodes.new('ShaderNodeSeparateXYZ'); ln(m, oc, sep.inputs[0])
    sx = math_node(m, 'ABSOLUTE', sock(sep.outputs, 'X')); sz = math_node(m, 'ABSOLUTE', sock(sep.outputs, 'Z'))
    sy = math_node(m, 'ABSOLUTE', math_node(m, 'SUBTRACT', math_node(m, 'ABSOLUTE', sock(sep.outputs, 'Y')), 76.0))
    seam = math_node(m, 'LESS_THAN', math_node(m, 'MINIMUM', math_node(m, 'MINIMUM', sx, sz), sy), 2.4)
    ln(m, mix_rgb(m, seam, (0.62, 0.17, 0.035), (0.012, 0.01, 0.01)), P(m).inputs['Base Color'])
    vor = nn(m, 'ShaderNodeTexVoronoi', Scale=0.55); ln(m, oc, vor.inputs['Vector'])
    h = math_node(m, 'MULTIPLY_ADD', seam, -1.5, vor.outputs['Distance'])
    bump(m, h, 0.45, 0.0004)
    return m

def mat_acrylic():
    m = principled('acrylic', (0.96, 0.985, 0.98), 0.02, Transmission_Weight=1.0, IOR=1.49, Specular_IOR_Level=0.75)
    # faint smudges and water spots: patches of slightly rougher surface catch the sky
    ln(m, remap(m, noise(m, ocoords(m), 0.004, 6).outputs['Fac'], 0.5, 0.85, 0.0, 0.07), P(m).inputs['Roughness'])
    return m

def mat_fine(name, rgb, rough, scale, strength, **extra):
    m = principled(name, rgb, rough, **extra)
    bump(m, noise(m, ocoords(m), scale, 6).outputs['Fac'], strength, 0.0001)
    return m

def make_materials():
    M = {}
    for tag, rgb in (('white', (0.80, 0.80, 0.77)), ('orange', (0.85, 0.16, 0.03))):
        for axis in 'XZ': M[f'asa_{tag}_{axis}'] = mat_asa(f'ASA {tag} ({axis} layers)', rgb, axis, tag == 'orange')
    M['tpu'] = mat_fine('TPU 95A', (0.03, 0.03, 0.033), 0.72, 1.5, 0.3, Sheen_Weight=0.3)
    M['alu_X'], M['alu_Z'] = mat_alu('brushed aluminium X', 'X'), mat_alu('brushed aluminium Z', 'Z')
    M['acrylic'] = mat_acrylic()
    M['steel'] = principled('stainless', (0.78, 0.77, 0.75), 0.25, 1.0)
    M['zinc'] = principled('zinc plated', (0.72, 0.73, 0.76), 0.3, 1.0)
    M['rim'] = mat_powder('rim powder coat', (0.72, 0.09, 0.02))
    M['black'] = mat_powder('black powder coat', (0.022, 0.024, 0.027), 0.45)
    M['net'] = mat_fine('nylon cord', (0.84, 0.84, 0.81), 0.8, 3.0, 0.5, Sheen_Weight=0.8)
    M['paint'] = principled('board paint', (0.85, 0.85, 0.85), 0.5)
    M['ti'] = principled('phone titanium', (0.06, 0.06, 0.065), 0.32, 0.85)
    M['backglass'] = principled('back glass', (0.015, 0.015, 0.017), 0.3, Coat_Weight=1.0, Coat_Roughness=0.04)
    M['screen'] = principled('screen glass', (0.004, 0.004, 0.005), 0.02, Coat_Weight=1.0)
    M['lens'] = principled('lens glass', (0.002, 0.002, 0.003), 0.02, Coat_Weight=1.0, Thin_Film_Thickness=280.0)
    M['rubber'] = mat_fine('matte rubber', (0.018, 0.018, 0.019), 0.6, 2.0, 0.2, Sheen_Weight=0.2)
    M['epdm'] = mat_fine('EPDM', (0.02, 0.02, 0.02), 0.9, 1.0, 0.4)
    M['webbing'] = mat_fine('webbing', (0.03, 0.03, 0.035), 0.9, 0.8, 0.5, Sheen_Weight=0.3)
    M['fabric'] = mat_fine('pouch nylon', (0.03, 0.032, 0.036), 0.85, 0.5, 0.4, Sheen_Weight=0.5)
    M['pole_alu'] = mat_alu('painter pole aluminium', 'Z')
    M['plastic_dk'] = principled('dark plastic', (0.025, 0.025, 0.027), 0.45)
    M['concrete'], M['grass'], M['ball'] = mat_driveway(), mat_lawn(), mat_ball()
    M['sweep'] = principled('studio sweep', (0.62, 0.62, 0.64), 0.75)
    M['label'] = mat_emit('callout', (0.03, 0.032, 0.036), 1.0)
    # v1
    M['pc'] = principled('PC housing white', (0.82, 0.82, 0.80), 0.32, Coat_Weight=0.15)
    M['anod'] = mat_fine('anodised heatsink', (0.04, 0.042, 0.046), 0.4, 1.0, 0.15)
    P(M['anod']).inputs['Metallic'].default_value = 1.0
    M['glass_blk'] = principled('black window glass', (0.004, 0.004, 0.005), 0.03, Coat_Weight=1.0)
    M['pcb'] = principled('solder mask', (0.012, 0.06, 0.03), 0.35, Coat_Weight=0.4)
    M['chip'] = principled('chip epoxy', (0.015, 0.015, 0.016), 0.4)
    M['pad'] = principled('thermal pad', (0.25, 0.25, 0.26), 0.85)
    M['led'] = mat_emit('LED diffuser', (1.0, 0.86, 0.68), 18.0)
    # diagram
    M['d_ground'] = principled('diagram ground', (0.5, 0.5, 0.48), 0.9)
    M['d_shooter'] = principled('diagram shooter', (0.16, 0.22, 0.32), 0.6)
    M['d_ray'] = mat_emit('diagram ray', (0.9, 0.32, 0.06), 1.0)
    w = principled('diagram FOV wedge', (0.95, 0.45, 0.12), 0.9, Emission_Color=(0.95, 0.45, 0.12, 1),
                   Emission_Strength=0.6, Alpha=0.22)
    try: w.surface_render_method = 'BLENDED'
    except AttributeError: pass
    M['d_wedge'] = w
    return M

# ================================================================ the hoop + driveway
def make_hoop(M):
    hw, t = BOARD_W / 2, BOARD_TOP
    fr = bx('board frame', -hw, hw, -FRAME_D, 0, BOARD_BOT, t)
    cut(fr, bx('opening', -hw + FRAME_H, hw - FRAME_H, -FRAME_D - 1, 1, BOARD_BOT + FRAME_H, t - FRAME_H))
    put(finish(fr, 1.5), 'board', M['alu_X'])
    put(bx('acrylic', -hw + 15, hw - 15, -23, -17, BOARD_BOT + 15, t - 15), 'board', M['acrylic'])
    sq = bx('shooter square', -305, 305, -16.9, -16.4, 3000, 3457)
    cut(sq, bx('sq in', -255, 255, -17, -16, 3050, 3407))
    put(sq, 'board', M['paint'])
    # rim, bracket, net
    bpy.ops.mesh.primitive_torus_add(major_radius=RIM_ID/2 + RIM_TUBE/2, minor_radius=RIM_TUBE/2,
                                     major_segments=128, minor_segments=20, location=(0, RIM_CY, RIM_Z - RIM_TUBE/2))
    put(smooth(apply_all(bpy.context.object)), 'hoop', M['rim']).name = 'rim'
    br = bx('rim bracket', -70, 70, -17, 150, 2990, 3036)
    union(br, bx('backplate', -90, 90, -60, -23, 2950, 3110), bx('gusset', -8, 8, -17, 120, 2930, 2995))
    put(finish(br, 2), 'hoop', M['rim'])
    put(make_net(), 'hoop', M['net'])
    # board bracket, arms, pole
    put(finish(bx('board bracket', -60, 60, -60, -40, 3100, 3600), 2), 'arm_upper', M['black'])
    put(finish(bx('upper arm', -25, 25, -850, -60, ARM_ZS[0] - 25, ARM_ZS[0] + 25), 2), 'arm_upper', M['black'])
    put(finish(bx('lower arm', -25, 25, -850, -60, ARM_ZS[1] - 25, ARM_ZS[1] + 25), 2), 'hoop', M['black'])
    pole = bx('pole', -50, 50, POLE_Y - 50, POLE_Y + 50, -200, POLE_TOP)
    union(pole, bx('cap', -52, 52, POLE_Y - 52, POLE_Y + 52, POLE_TOP - 1, POLE_TOP + 10))
    put(finish(pole, 3), 'hoop', M['black'])
    pouch = bx('power bank pouch', -45, 45, POLE_Y + 50, POLE_Y + 105, 1000, 1260)
    put(finish(pouch, 9, 4), 'hoop', M['fabric'])
    band = bx('pouch band', -53, 53, POLE_Y - 53, POLE_Y + 108, 1150, 1185)
    cut(band, bx('band in', -50, 50, POLE_Y - 50, POLE_Y + 105.5, 1140, 1195))
    put(finish(band, 1), 'hoop', M['webbing'])

def make_net():
    """A real cord net: 12 loops around the rim tube, cords zig-zag down into 6 rows of diamonds,
    tapering to 60 % of the rim at the bottom, 2.5 mm nylon, each span sagging a little."""
    loops, rows, depth, sag = 12, 6, 420.0, 5.0
    r0 = RIM_ID/2 + RIM_TUBE/2                      # rim tube centreline
    z0 = RIM_Z - RIM_TUBE/2 - (RIM_TUBE/2 + 2.5)    # bottom of the loop around the tube
    step = 2*math.pi/loops
    def node(k, i):
        t = k/rows
        r = r0*(1 - 0.4*t**0.8); a = (i + 0.5*k)*step
        return Vector((r*math.cos(a), RIM_CY + r*math.sin(a), z0 - depth*t))
    cu = bpy.data.curves.new('net', 'CURVE'); cu.dimensions = '3D'
    cu.bevel_depth = 1.25; cu.bevel_resolution = 3; cu.use_fill_caps = True
    def span(a, b, n=6):
        sp = cu.splines.new('POLY'); sp.points.add(n)
        for j in range(n + 1):
            t = j/n; p = a.lerp(b, t); p.z -= sag*4*t*(1 - t)
            sp.points[j].co = (*p, 1)
    for k in range(rows):
        for i in range(loops):
            a = node(k, i)
            span(a, node(k + 1, i)); span(a, node(k + 1, i - 1))
    for i in range(loops):                         # the loop around the rim tube
        a = i*step; radial = Vector((math.cos(a), math.sin(a), 0))
        c = Vector((r0*math.cos(a), RIM_CY + r0*math.sin(a), RIM_Z - RIM_TUBE/2))
        sp = cu.splines.new('POLY'); n = 20; sp.points.add(n - 1); sp.use_cyclic_u = True
        for j in range(n):
            th = 2*math.pi*j/n
            p = c + radial*(RIM_TUBE/2 + 2.5)*math.cos(th) + Vector((0, 0, 1))*(RIM_TUBE/2 + 2.5)*math.sin(th)
            sp.points[j].co = (*p, 1)
    o = bpy.data.objects.new('net', cu); bpy.context.scene.collection.objects.link(o)
    return o

def make_env(M):
    """Concrete slab and lawn with real PBR textures; everything farther away is the HDRI."""
    put(uv_tiles(bx('driveway', -3200, 3200, -9000, 16000, -120, 0), 2500), 'env', M['concrete'])
    put(uv_tiles(bx('lawn', -45000, 45000, -45000, 45000, -400, -25), 2500), 'env', M['grass'])
    bpy.ops.mesh.primitive_uv_sphere_add(segments=96, ring_count=48, radius=120.5, location=(950, 3300, 120.5))
    ball = bpy.context.object; ball.name = 'basketball'; ball.rotation_euler = (0.4, 0.9, 0.3)
    put(smooth(ball), 'env', M['ball'])

# ================================================================ the kit
def make_kit(M):
    W, O = M['asa_white_X'], M['asa_orange_X']
    # ---- 01 clamp body: straddles the frame's top bar
    body = bx('01_clamp_body', -40, 40, -104, 9, BOARD_TOP, BOARD_TOP + 10)
    arc = [(PY + 62*math.cos(math.radians(a)), PZ + 62*math.sin(math.radians(a))) for a in range(160, 201, 4)]
    arc += [(PY + 36*math.cos(math.radians(a)), PZ + 36*math.sin(math.radians(a))) for a in range(200, 159, -4)]
    union(body,
          bx('front lip', -40, 40, 3, 9, BOARD_TOP - 25, BOARD_TOP + 0.5),
          bx('rear tower', -20, 20, -104, -90, BOARD_TOP - 34, BOARD_TOP + 0.5),
          bx('strap lug', -8, 8, -104, -92, BOARD_TOP - 50, BOARD_TOP - 33.5),
          bx('boss block', -20, 20, PY - 9, PY + 9, BOARD_TOP + 9.5, PZ),
          cyl('pivot boss', 18, -20, 20, 'X', (PY, PZ)),
          prism('detent arc', arc, 28, 34, 'X'))
    cut(body,
        cyl('M6 bore', 6.4, -45, 45, 'X', (PY, PZ)),
        cyl('M8 bore', 8.4, -110, -84, 'Y', (0, SCREW_Z)),
        cyl('M8 nut pocket', 2*7.6, -104.6, -97.5, 'Y', (0, SCREW_Z), n=6),
        bx('strap slot', -9, 9, -100.5, -95.5, BOARD_TOP - 46, BOARD_TOP - 38),
        *[cyl('detent', 3.2, 27, 35, 'X', (PY - DETENT_R*math.cos(math.radians(a)), PZ + DETENT_R*math.sin(math.radians(a))))
          for a in (-5, 0, 5)])
    part(body, 'mount', O, 'ON ITS SIDE - C profile flat on the bed, layers carry the clamp load', ROT_SIDE)
    # ---- 02 clamp jaw: pushed onto the frame's back by the thumbscrew
    jaw = bx('02_clamp_jaw', -35, 35, -55, -43, BOARD_TOP - 30, BOARD_TOP - 0.5)
    cut(jaw, cyl('screw seat', 8.6, -56, -52, 'Y', (0, SCREW_Z)))
    part(jaw, 'mount', M['asa_orange_Z'], 'as modelled - 70 x 12 face on the bed', Matrix.Identity(4))
    # ---- 03 receiver: dovetail socket on the M6 pivot
    rcv = xform(bx('03_receiver', -35, 35, -28, -2, -4, 14), M_CR)
    adds = []
    for s in (-1, 1):
        x0, x1 = sorted((21*s, 27*s))
        adds += [cyl('ear lobe', 18, x0, x1, 'X', (PY, PZ)), bx('ear web', x0, x1, PY - 9, PY + 9, PZ, PZ + 20)]
    adds.append(bx('detent arm', 21, 27, PY - DETENT_R - 6, PY, PZ - 6, PZ + 6))
    union(rcv, *adds)
    channel = xform(prism('dovetail', [(-29.6, 1.6), (29.6, 1.6), (20.4, 20), (-20.4, 20)], -24.4, 6, 'Y'), M_CR)
    cut(rcv, channel, cyl('M6 bore', 6.4, -30, 30, 'X', (PY, PZ)),
        cyl('plunger thread', 5.0, 19, 29, 'X', (PY - DETENT_R, PZ)))
    part(rcv, 'mount', O, 'ON ITS SIDE - ear profile flat on the bed', ROT_SIDE)
    # ---- 04 cradle (cradle frame: x along the phone, y up the plane, z toward the screen)
    cr = bx('04_cradle', -L/2, L/2, 0, H, 0, D)
    cut(cr, bx('pocket', -L/2 + WALL, L/2 - WALL, WALL, H - WALL, WALL, D + 1))
    union(cr,
          bx('end-stop lip', L/2 - 7, L/2 - 2.5, WALL, H - WALL, D - 3, D),
          bx('sun hood', -L/2, L/2, H - WALL, H, -15, 0.5),
          *[bx('handle post', min(22*s, 30*s), max(22*s, 30*s), H - 1, 106, 3.5, 13.5) for s in (-1, 1)],
          cyl('D-handle', 10, -30, 30, 'X', (106, 8.5)),
          prism('tongue', [(-29, 2), (29, 2), (23, 14), (-23, 14)], -24, 1, 'Y'))
    cut(cr, bx('lens window 1', 42, 90, 32, 81, -1, WALL + 1), bx('lens window 2', -70, -22, 5, 54, -1, WALL + 1),
        bx('cable notch R', L/2 - 5, L/2 + 1, 35, 51, 5, D + 1), bx('cable notch L', -L/2 - 1, -L/2 + 5, 35, 51, 5, D + 1))
    part(cr, 'cradle', W, 'ON ITS END - profile flat on the bed (189 tall), brim', ROT_SIDE, M_CR)
    # ---- 05 bumpers: TPU caps on the court-side corners
    for s, tag in ((1, 'R'), (-1, 'L')):
        def B(x0, x1, *rest): return bx('cap', min(s*x0, s*x1), max(s*x0, s*x1), *rest)
        b = B(L/2, L/2 + 4, 60, H + 4, -4, D)
        union(b, B(L/2, L/2 + 4, 80, H + 4, -19, -3.5), B(L/2 - 18.5, L/2 + 4, H, H + 4, -19, D),
              B(L/2 - 18.5, L/2 + 4, H - 4, H + 0.5, -19, -15))
        b.name = f'05_bumper_{tag}'
        part(b, 'cradle', M['tpu'], 'ON ITS END - TPU 95A, 3 walls, 20 % gyroid', ROT_SIDE, M_CR)
    # ---- 08 grip slider
    sl = bx('08_grip_slider', -79.5, -71.5, 10, 76, 3.2, 16.8)
    union(sl, bx('slider lip', -72, -67.5, 10, 76, 14, 16.8),
          *[cyl('spring pin', 4, -84, -79, 'X', (yy, 10)) for yy in (22, 64)])
    cut(sl, bx('slider notch', -85, -67, 35, 51, 5.5, 18))
    part(sl, 'cradle', W, 'ON ITS SIDE - lip profile flat on the bed', ROT_SIDE, M_CR)
    # ---- 06 pole hook (hook frame: socket on z=0, J in the YZ plane)
    hk = cyl('06_pole_hook', 24, 0, 30, 'Z')
    ring = cyl('seat ring', 26, -5, 5, 'X', (0, 200))
    cut(ring, cyl('seat', 14, -6, 6, 'X', (0, 200)), bx('mouth', -6, 6, -14, 14, 204, 215))
    union(hk, cyl('stem', 12, 28, 190, 'Z'), ring,
          prism('long prong', [(-13, 198), (-7, 198), (-17.9, 228), (-23.9, 228)], -5, 5, 'X'),
          prism('short prong', [(7, 198), (13, 198), (18.8, 214), (12.8, 214)], -5, 5, 'X'))
    cut(hk, cyl('pole thread', 19, -1, 26, 'Z'))
    part(hk, 'lift', M['asa_white_Z'], 'upright - socket on the bed, tree support under the seat',
         Matrix.Identity(4), M_HOOK)
    # ---- 07 cable clip (clip frame: mounting face on x=0, cable along Y)
    cc = bx('07_cable_clip', 0, 12, -10, 10, -10, 10)
    cut(cc, cyl('cable channel', 5.5, -11, 11, 'Y', (4.5, 0)), bx('snap mouth', 2.5, 6.5, -11, 11, 0, 11),
        bx('zip-tie slot', 8, 10.5, -4.5, 4.5, -11, 11))
    part(cc, 'clips', M['asa_white_X'], 'mounting face on the bed - print 4', Matrix.Rotation(-math.pi/2, 4, 'Y'),
         CLIP_AT[0])
    for i, m in enumerate(CLIP_AT[1:], 2):
        dup = bpy.data.objects.new(f'07_cable_clip #{i}', cc.data); coll('clips').objects.link(dup)
        finish(dup, 1.6); BASE[dup.name] = m

def part(o, cname, m, note, orient, base=None, bevel=1.6):
    put(finish(o, bevel), cname, m)
    BASE[o.name] = base.copy() if base is not None else Matrix.Identity(4)
    PARTS.append((o, note, orient))
    return o

ROT_SIDE = Matrix.Rotation(math.pi/2, 4, 'Y')    # X -> -Z: lay the YZ profile on the bed
M_LIFT = Matrix.Translation(U * LIFT) @ M_CR
_bar = M_LIFT @ Vector((0, 106, 8.5))
_rh = Matrix.Rotation(math.radians(20), 4, 'X')
M_HOOK = Matrix.Translation(_bar - _rh @ Vector((0, 0, 198))) @ _rh
CLIP_AT = [Matrix.Translation((25, -320, ARM_ZS[0] + 6)), Matrix.Translation((25, -650, ARM_ZS[0] + 6)),
           *[Matrix.Translation((29.5, POLE_Y + 50, z)) @ Matrix(((0, 0, 1, 0), (1, 0, 0, 0), (0, 1, 0, 0), (0, 0, 0, 1)))
             for z in (3000, 2000)]]   # pole clips: mounting face on the pole, cable vertical

def make_hardware(M):
    knob = cyl('M8 thumbscrew', 26, -130, -120, 'Y', (0, SCREW_Z))
    cut(knob, *[cyl('flute', 6, -131, -119, 'Y', (13*math.cos(a), SCREW_Z + 13*math.sin(a)), n=24)
                for a in [i*math.pi/4 for i in range(8)]])
    union(knob, cyl('shank', 8, -121, -55.5, 'Y', (0, SCREW_Z), n=32))
    put(finish(knob, 0.5), 'mount_hw', M['steel'])
    put(finish(cyl('M8 nut', 2*7.4, -103.8, -97.7, 'Y', (0, SCREW_Z), n=6), 0.4), 'mount_hw', M['zinc'])
    bolt = cyl('M6x60 bolt', 11.5, -32, -27.2, 'X', (PY, PZ), n=6)
    union(bolt, cyl('shank', 6, -27.5, 33.5, 'X', (PY, PZ), n=32))
    put(finish(bolt, 0.4), 'mount_hw', M['zinc'])
    put(finish(cyl('M6 nyloc', 11.5, 27.2, 33.2, 'X', (PY, PZ), n=6), 0.4), 'mount_hw', M['zinc'])
    plg = cyl('M6 spring plunger', 6, 17.5, 30.5, 'X', (PY - DETENT_R, PZ), n=32)
    union(plg, cyl('plunger hex', 10, 14.5, 18.0, 'X', (PY - DETENT_R, PZ), n=6))
    put(finish(plg, 0.3), 'mount_hw', M['steel'])
    put(finish(bx('EPDM pad (lip)', -35, 35, 0, 3, BOARD_TOP - 22, BOARD_TOP), 0.8), 'mount_hw', M['epdm'])
    put(finish(bx('EPDM pad (jaw)', -32, 32, -43, -40, BOARD_TOP - 27, BOARD_TOP - 3), 0.8), 'mount_hw', M['epdm'])
    for yy in (22, 64):
        s = put(helix(f'compression spring {yy}', -91.4, -79.6, yy, 10), 'cradle_hw', M['steel'])
        BASE[s.name] = M_CR.copy()
    # safety strap: through the lug, around the upper arm
    strip = bx('safety strap', -12.5, 12.5, -99, -97, ARM_ZS[0] + 27, BOARD_TOP - 41)
    loop = bx('strap loop', -27.5, 27.5, -110, -86, ARM_ZS[0] - 27.5, ARM_ZS[0] + 27.5)
    cut(loop, bx('arm', -25.2, 25.2, -111, -85, ARM_ZS[0] - 25.2, ARM_ZS[0] + 25.2))
    union(strip, loop)
    put(finish(strip, 0.6), 'strap', M['webbing'])

def make_phone(M):
    """iPhone Pro Max class, landscape, lens bump at the court-side upper corner (orientation 1)."""
    objs = [
        (rr('phone body', 162.6, 77.6, 11, 3.4, 11.15, (10, 43)), M['ti'], 0.8),
        (rr('phone back', 161.0, 76.0, 10.2, 3.1, 3.5, (10, 43)), M['backglass'], 0.3),
        (rr('phone screen', 161.2, 76.2, 10.2, 11.1, 11.45, (10, 43)), M['screen'], 0.3),
        (rr('camera bump', 44.6, 44.6, 9, 0.4, 3.2, (66.5, 56.5)), M['backglass'], 0.6),
    ]
    for (x, y) in ((55.5, 67.5), (55.5, 45.5), (77.5, 56.5)):
        objs.append((cyl('lens ring', 14.5, -0.2, 0.5, 'Z', (x, y)), M['steel'], 0.2))
        objs.append((cyl('lens', 11.0, -0.35, 0.0, 'Z', (x, y)), M['lens'], 0.0))
    objs.append((bx('USB-C plug', L/2 - 3.2, 108, 39, 47, 5.2, 9.6), M['rubber'], 1.0))
    for o, m, bev in objs:
        put(finish(o, bev) if bev else smooth(o), 'phone', m)
        BASE[o.name] = M_CR.copy()

def make_cables(M):
    s = M_CR @ Vector((108, 43, 7.4))
    top = [s, s + Vector((22, -8, -8)), Vector((138, -30, 3770)), Vector((132, -50, BOARD_TOP + 8)),
           Vector((125, -58, 3690)), Vector((112, -64, 3640))]
    put(curve('charging cable (top)', top, 2.75), 'cable_top', M['rubber'])
    run = [Vector((112, -64, 3640)), Vector((95, -72, 3610)), Vector((48, -100, ARM_ZS[0] + 18)),
           Vector((29.5, -170, ARM_ZS[0] + 6)), Vector((29.5, -500, ARM_ZS[0] + 6)), Vector((29.5, -800, ARM_ZS[0] + 6)),
           Vector((29.5, -838, ARM_ZS[0] - 25)), Vector((29.5, POLE_Y + 54.5, 3450)), Vector((29.5, POLE_Y + 54.5, 1320)),
           Vector((29.5, POLE_Y + 60, 1262))]
    put(curve('charging cable (run)', run, 2.75), 'cable_run', M['rubber'])
    g = M_CR @ Vector((92, 20, 31))
    v1 = [g, g + Vector((20, -6, -10)), Vector((132, -45, BOARD_TOP + 9)), Vector((125, -58, 3690)), Vector((112, -64, 3640))]
    put(curve('v1 cable (top)', v1, 3.2), 'v1', M['rubber'])

def make_lift_pole(M):
    for name, d, z0, z1, m in (('painter pole', 28, -1800, -32, M['pole_alu']),
                               ('pole tip', 26, -34, -1.5, M['plastic_dk']),
                               ('pole thread', 18.6, -2, 25, M['plastic_dk'])):
        o = put(finish(cyl(name, d, z0, z1, 'Z'), 0.8), 'lift', m)
        BASE[o.name] = M_HOOK.copy()

# ================================================================ v1 concept (same cradle frame)
V1 = []

def make_v1(M):
    def add(o, m, off, lab=None, bev=1.0):
        put(finish(o, bev) if bev else smooth(o), 'v1', m)
        BASE[o.name] = M_CR.copy(); V1.append((o, Vector(off), lab))
    fs = rr('V1 front shell', 150, 75, 12, 0, 22, (0, 37.5))
    cut(fs, rr('shell cavity', 145, 70, 9.5, 2.5, 23, (0, 37.5)), rr('window', 64, 34, 6, -1, 3.5, (0, 47)))
    union(fs, prism('tongue', [(-29, 2), (29, 2), (23, 14), (-23, 14)], -24, 1, 'Y'))
    add(fs, M['pc'], (0, 0, 0), 'V1', 1.8)
    add(rr('V2 glass', 70, 40, 6, 2.55, 4.4, (0, 47)), M['glass_blk'], (0, 0, -62), 'V2', 0.4)
    gk = rr('V2 gasket', 72, 42, 7, 4.4, 5.8, (0, 47)); cut(gk, rr('gasket in', 62, 32, 4, 4.3, 5.9, (0, 47)))
    add(gk, M['epdm'], (0, 0, -62), None, 0.3)
    add(bx('V3 camera board', -16, 16, 31, 63, 9.2, 10.8), M['pcb'], (0, 0, 58), 'V3', 0.3)
    add(cyl('V3 lens barrel', 16, 5.9, 9.25, 'Z', (0, 47)), M['plastic_dk'], (0, 0, 58), None, 0.3)
    add(cyl('V3 lens', 11, 5.8, 6.0, 'Z', (0, 47)), M['lens'], (0, 0, 58), None, 0)
    add(bx('V4 carrier', -36, 36, 12, 66, 13.0, 14.6), M['pcb'], (0, 0, 110), 'V4', 0.3)
    add(bx('V4 SoM', -22, 22, 22, 58, 14.6, 17.2), M['chip'], (0, 0, 110), None, 0.3)
    add(bx('V4 heat spreader', -16, 16, 28, 52, 17.2, 18.4), M['steel'], (0, 0, 110), None, 0.3)
    add(bx('V4 thermal pad', -15, 15, 29, 51, 18.4, 21.9), M['pad'], (0, 0, 110), None, 0.3)
    add(bx('V4 USB-C', 29, 36, 18, 28, 14.6, 17.8), M['steel'], (0, 0, 110), None, 0.3)
    add(bx('V4 PMIC', -33, -25, 15, 23, 14.6, 15.8), M['chip'], (0, 0, 110), None, 0.2)
    rs = rr('V5 heatsink rear shell', 150, 75, 12, 22, 40, (0, 37.5))
    union(rs, *[bx('fin', i*13 - 1.6, i*13 + 1.6, 6, 69, 39.5, 50) for i in range(-5, 6)])
    add(rs, M['anod'], (0, 0, 178), 'V5', 0.8)
    add(bx('V6 LED channel', -62, 62, 7, 21, -3.5, 0.2), M['alu_X'], (0, -30, -120), 'V6', 0.6)
    add(bx('V6 LED diffuser', -60, 60, 9, 19, -3.8, -3.4), M['led'], (0, -30, -120), None, 0)
    gl = cyl('V7 cable gland', 16, 74.5, 84, 'X', (20, 31))
    union(gl, cyl('gland nut', 20, 80, 86, 'X', (20, 31), n=6), cyl('gland cap', 14, 86, 92, 'X', (20, 31)))
    add(gl, M['plastic_dk'], (55, 0, 178), 'V7', 0.5)

# ================================================================ diagram extras (side_geometry)
def make_diagram(M):
    lens = M_CR @ LENS_LOCAL
    put(bx('ground band', -200, 200, -1600, 9200, -260, 0), 'diagram', M['d_ground'])
    put(bx('board (diagram)', 150, 160, -40, 0, BOARD_BOT, BOARD_TOP), 'diagram', M['d_shooter'])
    sh = cyl('shooter', 400, 200, 1600, 'Z', (0, RIM_CY + THREE_R))
    for z in (200, 1600):
        bpy.ops.mesh.primitive_uv_sphere_add(radius=200, location=(0, RIM_CY + THREE_R, z)); union(sh, apply_all(bpy.context.object))
    put(smooth(sh), 'diagram', M['d_shooter'])
    put(bx('FT marker', -150, 150, FT_Y - 25, FT_Y + 25, 0, 40), 'diagram', M['d_ray'])
    put(bx('3pt marker', -150, 150, RIM_CY + THREE_R - 25, RIM_CY + THREE_R + 25, 0, 40), 'diagram', M['d_ray'])
    top_d = Vector((0, math.cos(math.radians(TILT - VFOV/2)), -math.sin(math.radians(TILT - VFOV/2))))
    bot_d = Vector((0, math.cos(math.radians(TILT + VFOV/2)), -math.sin(math.radians(TILT + VFOV/2))))
    t_end = lens + top_d * 9000
    b_gnd = lens + bot_d * (lens.z / -bot_d.z)
    poly = [(lens.y, lens.z), (t_end.y, t_end.z), (t_end.y, 0), (b_gnd.y, 0)]
    put(prism('FOV wedge', poly, -1600, -1590, 'X'), 'diagram', M['d_wedge'])
    for nm, a, b in (('top ray', lens, t_end), ('bottom ray', lens, b_gnd)):
        put(curve(nm, [Vector((300, a.y, a.z)), Vector((300, b.y, b.z))], 9, 'POLY'), 'diagram', M['d_ray'])
    R = Matrix(((0, 0, 1, 0), (1, 0, 0, 0), (0, 1, 0, 0), (0, 0, 0, 1)))   # text faces +X, reads along +Y
    for body, y, z in (
            (f'lens {lens.z/1000:.2f} m\naxis {TILT:.0f} deg down', 1450, 4500),
            (f'{VFOV:.0f} deg vertical FOV\n(ultra-wide, 16:9)', 3150, 2150),
            ('rim 3.05 m', 1500, 2700),
            ('free-throw line\n4.57 m', FT_Y - 350, -640),
            ('HS 3-pt line\n6.02 m from rim', RIM_CY + THREE_R + 300, -640),
            ('shooter 1.80 m\nhead and feet in frame', RIM_CY + THREE_R + 250, 3020),
            ('pole', POLE_Y + 470, 1900)):
        t = text('dg: ' + body.split(chr(10))[0], body, 230, 'diagram', M['label'], 0)
        t.matrix_basis = Matrix.Translation((400, y, z)) @ R

# ================================================================ labels
def anchor(o):
    mw = BASE.get(o.name, Matrix.Identity(4))
    c = sum((Vector(v) for v in o.bound_box), Vector()) / 8
    return mw @ c

def callouts(cname, cam, items, size=13.0):
    """items: (object, text, offset-right mm, offset-up mm, matrix override or None)."""
    q = look_quat(*cam)
    right, up, back = q @ Vector((1, 0, 0)), q @ Vector((0, 1, 0)), q @ Vector((0, 0, 1))
    for o, body, dx, dy, mw in items:
        a = (mw @ (sum((Vector(v) for v in o.bound_box), Vector()) / 8)) if mw is not None else anchor(o)
        p = a + right*dx + up*dy + back*70     # pulled toward the camera so parts never hide it
        t = text(f'{cname}: {body}', body, size, cname, MAT['callout'], 0.4)
        t.parent = ROOT[0]
        t.rotation_mode = 'QUATERNION'; t.rotation_quaternion = q; t.location = p
        d = (a - p).normalized()
        ld = put(curve(f'{cname}: leader {body}', [p + d*size*1.05, a], size*0.032, 'POLY'), cname, MAT['callout'])
        ld.visible_shadow = False; ld.parent = ROOT[0]

def screen_pts(objs, loc, q):
    """Bounding-box corners of `objs` as (x, y) tangents in the camera at `loc` with rotation `q`."""
    right, up, fwd = q @ Vector((1, 0, 0)), q @ Vector((0, 1, 0)), q @ Vector((0, 0, -1))
    out = []
    for o in objs:
        mw = o.matrix_world
        for c in o.bound_box:
            d = mw @ Vector(c) - loc; z = d.dot(fwd)
            if z > 1e-4: out.append((d.dot(right)/z, d.dot(up)/z))
    return out

def auto_frame(objs, cam, fill=0.82, aspect=1.6):
    """Re-aim the camera (same position) on the screen bbox of `objs` and pick the focal length
    that makes it fill `fill` of the frame."""
    loc, tgt = Vector(cam[0]), Vector(cam[1]); dist = (tgt - loc).length
    for _ in range(4):
        q = look_quat(loc, tgt); pts = screen_pts(objs, loc, q)
        xs, ys = [p[0] for p in pts], [p[1] for p in pts]
        cx, cy = (min(xs) + max(xs))/2, (min(ys) + max(ys))/2
        right, up, fwd = q @ Vector((1, 0, 0)), q @ Vector((0, 1, 0)), q @ Vector((0, 0, -1))
        tgt = loc + (fwd + right*cx + up*cy).normalized()*dist
    hx, hy = (max(xs) - min(xs))/2, (max(ys) - min(ys))/2
    return (tuple(loc), tuple(tgt)), 18.0 / (max(hx, hy*aspect) / fill)

def column_callouts(cname, cam, items, size, objs):
    """Labels in two columns left and right of the parts' screen extent, spaced so they never
    overlap a part or each other, each with a leader to its part. items: (object, text, matrix)."""
    loc = Vector(cam[0]); q = look_quat(*cam)
    right, up, fwd = q @ Vector((1, 0, 0)), q @ Vector((0, 1, 0)), q @ Vector((0, 0, -1))
    pts = screen_pts(objs, loc, q); xs = [p[0] for p in pts]
    xmin, xmax = min(xs), max(xs); xmid = (xmin + xmax)/2
    rows = []
    for o, body, mw in items:
        a = (mw @ (sum((Vector(v) for v in o.bound_box), Vector()) / 8)) * 0.001
        d = a - loc; z = d.dot(fwd)
        rows.append([o, body, a, d.dot(right)/z, d.dot(up)/z, z])
    zref = sum(r[5] for r in rows) / len(rows)
    for side in (-1, 1):
        col = sorted([r for r in rows if (r[3] < xmid) == (side < 0)], key=lambda r: -r[4])
        if not col: continue
        gap = 2.1*size*0.001 / max(r[5] for r in col)
        for i in range(1, len(col)):                       # push down until they clear each other
            col[i][4] = min(col[i][4], col[i - 1][4] - gap)
        for o, body, a, x, y, z in col:
            X = (xmin - 1.3*size*0.001/z) if side < 0 else (xmax + 1.3*size*0.001/z)
            p = (loc + (fwd + right*X + up*y)*z)*1000; amm = a*1000
            t = text(f'{cname}: {body}', body, size*z/zref, cname, MAT['callout'], 0.4)   # same size on screen
            t.parent = ROOT[0]; t.rotation_mode = 'QUATERNION'; t.rotation_quaternion = q; t.location = p
            dd = (amm - p).normalized()
            ld = put(curve(f'{cname}: leader {body}', [p + dd*size*0.95, amm], size*0.032, 'POLY'), cname, MAT['callout'])
            ld.visible_shadow = False; ld.parent = ROOT[0]

# ================================================================ scene
def to_root(root):
    for c in COLLS.values():
        for o in c.objects:
            if o.parent is None and o.type != 'LIGHT' and o.type != 'CAMERA':
                BASE.setdefault(o.name, o.matrix_basis.copy())
                o.parent = root
                o.matrix_basis = BASE[o.name]

def reset():
    for c in COLLS.values():
        for o in c.objects:
            if o.name in BASE: o.matrix_basis = BASE[o.name]

def show(*names):
    for n, c in COLLS.items(): c.hide_render = n not in names

def world_hdri(strength=1.0):
    """Poly Haven HDRI as light and background, turned so its sun sits where the sun lamp is."""
    w = bpy.data.worlds.new('suburban golden hour')
    try: w.use_nodes = True
    except Exception: pass
    nt = w.node_tree; nt.nodes.clear()
    tc = nt.nodes.new('ShaderNodeTexCoord'); mp = nt.nodes.new('ShaderNodeMapping')
    mp.inputs['Rotation'].default_value = (0, 0, math.radians(HDRI_SUN_PHI - (90 + SUN_AZ)))
    env = nt.nodes.new('ShaderNodeTexEnvironment')
    env.image = bpy.data.images.load(str(HDRI), check_existing=True)
    bg = nt.nodes.new('ShaderNodeBackground'); bg.inputs['Strength'].default_value = strength
    out = nt.nodes.new('ShaderNodeOutputWorld')
    nt.links.new(tc.outputs['Generated'], mp.inputs['Vector']); nt.links.new(mp.outputs['Vector'], env.inputs['Vector'])
    nt.links.new(env.outputs['Color'], bg.inputs['Color']); nt.links.new(bg.outputs[0], out.inputs['Surface'])
    return w

def world_flat(name, rgb, strength):
    w = bpy.data.worlds.new(name)
    try: w.use_nodes = True
    except Exception: pass
    bg = w.node_tree.nodes.get('Background') or w.node_tree.nodes.new('ShaderNodeBackground')
    bg.inputs[0].default_value = (*rgb, 1); bg.inputs[1].default_value = strength
    out = next((n for n in w.node_tree.nodes if n.type == 'OUTPUT_WORLD'), None) or w.node_tree.nodes.new('ShaderNodeOutputWorld')
    w.node_tree.links.new(bg.outputs[0], out.inputs['Surface'])
    return w

def make_sweep(M):
    R, prof = 1500.0, [(-9000.0, 0.0), (0.0, 0.0)]
    prof += [(R*math.sin(math.radians(90*i/24)), R - R*math.cos(math.radians(90*i/24))) for i in range(1, 25)]
    prof.append((R, 7000.0))
    n = len(prof)
    verts = [(x, y, z) for x in (-9000.0, 9000.0) for (y, z) in prof]
    faces = [(i, i + 1, n + i + 1, n + i) for i in range(n - 1)]
    return put(smooth(mesh_obj('studio sweep', verts, faces)), 'studio', M['sweep'])

def make_lights():
    s = bpy.context.scene
    rig = bpy.data.objects.new('studio rig', None); s.collection.objects.link(rig)
    lights = []
    for name, (az, el, dist), size, power in (('key', (38, 42, 1.7), (1.2, 1.2), 48),
                                              ('fill', (-62, 14, 1.9), (1.6, 1.6), 16),
                                              ('rim', (168, 48, 1.5), (0.5, 1.3), 40)):
        ld = bpy.data.lights.new(name, 'AREA'); ld.shape = 'RECTANGLE'; ld.size, ld.size_y = size
        ld.energy = power; ld.color = (1.0, 0.98, 0.95)
        o = bpy.data.objects.new(name, ld); coll('studio_lights').objects.link(o)
        a, e = math.radians(az), math.radians(el)
        o.parent = rig; o.location = (dist*math.cos(e)*math.cos(a), dist*math.cos(e)*math.sin(a), dist*math.sin(e))
        tc = o.constraints.new('TRACK_TO'); tc.target = rig; tc.track_axis = 'TRACK_NEGATIVE_Z'; tc.up_axis = 'UP_Y'
        lights.append(o)
    sun_d = bpy.data.lights.new('golden sun', 'SUN'); sun_d.energy = 3.2; sun_d.angle = math.radians(0.6)
    sun_d.color = (1.0, 0.66, 0.38)
    sun = bpy.data.objects.new('golden sun', sun_d); coll('sun').objects.link(sun)
    az, el = math.radians(SUN_AZ), math.radians(SUN_EL)
    to_sun = Vector((-math.sin(az)*math.cos(el), math.cos(az)*math.cos(el), math.sin(el)))
    sun.rotation_euler = (-to_sun).to_track_quat('-Z', 'Y').to_euler()
    return rig

def use_cycles(s, samples):
    s.render.engine = 'CYCLES'
    try:
        prefs = bpy.context.preferences.addons['cycles'].preferences
        prefs.compute_device_type = 'METAL'; prefs.get_devices()
        gpu = False
        for d in prefs.devices:
            d.use = d.type == 'METAL'; gpu = gpu or d.use
        s.cycles.device = 'GPU' if gpu else 'CPU'
    except Exception as e:
        print('[cycles] Metal unavailable, CPU:', e); s.cycles.device = 'CPU'
    s.cycles.samples = samples; s.cycles.use_adaptive_sampling = True; s.cycles.adaptive_threshold = 0.02
    s.cycles.adaptive_min_samples = 24
    s.cycles.use_denoising = True
    try: s.cycles.denoiser = 'OPENIMAGEDENOISE'
    except TypeError: pass
    s.cycles.max_bounces = 6; s.cycles.diffuse_bounces = 3; s.cycles.glossy_bounces = 4
    s.cycles.transmission_bounces = 6; s.cycles.transparent_max_bounces = 6; s.cycles.volume_bounces = 0
    s.render.use_persistent_data = True
    s.cycles.caustics_reflective = s.cycles.caustics_refractive = False
    s.cycles.blur_glossy = 1.0; s.cycles.sample_clamp_indirect = 8.0
    s.view_settings.view_transform = 'AgX'
    for look in ('AgX - Medium High Contrast', 'AgX - Punchy', 'None'):
        try: s.view_settings.look = look; break
        except TypeError: continue
    s.view_settings.exposure = 0.0

def use_eevee(s):
    s.render.engine = 'BLENDER_EEVEE'
    try: s.eevee.taa_render_samples = 64
    except AttributeError: pass
    s.view_settings.view_transform = 'Standard'
    try: s.view_settings.look = 'None'
    except TypeError: pass
    s.view_settings.exposure = 0.0

# ================================================================ shots
def render(name, *, colls, cam, lens=50.0, fstop=None, focus=None, world=None, res=(1920, 1200),
           engine='cycles', ortho=None, studio=None, setup=None, exposure=0.0, vfit=False, frame=None, fill=0.82):
    if ONLY and name not in ONLY: return
    s = bpy.context.scene; camo = s.camera
    if CAM and ONLY and len(ONLY) == 1:
        cam = (tuple(CAM[0:3]), tuple(CAM[3:6])); lens = CAM[6]
        if len(CAM) > 7: fstop = CAM[7]; focus = None
    reset()
    if setup: setup()
    show(*colls)
    if frame and not CAM:
        bpy.context.view_layer.update()
        cam, lens = auto_frame([o for c in frame for o in COLLS[c].objects if o.type in ('MESH', 'CURVE', 'FONT')],
                               cam, fill)
        print(f'[frame] {name}: lens {lens:.1f} mm', flush=True)
    loc, tgt = Vector(cam[0]), Vector(cam[1])
    camo.location = loc; camo.rotation_mode = 'QUATERNION'; camo.rotation_quaternion = look_quat(loc, tgt)
    cd = camo.data; cd.clip_start = 0.005; cd.clip_end = 80
    if vfit: cd.sensor_fit = 'VERTICAL'; cd.sensor_height = 24.0
    else: cd.sensor_fit = 'AUTO'; cd.sensor_width = 36.0
    if ortho: cd.type = 'ORTHO'; cd.ortho_scale = ortho
    else: cd.type = 'PERSP'; cd.lens = lens
    cd.dof.use_dof = fstop is not None
    if fstop:
        cd.dof.aperture_fstop = fstop
        cd.dof.focus_distance = (Vector(focus) - loc).length if focus else (tgt - loc).length
    if studio:
        centre, floor_z = Vector(studio[0]), studio[1]
        az = math.atan2(loc.y - centre.y, loc.x - centre.x)
        back = Vector((math.cos(az), math.sin(az), 0)) * -0.65
        SWEEP.matrix_basis = Matrix.Translation(((centre.x + back.x)*1000, (centre.y + back.y)*1000, floor_z*1000)) @ \
            Matrix.Rotation(az + math.pi/2, 4, 'Z')
        RIG.location = centre; RIG.rotation_euler = (0, 0, az)
    s.world = world
    if engine == 'cycles':
        use_cycles(s, 48 if PREVIEW else 200)
    else:
        use_eevee(s)
    s.view_settings.exposure = exposure
    vs = s.view_settings
    if hasattr(vs, 'use_white_balance'):
        vs.use_white_balance = engine == 'cycles' and world is not None and world.name.startswith('suburban')
        vs.white_balance_temperature = WB_K; vs.white_balance_tint = 0.0
    k = 0.5 if PREVIEW else 1.0
    s.render.resolution_x, s.render.resolution_y = int(res[0]*k), int(res[1]*k)
    s.render.resolution_percentage = 100
    s.render.filepath = str(IMAGES / f'{name}.png')
    t0 = time.time()
    bpy.ops.render.render(write_still=True)
    print(f'[shot] {name} -> {s.render.filepath}  ({time.time() - t0:.0f} s)', flush=True)

def explode_kit():
    off = {'02_clamp_jaw': (0, -70, -55), 'EPDM pad (jaw)': (0, -55, -55), 'M8 thumbscrew': (0, -150, -55),
           'M8 nut': (0, -125, -55), 'EPDM pad (lip)': (0, 45, -45), 'M6x60 bolt': (-95, 0, 0), 'M6 nyloc': (75, 0, 0),
           '03_receiver': (0, 0, 55), 'M6 spring plunger': (70, 0, 55)}
    cr = U*95 + Vector((0, 0, 40))
    for o in list(COLLS['mount'].objects) + list(COLLS['mount_hw'].objects):
        if o.name in off: o.matrix_basis = Matrix.Translation(off[o.name]) @ BASE[o.name]
    for o in list(COLLS['cradle'].objects) + list(COLLS['cradle_hw'].objects):
        extra = {'05_bumper_R': Vector((60, 0, 0)) + U*25, '05_bumper_L': Vector((-60, 0, 0)) + U*25,
                 '08_grip_slider': Vector((-70, 0, 0)) + N*45}.get(o.name, Vector())
        if o.name.startswith('compression spring'): extra = Vector((-55, 0, 0)) + N*45
        o.matrix_basis = Matrix.Translation(cr + extra) @ BASE[o.name]
    for o in COLLS['phone'].objects:
        o.matrix_basis = Matrix.Translation(cr + N*95 + U*15) @ BASE[o.name]

def v1_display(o, off):
    R = Matrix(((0, 0, 1, 0), (1, 0, 0, 0), (0, 1, 0, 0), (0, 0, 0, 1)))   # x->Y, y->Z, z->X (rear to the right)
    return Matrix.Translation((V1X_AT.x, V1X_AT.y, V1X_AT.z)) @ R @ Matrix.Translation(off)

def explode_v1():
    for o, off, _ in V1:
        o.matrix_basis = v1_display(o, off)

def lift():
    for c in ('cradle', 'cradle_hw', 'phone'):
        for o in COLLS[c].objects: o.matrix_basis = Matrix.Translation(U * LIFT) @ BASE[o.name]

LINEUP_AT = Vector((20000.0, 0.0, 0.0))
V1X_AT = Vector((-20000.0, 0.0, 260.0))

def make_lineup(M):
    """Linked copies of every printed part in its print orientation, on a 3 x 3 grid on the studio
    floor. Tall parts stand in the back row so nothing hides anything."""
    grid = [['04_cradle', '06_pole_hook', '01_clamp_body'],
            ['03_receiver', '02_clamp_jaw', '08_grip_slider'],
            ['05_bumper_R', '05_bumper_L', '07_cable_clip']]
    CW, CD = 265.0, 285.0
    byname = {o.name: (o, R) for o, _, R in PARTS}
    for r, row in enumerate(grid):
        for c, name in enumerate(row):
            o, R = byname[name]
            if name == '06_pole_hook': R = Matrix.Rotation(math.pi/2, 4, 'Z') @ R
            cx, cy = (c - 1)*CW, (1 - r)*CD
            n = 4 if name.startswith('07') else 1
            vs = [R @ v.co for v in o.data.vertices]
            mn = Vector([min(v[i] for v in vs) for i in range(3)]); mx = Vector([max(v[i] for v in vs) for i in range(3)])
            w = mx.x - mn.x; gap = 14.0; total = n*w + (n - 1)*gap
            for k in range(n):
                x = cx - total/2 + k*(w + gap) - mn.x
                pos = Vector((x, cy - (mn.y + mx.y)/2, -mn.z))
                dup = bpy.data.objects.new(f'lineup {name} {k}', o.data); coll('lineup').objects.link(dup)
                finish(dup, 1.6)
                BASE[dup.name] = Matrix.Translation(LINEUP_AT + pos) @ R
            no, nm = name.split('_', 1)
            ly = cy - (mx.y - mn.y)/2 - 34
            t = text(f'lineup no {name}', no, 34, 'lineup_labels', M['label'], 0.4)
            t.location = LINEUP_AT + Vector((cx, ly, 0.4))
            t = text(f'lineup name {name}', nm.replace('_', ' ') + (' x4' if no == '07' else ''), 26,
                     'lineup_labels', M['label'], 0.3)
            t.location = LINEUP_AT + Vector((cx, ly - 40, 0.3))

def main():
    s = bpy.context.scene
    for o in list(s.objects): bpy.data.objects.remove(o, do_unlink=True)
    s.unit_settings.system = 'METRIC'; s.unit_settings.length_unit = 'MILLIMETERS'
    M = make_materials()
    make_hoop(M); make_kit(M); make_hardware(M); make_phone(M); make_cables(M); make_lift_pole(M)
    make_v1(M)
    global SWEEP, RIG
    SWEEP = make_sweep(M)
    make_env(M); make_diagram(M); make_lineup(M)
    if not RENDERS_ONLY:
        ok = export_all()
        if not ok: raise SystemExit('export gate failed - not every part is one watertight solid')
    if STL_ONLY: print('[done] STLs only'); return
    root = bpy.data.objects.new('ROOT (mm -> m)', None); s.collection.objects.link(root); root.scale = (0.001,)*3
    ROOT[0] = root
    # exploded-view accessories: a hook and a clip beside the kit
    hook = next(o for o, *_ in PARTS if o.name == '06_pole_hook')
    clip = next(o for o, *_ in PARTS if o.name == '07_cable_clip')
    for src, mw in ((hook, Matrix.Translation((-40, 285, BOARD_TOP - 115)) @ Matrix.Rotation(math.radians(-90), 4, 'Z')),
                    (clip, Matrix.Translation((20, 170, BOARD_TOP - 60)))):
        d = bpy.data.objects.new(f'xonly {src.name}', src.data); coll('xonly').objects.link(d); finish(d, 0.8)
        BASE[d.name] = mw
    to_root(root)
    bpy.context.view_layer.update()
    RIG = make_lights()
    camd = bpy.data.cameras.new('cam'); camo = bpy.data.objects.new('cam', camd)
    s.collection.objects.link(camo); s.camera = camo
    sky, studio_w, white = world_hdri(), world_flat('studio', (0.5, 0.5, 0.52), 0.12), world_flat('diagram', (1, 1, 1), 1.0)

    mount = ('board', 'arm_upper', 'mount', 'mount_hw')
    hoop_all = ('env', 'hoop', 'sun', 'strap', 'clips') + mount
    cradle = ('cradle', 'cradle_hw', 'phone')
    kit_c = Vector((0.0, 0.02, 3.80))

    # --- photo shots in the driveway
    cam = ((1.35, 2.75, 2.45), (0.02, 0.12, 3.42))
    render('hero', colls=hoop_all + cradle + ('cable_top', 'cable_run'), cam=cam, lens=65, fstop=3.5,
           focus=(0.0, 0.0, 3.83), world=sky)
    cam = ((1.10, 0.80, 3.78), (0.0, 0.03, 3.86))
    render('pole_lift', colls=hoop_all + cradle + ('lift',), cam=cam, lens=70, fstop=4.0,
           focus=tuple((M_LIFT @ Vector((0, 43, 8))) * 0.001), world=sky, setup=lift)
    cam = ((0.86, 1.06, 3.70), (0.0, -0.02, 3.83))
    render('v1_concept', colls=hoop_all + ('v1', 'cable_run'), cam=cam, lens=70, fstop=4.0,
           focus=tuple((M_CR @ Vector((0, 37, 20))) * 0.001), world=sky)
    lens = (M_CR @ LENS_LOCAL) * 0.001
    render_lens_view(lens, sky, hoop_all + cradle + ('cable_top', 'cable_run'))

    # --- studio shots
    floor_hi = 3.40
    q = ((1.06, 0.50, 4.10), (0.0, 0.10, 3.88))
    if not ONLY or 'exploded' in ONLY: callouts_kit(q)
    render('exploded', colls=X_COLLS + ('x_labels', 'studio', 'studio_lights'),
           cam=q, lens=46, fstop=8.0, world=studio_w, studio=((0.0, 0.05, 3.80), floor_hi), setup=explode_kit,
           frame=X_COLLS + ('x_labels',), fill=0.86)
    cam = ((0.58, -0.58, 4.16), (0.0, 0.0, 3.80))
    render('closeup', colls=mount + cradle + ('cable_top', 'strap', 'studio', 'studio_lights'), cam=cam, lens=75,
           fstop=5.6, world=studio_w, studio=((0.0, -0.02, 3.78), 2.82))
    c = LINEUP_AT * 0.001
    cam = ((c.x + 0.0, c.y - 1.25, c.z + 1.45), (c.x, c.y - 0.04, c.z + 0.03))
    render('lineup', colls=('lineup', 'lineup_labels', 'studio', 'studio_lights'), cam=cam, lens=52, fstop=8.0,
           world=studio_w, studio=((c.x, c.y, 0.0), 0.0), frame=('lineup', 'lineup_labels'), fill=0.88)
    v = V1X_AT * 0.001
    q = ((v.x + 0.44, v.y - 0.66, v.z + 0.25), (v.x + 0.06, v.y, v.z))
    if not ONLY or 'v1_exploded' in ONLY: callouts_v1(q)
    render('v1_exploded', colls=('v1', 'v1x_labels', 'studio', 'studio_lights'), cam=q, lens=55, fstop=8.0,
           world=studio_w, studio=((v.x, v.y, v.z), 0.0), setup=explode_v1, frame=('v1', 'v1x_labels'), fill=0.86)

    # --- the technical diagram
    render('side_geometry', colls=('board', 'hoop', 'arm_upper', 'mount', 'mount_hw', 'strap', 'clips',
                                   'cable_top', 'cable_run', 'diagram') + cradle,
           cam=((20.0, 3.20, 1.95), (0.0, 3.20, 1.95)), engine='eevee', ortho=10.2, world=white)
    contact_sheet()
    print('[done] all shots rendered')

X_COLLS = ('mount', 'mount_hw', 'cradle', 'cradle_hw', 'phone', 'xonly')

def callouts_kit(cam):
    explode_kit(); bpy.context.view_layer.update()
    get = lambda n: bpy.data.objects[n]
    mw = lambda n: get(n).matrix_basis.copy()
    objs = [o for c in X_COLLS for o in COLLS[c].objects if o.type in ('MESH', 'CURVE')]
    column_callouts('x_labels', cam, [
        (get('01_clamp_body'), '01', mw('01_clamp_body')), (get('02_clamp_jaw'), '02', mw('02_clamp_jaw')),
        (get('03_receiver'), '03', mw('03_receiver')), (get('04_cradle'), '04', mw('04_cradle')),
        (get('05_bumper_R'), '05', mw('05_bumper_R')), (get('xonly 06_pole_hook'), '06', BASE['xonly 06_pole_hook']),
        (get('xonly 07_cable_clip'), '07', BASE['xonly 07_cable_clip']),
        (get('08_grip_slider'), '08', mw('08_grip_slider'))], 34.0, objs)
    reset()

def callouts_v1(cam):
    explode_v1(); bpy.context.view_layer.update()
    items = []
    offs = {'V1': (0, 70), 'V2': (-10, 62), 'V3': (0, 60), 'V4': (0, 62), 'V5': (0, 75), 'V6': (-10, -55), 'V7': (25, 50)}
    for o, off, lab in V1:
        if lab: items.append((o, lab, *offs[lab], o.matrix_basis.copy()))
    callouts('v1x_labels', cam, items, 24.0)
    reset()

def render_lens_view(lens_m, world, colls):
    s = bpy.context.scene
    if ONLY and '_lens_view' not in ONLY: return
    d = -N
    tgt = lens_m + Vector((0, d.y, d.z))
    lens_mm = 12.0 / math.tan(math.radians(VFOV / 2))
    render('_lens_view', colls=colls, cam=(tuple(lens_m), tuple(tgt)), lens=lens_mm, world=world, res=(1920, 1080),
           vfit=True)

# ================================================================ STL export
def _tris(obj, mx):
    me = obj.data.copy(); bm = bmesh.new(); bm.from_mesh(me)
    bmesh.ops.triangulate(bm, faces=bm.faces[:]); bm.transform(mx)
    lo = Vector([min(v.co[i] for v in bm.verts) for i in range(3)])
    hi = Vector([max(v.co[i] for v in bm.verts) for i in range(3)])
    bm.transform(Matrix.Translation((-(lo.x + hi.x)/2, -(lo.y + hi.y)/2, -lo.z)))
    out = [tuple(tuple(v.co) for v in f.verts) for f in bm.faces]
    comps, seen = 0, set()
    for v in bm.verts:
        if v in seen: continue
        comps += 1; stack = [v]
        while stack:
            x = stack.pop()
            if x in seen: continue
            seen.add(x); stack.extend(e.other_vert(x) for e in x.link_edges)
    bad = sum(1 for e in bm.edges if not e.is_manifold)
    vol = bm.calc_volume(signed=True); ext = hi - lo
    bm.free(); bpy.data.meshes.remove(me)
    return out, comps, bad, vol, ext

def export_all():
    EXPORT.mkdir(parents=True, exist_ok=True)
    rows, ok = [], True
    for o, note, mx in PARTS:
        tris, comps, bad, vol, ext = _tris(o, mx)
        good = comps == 1 and bad == 0 and vol > 0
        ok = ok and good
        if not good:
            print(f'  REFUSED {o.name}: components={comps} non-manifold={bad} vol={vol:.0f}'); continue
        with (EXPORT / f'{o.name}.stl').open('wb') as f:
            f.write(b'HooperGPT Driveway v0'.ljust(80, b' ')); f.write(struct.pack('<I', len(tris)))
            for t in tris:
                ux, uy, uz = (t[1][i] - t[0][i] for i in range(3)); vx, vy, vz = (t[2][i] - t[0][i] for i in range(3))
                n = (uy*vz - uz*vy, uz*vx - ux*vz, ux*vy - uy*vx); L_ = math.sqrt(sum(c*c for c in n)) or 1.0
                f.write(struct.pack('<3f', *(c/L_ for c in n)))
                for vtx in t: f.write(struct.pack('<3f', *vtx))
                f.write(struct.pack('<H', 0))
        rows.append((o.name, len(tris), vol/1000, ext, note))
    print(f'\n{"part":24s} {"tris":>6s} {"cm3":>6s}  bed footprint (mm)          orientation')
    for n, t, v, e, note in rows:
        print(f'  {n:22s} {t:6d} {v:6.1f}  {e.x:6.1f} x {e.y:6.1f} x {e.z:6.1f}   {note}')
    print(f'\n{len(rows)}/{len(PARTS)} parts exported to {EXPORT}')
    return ok

def contact_sheet():
    if ONLY: return
    py = REPO / 'ml' / '.venv' / 'bin' / 'python'
    if py.exists():
        subprocess.run([str(py), str(OUT / 'contact_sheet.py')], check=False)
    else:
        print('[contact sheet] skipped: no ml/.venv python with PIL; run contact_sheet.py yourself')

SWEEP = RIG = None
WB_K = 7800.0       # camera white balance for the HDRI shots: neutral concrete, warm sun
ROOT = [None]
if __name__ == '__main__':
    main()
