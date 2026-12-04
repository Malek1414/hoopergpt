"""Hoopr hero scene: a hardwood half court that is the only light source,
huge HOOPR letters standing in the dark behind it.

Build the scene and save hoopr_court.blend:
  Blender -b -P build.py
Optional args after `--`:
  --samples N      Cycles max samples (default 64)
  --still F OUT    also render frame F to OUT (png)
  --pct P          resolution percentage for the still (default 100)
"""
import bpy, bmesh, math, os, sys
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
ASSETS = os.path.join(HERE, "assets")
TEX = "laminate_floor_02"
FPS, FRAMES = 24, 144   # 6 s: an 8 s CPU render would blow the time budget

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
def arg(name, n=1, default=None):
    if name in argv:
        i = argv.index(name)
        return argv[i + 1] if n == 1 else argv[i + 1:i + 1 + n]
    return default
SAMPLES = int(arg("--samples", default=64))
STILL = arg("--still", 2)
PCT = int(arg("--pct", default=100))

# ---------------------------------------------------------------- reset
scene = bpy.context.scene
for ob in list(bpy.data.objects):
    bpy.data.objects.remove(ob, do_unlink=True)
for coll in (bpy.data.meshes, bpy.data.materials, bpy.data.cameras, bpy.data.lights, bpy.data.curves):
    for d in list(coll):
        coll.remove(d)
scene.name = "Hoopr"

# ---------------------------------------------------------------- render setup
scene.render.engine = "CYCLES"
prefs = bpy.context.preferences.addons["cycles"].preferences
prefs.compute_device_type = "METAL"
prefs.kernel_optimization_level = "OFF"
prefs.get_devices()
for d in prefs.devices:
    d.use = d.type == "METAL"
cy = scene.cycles
cy.device = "CPU"  # Metal hangs in kernel compile on this M2 (Blender 5.2.2); CPU is reliable
cy.samples = SAMPLES
cy.use_adaptive_sampling = True
cy.adaptive_threshold = 0.05
cy.use_denoising = True
cy.denoiser = "OPENIMAGEDENOISE"
try:
    cy.denoising_use_gpu = True
except Exception:
    pass
cy.denoising_input_passes = "RGB_ALBEDO_NORMAL"
cy.denoising_prefilter = "ACCURATE"
cy.use_light_tree = True
cy.max_bounces = 6
cy.diffuse_bounces = 2
cy.glossy_bounces = 2
cy.transmission_bounces = 4
cy.transparent_max_bounces = 8
cy.caustics_reflective = False
cy.caustics_refractive = False
cy.sample_clamp_indirect = 6.0
cy.blur_glossy = 1.0
scene.render.use_persistent_data = True
scene.render.resolution_x, scene.render.resolution_y = 1600, 900  # upscaled to 1080p in ffmpeg
scene.render.resolution_percentage = 100
scene.render.fps = FPS
scene.frame_start, scene.frame_end = 1, FRAMES
scene.render.film_transparent = False
scene.render.image_settings.file_format = "PNG"
scene.render.image_settings.color_depth = "8"

vs = scene.view_settings
vs.view_transform = "AgX"
for look in ("AgX - Punchy", "Punchy"):
    try:
        vs.look = look
        break
    except Exception:
        continue
vs.exposure = 0.0

world = bpy.data.worlds.new("Black")
world.use_nodes = True
bg = world.node_tree.nodes.get("Background")
bg.inputs["Color"].default_value = (0, 0, 0, 1)
bg.inputs["Strength"].default_value = 0.0
scene.world = world

# ---------------------------------------------------------------- helpers
def link(nt, a, b):
    nt.links.new(a, b)

def new_mat(name):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    return m, nt, out

def obj_from_bmesh(name, bm):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    scene.collection.objects.link(ob)
    return ob

def keyval(socket, frame, value, interp="BEZIER"):
    socket.default_value = value
    socket.keyframe_insert("default_value", frame=frame)

# ignition: one driver value shared by every glowing material
IGN_START, IGN_END = 3, 54         # frames: lines ignite centre -> outward
IGN_RADIUS = 30.0                  # metres covered by the ignition front

# ---------------------------------------------------------------- court lines geometry
LW = 0.05          # line width (m)
HALF_W = 7.5       # court half width
BASE_Y = 14.0      # baseline (far end, hoop side). midcourt line at y = 0
BASKET = Vector((0.0, BASE_Y - 1.575))

def arc(c, r, a0, a1, n=96):
    return [Vector((c.x + r * math.cos(a0 + (a1 - a0) * i / n),
                    c.y + r * math.sin(a0 + (a1 - a0) * i / n))) for i in range(n + 1)]

polylines = []  # (points, closed)
polylines.append(([Vector((-HALF_W, -9.0)), Vector((-HALF_W, BASE_Y)),
                   Vector((HALF_W, BASE_Y)), Vector((HALF_W, -9.0))], False))
polylines.append(([Vector((-HALF_W, 0)), Vector((HALF_W, 0))], False))
polylines.append((arc(Vector((0, 0)), 1.8, 0, 2 * math.pi, 160)[:-1], True))
# three point line
yj = BASKET.y - math.sqrt(6.75 ** 2 - 6.6 ** 2)
a_j = math.atan2(yj - BASKET.y, 6.6)
three = [Vector((-6.6, BASE_Y)), Vector((-6.6, yj))]
three += arc(BASKET, 6.75, math.pi - a_j, 2 * math.pi + a_j, 200)[1:-1]
three += [Vector((6.6, yj)), Vector((6.6, BASE_Y))]
polylines.append((three, False))
# key (restricted area)
FT_Y = BASE_Y - 5.8
polylines.append(([Vector((-2.45, BASE_Y)), Vector((-2.45, FT_Y)),
                   Vector((2.45, FT_Y)), Vector((2.45, BASE_Y))], False))
# free throw circle: solid half toward midcourt, dashed half inside the key
polylines.append((arc(Vector((0, FT_Y)), 1.8, math.pi, 2 * math.pi, 80), False))
ndash = 8
for i in range(ndash):
    a0 = math.pi * (i + 0.25) / ndash
    a1 = math.pi * (i + 0.75) / ndash
    polylines.append((arc(Vector((0, FT_Y)), 1.8, a0, a1, 8), False))
# no-charge semicircle
nc = [Vector((-1.25, BASKET.y + 0.375))] + arc(BASKET, 1.25, math.pi, 2 * math.pi, 60) + [Vector((1.25, BASKET.y + 0.375))]
polylines.append((nc, False))
# lane hash marks
for d in (1.75, 2.60, 3.45, 4.30):
    y = BASE_Y - d
    for s in (-1, 1):
        polylines.append(([Vector((s * 2.45, y)), Vector((s * 2.6, y))], False))

def strip_mesh(polys, width, z):
    bm = bmesh.new()
    h = width / 2
    for pts, closed in polys:
        n = len(pts)
        left, right = [], []
        for i, p in enumerate(pts):
            if closed:
                a, b = pts[i - 1], pts[(i + 1) % n]
            else:
                a, b = pts[max(i - 1, 0)], pts[min(i + 1, n - 1)]
            t = (b - a).normalized()
            nrm = Vector((-t.y, t.x))
            # miter for corners (cap at 2x)
            if 0 < i < n - 1 or closed:
                t1 = (p - a).normalized() if (p - a).length > 1e-6 else t
                t2 = (b - p).normalized() if (b - p).length > 1e-6 else t
                n1 = Vector((-t1.y, t1.x)); n2 = Vector((-t2.y, t2.x))
                m = (n1 + n2)
                if m.length > 1e-6:
                    m.normalize()
                    k = 1.0 / max(m.dot(n1), 0.5)
                    nrm = m * k
            # extend open-ended segments by half width so corners close
            ext = Vector((0, 0))
            if not closed and i == 0:
                ext = -t * h
            if not closed and i == n - 1:
                ext = t * h
            left.append(bm.verts.new((p.x + nrm.x * h + ext.x, p.y + nrm.y * h + ext.y, z)))
            right.append(bm.verts.new((p.x - nrm.x * h + ext.x, p.y - nrm.y * h + ext.y, z)))
        rng = range(n) if closed else range(n - 1)
        for i in rng:
            j = (i + 1) % n
            bm.faces.new((right[i], right[j], left[j], left[i]))
    return bm

lines = obj_from_bmesh("CourtLines", strip_mesh(polylines, LW, 0.0012))

# ---------------------------------------------------------------- floor
bm = bmesh.new()
bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=1.0)
floor = obj_from_bmesh("Floor", bm)
floor.scale = (30, 34, 1)
floor.location = (0, 6, 0)

def img(name, colorspace):
    p = os.path.join(ASSETS, f"{TEX}_{name}_2k.jpg")
    im = bpy.data.images.load(p, check_existing=True)
    im.colorspace_settings.name = colorspace
    return im

# ignition value node helper: returns mask socket (0..1) and front socket
def ignition_nodes(nt, x=-1600, y=600, origin=(0.0, 0.0, 0.0), soft=2.5, front_w=0.9):
    geo = nt.nodes.new("ShaderNodeNewGeometry"); geo.location = (x, y)
    flat = nt.nodes.new("ShaderNodeVectorMath"); flat.operation = "MULTIPLY"; flat.location = (x + 200, y)
    flat.inputs[1].default_value = (1, 1, 0)
    link(nt, geo.outputs["Position"], flat.inputs[0])
    dist = nt.nodes.new("ShaderNodeVectorMath"); dist.operation = "DISTANCE"; dist.location = (x + 400, y)
    dist.inputs[1].default_value = origin
    link(nt, flat.outputs[0], dist.inputs[0])
    R = nt.nodes.new("ShaderNodeValue"); R.name = R.label = "IgniteRadius"; R.location = (x + 400, y - 200)
    # mask = smoothstep over [R, R - soft]
    mr = nt.nodes.new("ShaderNodeMapRange"); mr.location = (x + 650, y)
    mr.interpolation_type = "SMOOTHSTEP"
    link(nt, dist.outputs["Value"], mr.inputs["Value"])
    sub = nt.nodes.new("ShaderNodeMath"); sub.operation = "SUBTRACT"; sub.location = (x + 650, y - 250)
    link(nt, R.outputs[0], sub.inputs[0]); sub.inputs[1].default_value = soft
    link(nt, R.outputs[0], mr.inputs["From Min"])
    link(nt, sub.outputs[0], mr.inputs["From Max"])
    mr.inputs["To Min"].default_value = 0.0
    mr.inputs["To Max"].default_value = 1.0
    # front = gaussian bump at d = R - soft/2
    d2 = nt.nodes.new("ShaderNodeMath"); d2.operation = "SUBTRACT"; d2.location = (x + 650, y - 450)
    link(nt, dist.outputs["Value"], d2.inputs[0]); link(nt, R.outputs[0], d2.inputs[1])
    dv = nt.nodes.new("ShaderNodeMath"); dv.operation = "DIVIDE"; dv.location = (x + 850, y - 450)
    link(nt, d2.outputs[0], dv.inputs[0]); dv.inputs[1].default_value = front_w
    sq = nt.nodes.new("ShaderNodeMath"); sq.operation = "MULTIPLY"; sq.location = (x + 1050, y - 450)
    link(nt, dv.outputs[0], sq.inputs[0]); link(nt, dv.outputs[0], sq.inputs[1])
    ng = nt.nodes.new("ShaderNodeMath"); ng.operation = "MULTIPLY"; ng.location = (x + 1250, y - 450)
    link(nt, sq.outputs[0], ng.inputs[0]); ng.inputs[1].default_value = -1.0
    ex = nt.nodes.new("ShaderNodeMath"); ex.operation = "EXPONENT"; ex.location = (x + 1450, y - 450)
    link(nt, ng.outputs[0], ex.inputs[0])
    # keyframes on the radius
    R.outputs[0].default_value = -3.0
    R.outputs[0].keyframe_insert("default_value", frame=IGN_START)
    R.outputs[0].default_value = IGN_RADIUS
    R.outputs[0].keyframe_insert("default_value", frame=IGN_END)
    return mr.outputs["Result"], ex.outputs[0], dist.outputs["Value"]

# floor material
fm, nt, out = new_mat("HardwoodLacquer")
tc = nt.nodes.new("ShaderNodeTexCoord"); tc.location = (-2200, 0)
mp = nt.nodes.new("ShaderNodeMapping"); mp.location = (-2000, 0)
mp.inputs["Scale"].default_value = (1 / 1.7, 1 / 1.7, 1)
mp.inputs["Rotation"].default_value = (0, 0, math.radians(90))
link(nt, tc.outputs["Object"], mp.inputs["Vector"])
# object coords of the scaled plane are in local units; compensate with world-ish coords
# (use Generated->no; Object coords include scale, so scale mapping by object scale)
mp.inputs["Scale"].default_value = (30 / 1.7, 34 / 1.7, 1)
dif = nt.nodes.new("ShaderNodeTexImage"); dif.image = img("diff", "sRGB"); dif.location = (-1700, 300)
rgh = nt.nodes.new("ShaderNodeTexImage"); rgh.image = img("rough", "Non-Color"); rgh.location = (-1700, 0)
nor = nt.nodes.new("ShaderNodeTexImage"); nor.image = img("nor_gl", "Non-Color"); nor.location = (-1700, -300)
for t in (dif, rgh, nor):
    link(nt, mp.outputs["Vector"], t.inputs["Vector"])
    t.interpolation = "Cubic"
# large scale tone variation to kill tiling
noise = nt.nodes.new("ShaderNodeTexNoise"); noise.location = (-1700, 650)
noise.inputs["Scale"].default_value = 0.35
noise.inputs["Detail"].default_value = 3
link(nt, tc.outputs["Object"], noise.inputs["Vector"])
nvar = nt.nodes.new("ShaderNodeMapRange"); nvar.location = (-1450, 650)
nvar.inputs["To Min"].default_value = 0.78; nvar.inputs["To Max"].default_value = 1.12
link(nt, noise.outputs["Fac"], nvar.inputs["Value"])
tint = nt.nodes.new("ShaderNodeMix"); tint.data_type = "RGBA"; tint.blend_type = "MULTIPLY"; tint.location = (-1250, 400)
tint.inputs["Factor"].default_value = 1.0
link(nt, dif.outputs["Color"], tint.inputs["A"])
link(nt, nvar.outputs["Result"], tint.inputs["B"])
# warm maple grade
hsv = nt.nodes.new("ShaderNodeHueSaturation"); hsv.location = (-1050, 400)
hsv.inputs["Hue"].default_value = 0.50
hsv.inputs["Saturation"].default_value = 1.3
hsv.inputs["Value"].default_value = 1.0
link(nt, tint.outputs["Result"], hsv.inputs["Color"])
# painted key: darker stain inside the restricted area (world xy in object space)
sep = nt.nodes.new("ShaderNodeSeparateXYZ"); sep.location = (-1700, 1000)
geo = nt.nodes.new("ShaderNodeNewGeometry"); geo.location = (-1900, 1000)
link(nt, geo.outputs["Position"], sep.inputs[0])
def cmp(val_socket, op, thr, loc):
    n = nt.nodes.new("ShaderNodeMath"); n.operation = op; n.location = loc
    link(nt, val_socket, n.inputs[0]); n.inputs[1].default_value = thr
    return n.outputs[0]
absx = nt.nodes.new("ShaderNodeMath"); absx.operation = "ABSOLUTE"; absx.location = (-1500, 1100)
link(nt, sep.outputs["X"], absx.inputs[0])
k1 = cmp(absx.outputs[0], "LESS_THAN", 2.45, (-1300, 1150))
k2 = cmp(sep.outputs["Y"], "GREATER_THAN", FT_Y, (-1300, 1000))
k3 = cmp(sep.outputs["Y"], "LESS_THAN", BASE_Y, (-1300, 850))
m12 = nt.nodes.new("ShaderNodeMath"); m12.operation = "MULTIPLY"; m12.location = (-1100, 1100)
link(nt, k1, m12.inputs[0]); link(nt, k2, m12.inputs[1])
keym = nt.nodes.new("ShaderNodeMath"); keym.operation = "MULTIPLY"; keym.location = (-950, 1050)
link(nt, m12.outputs[0], keym.inputs[0]); link(nt, k3, keym.inputs[1])
paint = nt.nodes.new("ShaderNodeMix"); paint.data_type = "RGBA"; paint.blend_type = "MULTIPLY"; paint.location = (-800, 500)
link(nt, keym.outputs[0], paint.inputs["Factor"])
link(nt, hsv.outputs["Color"], paint.inputs["A"])
paint.inputs["B"].default_value = (0.32, 0.12, 0.10, 1)   # deep oxblood stain in the key
bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled"); bsdf.location = (-300, 300)
link(nt, paint.outputs["Result"], bsdf.inputs["Base Color"])
rr = nt.nodes.new("ShaderNodeMapRange"); rr.location = (-1300, 0)
rr.inputs["To Min"].default_value = 0.18; rr.inputs["To Max"].default_value = 0.42
link(nt, rgh.outputs["Color"], rr.inputs["Value"])
link(nt, rr.outputs["Result"], bsdf.inputs["Roughness"])
nm = nt.nodes.new("ShaderNodeNormalMap"); nm.location = (-1300, -300)
nm.inputs["Strength"].default_value = 0.6
link(nt, nor.outputs["Color"], nm.inputs["Color"])
link(nt, nm.outputs["Normal"], bsdf.inputs["Normal"])
bsdf.inputs["Coat Weight"].default_value = 1.0
bsdf.inputs["Coat Roughness"].default_value = 0.045
bsdf.inputs["Coat IOR"].default_value = 1.52
bsdf.inputs["Specular IOR Level"].default_value = 0.5
# the floor glows from within: warm emission, radial falloff from the court heart
mask, front, dist = ignition_nodes(nt, -2200, -800, origin=(0, 0, 0), soft=4.0, front_w=1.4)
geo2 = nt.nodes.new("ShaderNodeNewGeometry"); geo2.location = (-1400, -1300)
fl = nt.nodes.new("ShaderNodeVectorMath"); fl.operation = "DISTANCE"; fl.location = (-1200, -1300)
link(nt, geo2.outputs["Position"], fl.inputs[0]); fl.inputs[1].default_value = (0, 7.5, 0)
fall = nt.nodes.new("ShaderNodeMapRange"); fall.location = (-1000, -1300)
fall.interpolation_type = "SMOOTHSTEP"
fall.inputs["From Min"].default_value = 3.0; fall.inputs["From Max"].default_value = 16.0
fall.inputs["To Min"].default_value = 1.0; fall.inputs["To Max"].default_value = 0.0
link(nt, fl.outputs["Value"], fall.inputs["Value"])
gm = nt.nodes.new("ShaderNodeMath"); gm.operation = "MULTIPLY"; gm.location = (-800, -1100)
link(nt, mask, gm.inputs[0]); link(nt, fall.outputs["Result"], gm.inputs[1])
gs = nt.nodes.new("ShaderNodeMath"); gs.operation = "MULTIPLY"; gs.location = (-600, -1100)
gs.name = gs.label = "FloorGlow"
link(nt, gm.outputs[0], gs.inputs[0]); gs.inputs[1].default_value = 0.06
link(nt, paint.outputs["Result"], bsdf.inputs["Emission Color"])
link(nt, gs.outputs[0], bsdf.inputs["Emission Strength"])
link(nt, bsdf.outputs["BSDF"], out.inputs["Surface"])
fm.cycles.emission_sampling = "NONE"  # faint self-glow: skip light sampling, saves time
floor.data.materials.append(fm)

# ---------------------------------------------------------------- line material (the light)
lm, nt, out = new_mat("CourtLineLight")
mask, front, dist = ignition_nodes(nt, -1800, 300, origin=(0, 0, 0), soft=2.0, front_w=0.7)
fr = nt.nodes.new("ShaderNodeMath"); fr.operation = "MULTIPLY"; fr.location = (-200, 0)
link(nt, front, fr.inputs[0]); fr.inputs[1].default_value = 2.5
tot = nt.nodes.new("ShaderNodeMath"); tot.operation = "ADD"; tot.location = (0, 100)
link(nt, mask, tot.inputs[0]); link(nt, fr.outputs[0], tot.inputs[1])
st = nt.nodes.new("ShaderNodeMath"); st.operation = "MULTIPLY"; st.location = (200, 100)
st.name = st.label = "LineStrength"
link(nt, tot.outputs[0], st.inputs[0]); st.inputs[1].default_value = 90.0
em = nt.nodes.new("ShaderNodeEmission"); em.location = (400, 100)
em.inputs["Color"].default_value = (1.0, 0.80, 0.58, 1)
link(nt, st.outputs[0], em.inputs["Strength"])
link(nt, em.outputs[0], out.inputs["Surface"])
lm.cycles.emission_sampling = "FRONT"
lines.data.materials.append(lm)

# ---------------------------------------------------------------- HOOPR letters
FONT = "/System/Library/Fonts/Supplemental/Impact.ttf"
cu = bpy.data.curves.new("HOOPR", "FONT")
cu.body = "HOOPR"
cu.font = bpy.data.fonts.load(FONT)
cu.align_x = "CENTER"
cu.size = 1.0
cu.space_character = 1.02
cu.extrude = 0.06
cu.bevel_depth = 0.008
cu.bevel_resolution = 2
cu.resolution_u = 24
txt = bpy.data.objects.new("HOOPR", cu)
scene.collection.objects.link(txt)
bpy.context.view_layer.objects.active = txt
txt.select_set(True)
bpy.ops.object.convert(target="MESH")
txt = bpy.context.view_layer.objects.active
txt.rotation_euler = (math.radians(90), 0, 0)
bpy.ops.object.transform_apply(location=False, rotation=True, scale=False)
# scale to target width
LET_W = 22.0
bb = [txt.matrix_world @ Vector(c) for c in txt.bound_box]
w = max(v.x for v in bb) - min(v.x for v in bb)
s = LET_W / w
txt.scale = (s, s, s)
bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
bb = [Vector(c) for c in txt.bound_box]
zmin = min(v.z for v in bb); ymin = min(v.y for v in bb); xmid = (min(v.x for v in bb) + max(v.x for v in bb)) / 2
LET_Y = 22.0
txt.location = (-xmid, LET_Y - ymin, -zmin)
LET_H = max(v.z for v in bb) - zmin
print("letters height", LET_H)
lt, nt, out = new_mat("LetterMonolith")
b = nt.nodes.new("ShaderNodeBsdfPrincipled")
b.inputs["Base Color"].default_value = (0.03, 0.029, 0.028, 1)
b.inputs["Roughness"].default_value = 0.38
b.inputs["Specular IOR Level"].default_value = 0.5
b.inputs["Coat Weight"].default_value = 0.5
b.inputs["Coat Roughness"].default_value = 0.08
link(nt, b.outputs["BSDF"], out.inputs["Surface"])
txt.data.materials.append(lt)
for p in txt.data.polygons:
    p.use_smooth = False

# ---------------------------------------------------------------- hoop (silhouette)
def box(name, size, loc, mat=None):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    ob = obj_from_bmesh(name, bm)
    ob.scale = size; ob.location = loc
    if mat: ob.data.materials.append(mat)
    return ob

dark, nt, out = new_mat("StanchionPaint")
b = nt.nodes.new("ShaderNodeBsdfPrincipled")
b.inputs["Base Color"].default_value = (0.004, 0.004, 0.005, 1)
b.inputs["Roughness"].default_value = 0.85
link(nt, b.outputs["BSDF"], out.inputs["Surface"])

glass, nt, out = new_mat("BackboardGlass")
b = nt.nodes.new("ShaderNodeBsdfPrincipled")
b.inputs["Base Color"].default_value = (0.9, 0.95, 0.95, 1)
b.inputs["Transmission Weight"].default_value = 1.0
b.inputs["Roughness"].default_value = 0.02
b.inputs["IOR"].default_value = 1.5
link(nt, b.outputs["BSDF"], out.inputs["Surface"])

orange, nt, out = new_mat("RimOrange")
b = nt.nodes.new("ShaderNodeBsdfPrincipled")
b.inputs["Base Color"].default_value = (0.85, 0.18, 0.03, 1)
b.inputs["Metallic"].default_value = 0.6
b.inputs["Roughness"].default_value = 0.3
link(nt, b.outputs["BSDF"], out.inputs["Surface"])

white, nt, out = new_mat("NetWhite")
b = nt.nodes.new("ShaderNodeBsdfPrincipled")
b.inputs["Base Color"].default_value = (0.8, 0.8, 0.78, 1)
b.inputs["Roughness"].default_value = 0.7
link(nt, b.outputs["BSDF"], out.inputs["Surface"])

BB_Y = BASE_Y - 1.2
box("Backboard", (1.8, 0.03, 1.05), (0, BB_Y, 2.9 + 0.525), glass)
# backboard frame + shooter square as thin white strips (painted on glass)
for (sx, sz, x, z) in [(1.8, 0.05, 0, 2.9 + 0.025), (1.8, 0.05, 0, 3.95 - 0.025),
                       (0.05, 1.05, -0.875, 3.425), (0.05, 1.05, 0.875, 3.425),
                       (0.59, 0.05, 0, 3.0 + 0.025), (0.59, 0.05, 0, 3.45 - 0.025),
                       (0.05, 0.45, -0.27, 3.225), (0.05, 0.45, 0.27, 3.225)]:
    box("BBPaint", (sx, 0.034, sz), (x, BB_Y, z), white)
# stanchion behind baseline
# arena-style: backboard hangs from the dark ceiling on a steel frame
for x in (-0.55, 0.55):
    box("HangerRod", (0.07, 0.07, 10.0), (x, BB_Y + 0.25, 3.95 + 5.0 - 0.3), dark)
box("HangerFrame", (1.4, 0.08, 0.08), (0, BB_Y + 0.25, 3.85), dark)
box("HangerFrame", (1.4, 0.08, 0.08), (0, BB_Y + 0.25, 3.0), dark)
box("BBBracket", (0.5, 0.25, 0.4), (0, BB_Y + 0.14, 3.35), dark)
# rim
bpy.ops.mesh.primitive_torus_add(major_radius=0.2325, minor_radius=0.009, major_segments=64, minor_segments=12,
                                 location=(BASKET.x, BASKET.y, 3.05))
rim = bpy.context.active_object; rim.name = "Rim"; rim.data.materials.append(orange)
box("RimMount", (0.12, 0.17, 0.06), (0, BB_Y - 0.09, 3.04), orange)
# net: tapered cylinder, wireframe
bpy.ops.mesh.primitive_cone_add(vertices=12, radius1=0.15, radius2=0.225, depth=0.42,
                                location=(BASKET.x, BASKET.y, 3.05 - 0.21), end_fill_type="NOTHING")
net = bpy.context.active_object; net.name = "Net"
bpy.ops.object.mode_set(mode="EDIT")
bpy.ops.mesh.select_all(action="SELECT")
bpy.ops.mesh.subdivide(number_cuts=4)
bpy.ops.object.mode_set(mode="OBJECT")
wf = net.modifiers.new("wire", "WIREFRAME"); wf.thickness = 0.006
net.rotation_euler = (0, 0, math.radians(15))
net.data.materials.append(white)

# ---------------------------------------------------------------- glow bounce at the letters' feet
# A camera-invisible area light lying on the floor between baseline and letters,
# facing up: stands in for the court glow washing up the letter faces.
ld = bpy.data.lights.new("CourtSpill", "AREA")
ld.shape = "RECTANGLE"; ld.size = 26.0; ld.size_y = 0.6
ld.color = (1.0, 0.72, 0.48)
ld.energy = 0.0
spill = bpy.data.objects.new("CourtSpill", ld)
scene.collection.objects.link(spill)
spill.location = (0, LET_Y - 0.8, 0.05)
spill.rotation_euler = (math.radians(127), 0, 0)  # emit toward the letter faces
spill.visible_camera = False
spill.visible_glossy = False
ld.energy = 0.0; ld.keyframe_insert("energy", frame=24)
ld.energy = 2600.0; ld.keyframe_insert("energy", frame=66)

# ---------------------------------------------------------------- court glow pool
# Camera- and reflection-invisible soft disk over the court: it brings out the maple
# under the glowing lines and fades up with the ignition, so the court reads as the
# one lit thing in a black room. The light falls off into darkness past the court.
pl = bpy.data.lights.new("CourtGlow", "AREA")
pl.shape = "DISK"; pl.size = 12.0
pl.color = (1.0, 0.76, 0.52)
pool = bpy.data.objects.new("CourtGlow", pl)
scene.collection.objects.link(pool)
pool.location = (0, 7.5, 9.0)
pool.visible_camera = False
pool.visible_glossy = False
pl.energy = 0.0; pl.keyframe_insert("energy", frame=10)
pl.energy = 3800.0; pl.keyframe_insert("energy", frame=60)

# ---------------------------------------------------------------- camera
cam_d = bpy.data.cameras.new("Cam")
cam_d.lens = 28
cam_d.sensor_width = 36
cam_d.dof.use_dof = True
cam_d.dof.aperture_fstop = 4.0
cam = bpy.data.objects.new("Cam", cam_d)
scene.collection.objects.link(cam)
scene.camera = cam
tgt = bpy.data.objects.new("CamTarget", None)
scene.collection.objects.link(tgt)
tr = cam.constraints.new("TRACK_TO"); tr.target = tgt
tr.track_axis = "TRACK_NEGATIVE_Z"; tr.up_axis = "UP_Y"
cam_d.dof.focus_object = tgt

CAM_KEYS = [  # frame, cam loc, target loc
    (1,      (-5.2, -6.5, 0.38), (-0.8, 10.0, 1.6)),
    (FRAMES, (0.0, 0.2, 1.05),  (0.0, 18.0, 3.5)),
]
for f, cl, tl in CAM_KEYS:
    cam.location = cl; cam.keyframe_insert("location", frame=f)
    tgt.location = tl; tgt.keyframe_insert("location", frame=f)

def ease(ob, kind="BEZIER"):
    ad = ob.animation_data
    if not ad or not ad.action:
        return
    fcs = []
    try:
        fcs = ad.action.fcurves
    except Exception:
        for layer in ad.action.layers:
            for strip in layer.strips:
                for cb in strip.channelbags:
                    fcs.extend(cb.fcurves)
    for fc in fcs:
        for kp in fc.keyframe_points:
            kp.interpolation = kind
            kp.easing = "AUTO"
for ob in (cam, tgt):
    ease(ob)

# ---------------------------------------------------------------- compositor: bloom + subtle lens
ng = bpy.data.node_groups.new("HooprComp", "CompositorNodeTree")
scene.compositing_node_group = ng
ng.interface.new_socket("Image", in_out="OUTPUT", socket_type="NodeSocketColor")
rl = ng.nodes.new("CompositorNodeRLayers"); rl.location = (-600, 0)
gl = ng.nodes.new("CompositorNodeGlare"); gl.location = (-300, 0)
gl.inputs["Type"].default_value = "Bloom"
gl.inputs["Quality"].default_value = "High"
gl.inputs["Threshold"].default_value = 0.9
gl.inputs["Strength"].default_value = 0.4
gl.inputs["Size"].default_value = 0.5
gl.inputs["Saturation"].default_value = 1.0
gl.name = "Bloom"
ld2 = ng.nodes.new("CompositorNodeLensdist"); ld2.location = (0, 0)
try:
    ld2.inputs["Dispersion"].default_value = 0.012
    ld2.inputs["Distortion"].default_value = -0.008
except Exception as e:
    print("lensdist", e)
go = ng.nodes.new("NodeGroupOutput"); go.location = (300, 0)
ng.links.new(rl.outputs["Image"], gl.inputs["Image"])
ng.links.new(gl.outputs["Image"], ld2.inputs["Image"])
ng.links.new(ld2.outputs["Image"], go.inputs[0])

# ---------------------------------------------------------------- save
blend = os.path.join(HERE, "hoopr_court.blend")
bpy.ops.wm.save_as_mainfile(filepath=blend, relative_remap=True)
print("saved", blend)

if STILL:
    f, outp = int(STILL[0]), STILL[1]
    scene.frame_set(f)
    scene.render.resolution_percentage = PCT
    scene.render.filepath = outp
    bpy.ops.render.render(write_still=True)
    print("rendered", outp)
