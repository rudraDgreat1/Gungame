# GunGameOffline - character builder for Blender (run inside Blender).
# Builds 8 stylized chibi characters, each holding its own gun, facing +Y.
# Re-running replaces everything in the "Characters" and "_Preview" collections.
import bpy, bmesh, math, random, os
from mathutils import Vector, Matrix, Quaternion

OUT_DIR = r"C:\Users\Victus\Desktop\Game Devjourney\GungameOffline\Characters"


# ---------------------------------------------------------------- helpers
def lin(h):
    """hex sRGB -> linear rgb tuple"""
    h = h.lstrip('#')
    out = []
    for i in (0, 2, 4):
        c = int(h[i:i + 2], 16) / 255.0
        out.append(c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4)
    return tuple(out)


REUSE_MATS = False  # True when rebuilding one character: update existing materials in place


def _new_mat(name):
    m = bpy.data.materials.get(name)
    if m and REUSE_MATS:
        return m
    if m:
        bpy.data.materials.remove(m)
    m = bpy.data.materials.new(name)
    try:
        m.use_nodes = True
    except Exception:
        pass
    return m


def mat(name, hexcol, rough=0.6, metal=0.0, emit=None, strength=0.0):
    m = _new_mat(name)
    b = m.node_tree.nodes.get("Principled BSDF")
    col = lin(hexcol)
    b.inputs["Base Color"].default_value = (*col, 1)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    if emit:
        b.inputs["Emission Color"].default_value = (*lin(emit), 1)
        b.inputs["Emission Strength"].default_value = strength
    m.diffuse_color = (*col, 1)
    m.roughness = rough
    m.metallic = metal
    return m


def band_mat(name, axis, stops, lo=-1.0, hi=1.0, freq=None, rough=0.7):
    """Stripes/bands from object-space coordinate. stops = [(pos, hex), ...]"""
    if REUSE_MATS and name in bpy.data.materials:
        return bpy.data.materials[name]
    m = _new_mat(name)
    nt = m.node_tree
    n, l = nt.nodes, nt.links
    b = n.get("Principled BSDF")
    b.inputs["Roughness"].default_value = rough
    tc = n.new("ShaderNodeTexCoord")
    sep = n.new("ShaderNodeSeparateXYZ")
    l.new(tc.outputs["Object"], sep.inputs[0])
    comp = sep.outputs["XYZ".index(axis)]
    if freq:
        mul = n.new("ShaderNodeMath"); mul.operation = 'MULTIPLY'
        mul.inputs[1].default_value = freq
        l.new(comp, mul.inputs[0])
        fr = n.new("ShaderNodeMath"); fr.operation = 'FRACT'
        l.new(mul.outputs[0], fr.inputs[0])
        val = fr.outputs[0]
    else:
        mr = n.new("ShaderNodeMapRange")
        mr.inputs["From Min"].default_value = lo
        mr.inputs["From Max"].default_value = hi
        l.new(comp, mr.inputs["Value"])
        val = mr.outputs["Result"]
    ramp = n.new("ShaderNodeValToRGB")
    cr = ramp.color_ramp
    cr.interpolation = 'CONSTANT'
    els = cr.elements
    els[0].position = stops[0][0]; els[0].color = (*lin(stops[0][1]), 1)
    els[1].position = stops[1][0]; els[1].color = (*lin(stops[1][1]), 1)
    for p, c in stops[2:]:
        e = els.new(p); e.color = (*lin(c), 1)
    l.new(val, ramp.inputs["Fac"])
    l.new(ramp.outputs["Color"], b.inputs["Base Color"])
    m.diffuse_color = (*lin(stops[0][1]), 1)
    return m


def _torus(bm, R, r, seg=40, sides=10):
    rings = []
    for i in range(seg):
        a = 2 * math.pi * i / seg
        ring = []
        for j in range(sides):
            t = 2 * math.pi * j / sides
            ring.append(bm.verts.new(((R + r * math.cos(t)) * math.cos(a),
                                      (R + r * math.cos(t)) * math.sin(a),
                                      r * math.sin(t))))
        rings.append(ring)
    for i in range(seg):
        for j in range(sides):
            bm.faces.new((rings[i][j], rings[(i + 1) % seg][j],
                          rings[(i + 1) % seg][(j + 1) % sides], rings[i][(j + 1) % sides]))


class Builder:
    def __init__(self, coll, parent):
        self.coll = coll
        self.parent = parent
        self.pinv = {}  # parent name -> parent-inverse matrix (lets head parts use character-space coords)

    def part(self, name, kind, dims=(1, 1, 1), loc=(0, 0, 0), rot=(0, 0, 0), m=None,
             bevel=0.0, segs=24, smooth=True, R=0.1, r=0.01, parent=None, open_ends=False):
        me = bpy.data.meshes.new(name)
        bm = bmesh.new()
        if kind == 'cube':
            bmesh.ops.create_cube(bm, size=1.0)
        elif kind == 'sphere':
            bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=max(6, segs // 2), radius=0.5)
        elif kind == 'cyl':
            bmesh.ops.create_cone(bm, cap_ends=not open_ends, cap_tris=False, segments=segs,
                                  radius1=0.5, radius2=0.5, depth=1.0)
        elif kind == 'cone':
            bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=segs,
                                  radius1=0.5, radius2=0.0, depth=1.0)
        elif kind == 'torus':
            _torus(bm, R, r)
        if kind != 'torus':
            bmesh.ops.scale(bm, vec=dims, verts=bm.verts)
        bm.to_mesh(me)
        bm.free()
        if smooth and kind != 'cube':
            for p in me.polygons:
                p.use_smooth = not (kind == 'cyl' and abs(p.normal.z) > 0.9)
        ob = bpy.data.objects.new(name, me)
        self.coll.objects.link(ob)
        ob.parent = parent or self.parent
        if ob.parent.name in self.pinv:
            ob.matrix_parent_inverse = self.pinv[ob.parent.name]
        ob.location = loc
        if len(rot) == 4:
            ob.rotation_mode = 'QUATERNION'
            ob.rotation_quaternion = rot
        else:
            ob.rotation_euler = rot
        if m:
            me.materials.append(m)
        if bevel:
            mod = ob.modifiers.new("Bevel", 'BEVEL')
            mod.width = bevel
            mod.segments = 2
            mod.limit_method = 'ANGLE'
        return ob

    def limb(self, name, p1, p2, radius, m, parent=None, segs=16):
        p1, p2 = Vector(p1), Vector(p2)
        d = p2 - p1
        q = d.to_track_quat('Z', 'Y')
        return self.part(name, 'cyl', (radius * 2, radius * 2, d.length), (p1 + p2) / 2, q, m,
                         segs=segs, parent=parent)

    def empty(self, name, loc, parent=None):
        e = bpy.data.objects.new(name, None)
        e.empty_display_type = 'PLAIN_AXES'
        e.empty_display_size = 0.15
        self.coll.objects.link(e)
        e.parent = parent or self.parent
        e.location = loc
        return e


# ---------------------------------------------------------------- shared materials
M = {}


def shared_mats():
    M['gunmetal'] = mat("Gun_Metal", "#2b2e33", rough=0.35, metal=0.8)
    M['gunblack'] = mat("Gun_Black", "#141518", rough=0.5, metal=0.3)
    M['wood'] = mat("Gun_Wood", "#6b3f22", rough=0.55)
    M['gold'] = mat("Gold", "#e8b84a", rough=0.22, metal=1.0, emit="#ffb43a", strength=0.25)
    M['eye'] = mat("Eye", "#0b0b0d", rough=0.2)
    M['mouth'] = mat("Mouth", "#5a2a22", rough=0.6)
    M['lens_dark'] = mat("Lens_Dark", "#0c0d12", rough=0.05, metal=0.6)
    M['frame_black'] = mat("Frame_Black", "#0e0e10", rough=0.3)
    M['frame_metal'] = mat("Frame_Metal", "#b8b4ad", rough=0.25, metal=1.0)
    M['frame_white'] = mat("Frame_White", "#f2f2f2", rough=0.3)
    M['shoe_dark'] = mat("Shoe_Dark", "#1b1b1f", rough=0.6)
    M['shoe_white'] = mat("Shoe_White", "#e6e6e2", rough=0.6)
    M['bag'] = mat("Backpack_Black", "#1c1d21", rough=0.8)
    M['silver'] = mat("Silver", "#d0d0d0", rough=0.2, metal=1.0)
    M['gem_red'] = mat("Gem_Red", "#ff1a3a", rough=0.05, emit="#ff1a3a", strength=2.0)
    M['gem_blue'] = mat("Gem_Blue", "#1a7dff", rough=0.05, emit="#1a7dff", strength=2.0)
    M['gem_green'] = mat("Gem_Green", "#19e07a", rough=0.05, emit="#19e07a", strength=2.0)
    M['gold_bright'] = mat("Gold_Royal", "#ffcc4d", rough=0.15, metal=1.0, emit="#ffb52e", strength=0.8)
    M['velvet_red'] = mat("Velvet_Crimson", "#9e0f2a", rough=0.85)
    M['pearl'] = mat("Pearl", "#fff6e8", rough=0.15, emit="#fff6e8", strength=0.5)


# ---------------------------------------------------------------- guns (local: +Y forward, origin = grip top)
def gun(b, kind, g, neon):
    """Builds a gun under empty g. Returns local offset for the support (left) hand."""
    gm, gb, wd = M['gunmetal'], M['gunblack'], M['wood']
    P = lambda *a, **k: b.part(*a, parent=g, **k)
    strip = lambda name, dims, loc: P(name, 'cube', dims, loc, m=neon)
    rx = (math.pi / 2, 0, 0)  # cylinder along Y
    if kind == 'smg':
        P("SMG_Body", 'cube', (0.07, 0.34, 0.1), (0, 0.08, 0.02), m=gb, bevel=0.01)
        P("SMG_Barrel", 'cyl', (0.035, 0.035, 0.14), (0, 0.31, 0.04), rx, gm)
        P("SMG_Mag", 'cube', (0.04, 0.05, 0.17), (0, 0.15, -0.1), (0.15, 0, 0), gm)
        P("SMG_Grip", 'cube', (0.045, 0.055, 0.11), (0, -0.01, -0.06), (-0.25, 0, 0), gb)
        P("SMG_Stock", 'cube', (0.03, 0.16, 0.04), (0, -0.16, 0.03), m=gm)
        P("SMG_StockPad", 'cube', (0.05, 0.03, 0.09), (0, -0.24, 0.01), m=gb)
        strip("SMG_Neon", (0.072, 0.2, 0.012), (0, 0.1, 0.06))
        return Vector((0, 0.17, -0.02))
    if kind == 'shotgun':
        P("SG_Receiver", 'cube', (0.065, 0.2, 0.09), (0, 0.04, 0.02), m=gb, bevel=0.01)
        P("SG_Barrel", 'cyl', (0.045, 0.045, 0.56), (0, 0.42, 0.045), rx, gm)
        P("SG_Tube", 'cyl', (0.04, 0.04, 0.44), (0, 0.36, 0.0), rx, gm)
        P("SG_Pump", 'cube', (0.07, 0.16, 0.06), (0, 0.3, 0.0), m=wd, bevel=0.012)
        P("SG_Grip", 'cube', (0.045, 0.06, 0.11), (0, -0.04, -0.06), (-0.3, 0, 0), wd)
        P("SG_Stock", 'cube', (0.055, 0.26, 0.09), (0, -0.2, -0.02), (0.12, 0, 0), wd, bevel=0.012)
        strip("SG_Neon", (0.067, 0.12, 0.012), (0, 0.04, 0.07))
        return Vector((0, 0.3, -0.02))
    if kind == 'pistol':
        P("PI_Slide", 'cube', (0.05, 0.24, 0.065), (0, 0.08, 0.045), m=gb, bevel=0.008)
        P("PI_Frame", 'cube', (0.045, 0.16, 0.03), (0, 0.06, 0.0), m=gm)
        P("PI_Grip", 'cube', (0.045, 0.065, 0.13), (0, -0.01, -0.06), (-0.25, 0, 0), gb, bevel=0.008)
        P("PI_Muzzle", 'cyl', (0.025, 0.025, 0.02), (0, 0.205, 0.05), rx, gm)
        strip("PI_Neon", (0.052, 0.16, 0.01), (0, 0.08, 0.08))
        return Vector((-0.03, -0.01, -0.04))
    if kind == 'rifle':  # M416 / SCAR-style assault rifle
        P("AR_UpperReceiver", 'cube', (0.06, 0.3, 0.07), (0, 0.06, 0.04), m=gb, bevel=0.008)
        P("AR_LowerReceiver", 'cube', (0.055, 0.16, 0.05), (0, 0.04, -0.015), m=gm, bevel=0.006)
        P("AR_Handguard", 'cube', (0.066, 0.26, 0.075), (0, 0.33, 0.035), m=gb, bevel=0.01)
        for i in range(5):  # handguard vents
            P(f"AR_Vent_{i}", 'cube', (0.068, 0.025, 0.02), (0, 0.24 + i * 0.045, 0.035), m=gm)
        P("AR_Rail", 'cube', (0.03, 0.52, 0.014), (0, 0.2, 0.082), m=gm)
        P("AR_Barrel", 'cyl', (0.028, 0.028, 0.14), (0, 0.53, 0.04), rx, gm)
        P("AR_Brake", 'cyl', (0.04, 0.04, 0.06), (0, 0.62, 0.04), rx, gb, segs=8)
        P("AR_Mag", 'cube', (0.04, 0.075, 0.17), (0, 0.12, -0.1), (0.25, 0, 0), gb, bevel=0.006)
        P("AR_Grip", 'cube', (0.045, 0.055, 0.11), (0, -0.04, -0.06), (-0.3, 0, 0), gb, bevel=0.006)
        P("AR_VertGrip", 'cube', (0.035, 0.04, 0.1), (0, 0.33, -0.04), m=gb, bevel=0.006)
        P("AR_BufferTube", 'cyl', (0.035, 0.035, 0.14), (0, -0.14, 0.04), rx, gm)
        P("AR_Stock", 'cube', (0.05, 0.13, 0.1), (0, -0.25, 0.02), (0.1, 0, 0), gb, bevel=0.012)
        P("AR_StockPad", 'cube', (0.052, 0.025, 0.11), (0, -0.32, 0.015), m=gm)
        P("AR_SightBase", 'cube', (0.04, 0.07, 0.02), (0, 0.08, 0.1), m=gm)
        P("AR_SightHood", 'cyl', (0.055, 0.055, 0.07), (0, 0.08, 0.13), rx, gb, segs=16)
        P("AR_SightLens", 'cyl', (0.04, 0.04, 0.004), (0, 0.117, 0.13), rx, neon, segs=16)
        P("AR_FrontSight", 'cube', (0.012, 0.02, 0.04), (0, 0.44, 0.1), m=gb)
        strip("AR_Neon", (0.068, 0.2, 0.012), (0, 0.33, 0.074))
        return Vector((0, 0.33, -0.06))
    if kind == 'sniper':
        P("SN_Body", 'cube', (0.06, 0.36, 0.09), (0, 0.06, 0.02), m=gb, bevel=0.01)
        P("SN_Barrel", 'cyl', (0.032, 0.032, 0.5), (0, 0.48, 0.04), rx, gm)
        P("SN_Brake", 'cube', (0.05, 0.06, 0.04), (0, 0.75, 0.04), m=gb, bevel=0.008)
        P("SN_Scope", 'cyl', (0.05, 0.05, 0.26), (0, 0.08, 0.12), rx, gb)
        P("SN_ScopeLensF", 'cyl', (0.058, 0.058, 0.03), (0, 0.22, 0.12), rx, gm)
        P("SN_ScopeLens", 'cyl', (0.045, 0.045, 0.004), (0, 0.237, 0.12), rx, neon)
        P("SN_Grip", 'cube', (0.045, 0.055, 0.11), (0, -0.04, -0.06), (-0.3, 0, 0), gb)
        P("SN_Stock", 'cube', (0.055, 0.28, 0.12), (0, -0.25, -0.01), m=gb, bevel=0.015)
        P("SN_Bolt", 'sphere', (0.035, 0.035, 0.035), (0.05, -0.02, 0.05), m=gm, segs=12)
        strip("SN_Neon", (0.062, 0.3, 0.012), (0, 0.06, -0.03))
        return Vector((0, 0.27, -0.02))
    if kind == 'revolver':
        P("RV_Frame", 'cube', (0.045, 0.14, 0.07), (0, 0.04, 0.03), m=gm, bevel=0.008)
        P("RV_Cylinder", 'cyl', (0.075, 0.075, 0.07), (0, 0.06, 0.03), rx, gm, segs=6)
        P("RV_Barrel", 'cyl', (0.032, 0.032, 0.2), (0, 0.2, 0.045), rx, gm)
        P("RV_Rib", 'cube', (0.02, 0.2, 0.02), (0, 0.2, 0.07), m=gm)
        P("RV_Grip", 'cube', (0.045, 0.06, 0.13), (0, -0.04, -0.05), (-0.35, 0, 0), wd, bevel=0.012)
        strip("RV_Neon", (0.047, 0.1, 0.01), (0, 0.05, 0.068))
        return Vector((-0.03, -0.03, -0.04))
    if kind == 'lmg':
        P("LMG_Body", 'cube', (0.09, 0.4, 0.12), (0, 0.06, 0.03), m=gb, bevel=0.012)
        P("LMG_Shroud", 'cyl', (0.07, 0.07, 0.3), (0, 0.4, 0.05), rx, gm, segs=10)
        P("LMG_Barrel", 'cyl', (0.034, 0.034, 0.16), (0, 0.6, 0.05), rx, gb)
        P("LMG_Box", 'cube', (0.12, 0.13, 0.12), (-0.07, 0.1, -0.07), m=gm, bevel=0.012)
        P("LMG_Handle", 'cube', (0.02, 0.14, 0.05), (0, 0.15, 0.13), m=gb)
        P("LMG_Grip", 'cube', (0.045, 0.055, 0.11), (0, -0.04, -0.06), (-0.3, 0, 0), gb)
        P("LMG_Stock", 'cube', (0.06, 0.22, 0.1), (0, -0.24, 0.02), m=gb, bevel=0.012)
        P("LMG_BipodL", 'cube', (0.012, 0.012, 0.18), (0.03, 0.5, -0.02), (0.9, 0.2, 0), gm)
        P("LMG_BipodR", 'cube', (0.012, 0.012, 0.18), (-0.03, 0.5, -0.02), (0.9, -0.2, 0), gm)
        strip("LMG_Neon", (0.092, 0.3, 0.012), (0, 0.06, 0.096))
        return Vector((0, 0.28, -0.02))
    if kind == 'handcannon':
        au = M['gold']
        P("HC_Slide", 'cube', (0.065, 0.32, 0.085), (0, 0.11, 0.055), m=au, bevel=0.01)
        P("HC_Frame", 'cube', (0.06, 0.22, 0.04), (0, 0.08, 0.0), m=au)
        P("HC_Ports", 'cube', (0.067, 0.06, 0.02), (0, 0.22, 0.08), m=gb)
        P("HC_Muzzle", 'cyl', (0.035, 0.035, 0.02), (0, 0.272, 0.06), rx, gb)
        P("HC_Grip", 'cube', (0.055, 0.075, 0.15), (0, -0.02, -0.07), (-0.25, 0, 0), gb, bevel=0.01)
        strip("HC_Neon", (0.068, 0.2, 0.01), (0, 0.1, 0.1))
        return Vector((-0.035, -0.01, -0.05))
    raise ValueError(kind)


# ---------------------------------------------------------------- character
def build(cfg, origin, chars_coll):
    nm = cfg['name']
    coll = bpy.data.collections.new(nm)
    chars_coll.children.link(coll)
    root = bpy.data.objects.new(nm, None)
    root.empty_display_type = 'ARROWS'
    root.empty_display_size = 0.3
    coll.objects.link(root)
    root.location = origin
    b = Builder(coll, root)

    skin = mat(f"{nm}_Skin", cfg['skin'], rough=0.55)
    hair = mat(f"{nm}_Hair", cfg['hair_col'], rough=0.7)
    shirt = cfg['shirt_mat'](nm) if callable(cfg.get('shirt_mat')) else mat(f"{nm}_Shirt", cfg['shirt'], rough=0.75)
    sleeve = mat(f"{nm}_Sleeve", cfg['sleeve'], rough=0.75)
    pants = mat(f"{nm}_Pants", cfg['pants'], rough=0.8)
    neon = mat(f"{nm}_Neon", cfg['neon'], rough=0.3, emit=cfg['neon'], strength=6.0)
    shoe = M[cfg.get('shoes', 'shoe_dark')]
    bf = cfg.get('buff', 1.0)        # body width multiplier (1.0 = normal)
    af = 1.0 + (bf - 1.0) * 2.0      # arm thickness multiplier (arms bulk up faster)

    # --- neon ring at the feet (player colour, readable from top)
    b.part(f"{nm}_NeonRing", 'torus', R=0.44, r=0.016, loc=(0, 0, 0.012), m=neon)

    # --- legs / feet
    for s, side in ((1, 'R'), (-1, 'L')):
        x = 0.095 * s * bf
        if cfg.get('shorts'):
            b.part(f"{nm}_Short_{side}", 'cyl', (0.19 * bf, 0.19 * bf, 0.2), (x, 0, 0.33), m=pants)
            b.part(f"{nm}_Shin_{side}", 'cyl', (0.13 * af, 0.13 * af, 0.24), (x, 0, 0.14), m=skin)
        else:
            b.part(f"{nm}_Leg_{side}", 'cyl', (0.17 * bf, 0.17 * bf, 0.38), (x, 0, 0.23), m=pants)
        b.part(f"{nm}_Shoe_{side}", 'sphere', (0.13 * bf, 0.22, 0.09), (x, 0.03, 0.045), m=shoe, segs=16)
        if cfg.get('cargo'):
            b.part(f"{nm}_Pocket_{side}", 'cube', (0.03, 0.1, 0.1), (x + 0.085 * s, 0, 0.26), m=pants, bevel=0.01)
            white = M['frame_white']
            b.part(f"{nm}_Stitch_{side}", 'cube', (0.006, 0.006, 0.36), (x + 0.086 * s, -0.04, 0.23), m=white)
            b.part(f"{nm}_StitchP_{side}", 'cube', (0.006, 0.11, 0.006), (x + 0.102 * s, 0, 0.31), m=white)
    b.part(f"{nm}_Hips", 'cube', (0.36 * bf, 0.22 * bf, 0.12), (0, 0, 0.44), m=pants, bevel=0.03)

    # --- torso
    if cfg.get('jacket'):
        jacket = mat(f"{nm}_Jacket", cfg['jacket'], rough=0.7)
        b.part(f"{nm}_Torso", 'cube', (0.44 * bf, 0.26 * bf, 0.37), (0, 0, 0.61), m=jacket, bevel=0.05)
        b.part(f"{nm}_ShirtFront", 'cube', (0.13 * bf, 0.03, 0.35), (0, 0.125 * bf + 0.003, 0.61), m=shirt)
        b.part(f"{nm}_Collar", 'torus', R=0.075, r=0.025, loc=(0, 0, 0.79), m=jacket)
    else:
        b.part(f"{nm}_Torso", 'cube', (0.42 * bf, 0.24 * bf, 0.36), (0, 0, 0.61), m=shirt, bevel=0.05)
    b.part(f"{nm}_Neck", 'cyl', (0.12 * bf, 0.12 * bf, 0.1), (0, 0, 0.81), m=skin)
    if cfg.get('trim'):  # football-jersey trim: collar, side stripes, cuffs (cuffs added with the arms)
        trim = mat(f"{nm}_Trim", cfg['trim'], rough=0.6)
        trim2 = mat(f"{nm}_Trim2", cfg.get('trim2', cfg['trim']), rough=0.6)
        b.part(f"{nm}_JerseyCollar", 'torus', R=0.075, r=0.018, loc=(0, 0.0, 0.79), m=trim2)
        for s, side in ((1, 'R'), (-1, 'L')):
            b.part(f"{nm}_SideStripe_{side}", 'cube', (0.014, 0.08, 0.32), (0.212 * s, 0, 0.6), m=trim)
            b.part(f"{nm}_SideStripe2_{side}", 'cube', (0.015, 0.025, 0.32), (0.213 * s, 0, 0.6), m=trim2)
            b.limb(f"{nm}_VNeck_{side}", (0.065 * s, 0.118, 0.79), (0.0, 0.124, 0.715), 0.011, trim2)
            b.part(f"{nm}_ShoulderPipe_{side}", 'cube', (0.15, 0.03, 0.014), (0.135 * s, 0.0, 0.792), m=trim)
        if cfg.get('crest'):  # simple round club-style badge on the left chest
            b.part(f"{nm}_CrestRing", 'cyl', (0.08, 0.08, 0.012), (-0.11, 0.124, 0.715), (math.pi / 2, 0, 0),
                   trim2, segs=24)
            b.part(f"{nm}_CrestCore", 'cyl', (0.058, 0.058, 0.014), (-0.11, 0.126, 0.715), (math.pi / 2, 0, 0),
                   trim, segs=24)
            for i, dx in enumerate((-0.018, 0.0, 0.018)):
                b.part(f"{nm}_CrestCrown_{i}", 'cone', (0.016, 0.01, 0.03), (-0.11 + dx, 0.124, 0.768), m=trim, segs=6)
    if cfg.get('turtleneck'):
        b.part(f"{nm}_Turtleneck", 'cyl', (0.145, 0.145, 0.08), (0, 0, 0.81), m=sleeve)

    # --- head (built at hz, then scaled down around its centre so shoulders/outfit show from above)
    hz = 0.99
    head = b.empty(f"{nm}_HeadPivot", (0, 0, 0.94))
    head.scale = cfg.get('head_scale', (0.84, 0.84, 0.84))
    b.pinv[head.name] = Matrix.Translation((0, 0, -hz))
    body_parent = b.parent
    b.parent = head
    b.part(f"{nm}_Head", 'sphere', (0.42, 0.42, 0.42), (0, 0, hz), m=skin, segs=32)
    for s, side in ((1, 'R'), (-1, 'L')):
        b.part(f"{nm}_Ear_{side}", 'sphere', (0.04, 0.07, 0.09), (0.205 * s, -0.01, hz - 0.01), m=skin, segs=12)
        b.part(f"{nm}_Eye_{side}", 'sphere', (0.045, 0.03, 0.05), (0.07 * s, 0.192, hz + 0.01), m=M['eye'], segs=12)
        b.part(f"{nm}_Brow_{side}", 'cube', (0.075, 0.02, 0.018), (0.072 * s, 0.19, hz + 0.065),
               (0, -0.12 * s * (1 if cfg.get('frown') else -1), 0), hair)
    if cfg.get('beard') == 'trim':  # shorter, sharper jaw beard so the face reads
        b.part(f"{nm}_Beard", 'sphere', (0.42, 0.34, 0.17), (0, 0.035, hz - 0.135), m=hair, segs=24)
        b.part(f"{nm}_Chin", 'sphere', (0.11, 0.09, 0.09), (0, 0.165, hz - 0.18), m=hair, segs=16)
    elif cfg.get('beard'):
        b.part(f"{nm}_Beard", 'sphere', (0.45, 0.42, 0.31), (0, 0.025, hz - 0.085), m=hair, segs=24)
    if cfg.get('mustache') == 'strong':  # thick mustache with ends curving down
        b.part(f"{nm}_Mustache", 'sphere', (0.2, 0.06, 0.055), (0, 0.197, hz - 0.042), m=hair, segs=16)
        for s, side in ((1, 'R'), (-1, 'L')):
            b.part(f"{nm}_MustacheEnd_{side}", 'sphere', (0.06, 0.045, 0.08), (0.09 * s, 0.183, hz - 0.075),
                   (0, 0.35 * s, 0), hair, segs=12)
    elif cfg.get('mustache') or cfg.get('beard'):
        b.part(f"{nm}_Mustache", 'sphere', (0.14, 0.04, 0.035), (0, 0.198, hz - 0.045), m=hair, segs=16)
    if not cfg.get('beard'):
        b.part(f"{nm}_Mouth", 'sphere', (0.08, 0.02, 0.02 if not cfg.get('smile') else 0.03),
               (0, 0.2, hz - 0.075), m=M['mouth'], segs=12)
    if cfg.get('nose'):  # nose length in metres (0.06 = short, 0.1+ = long)
        L = cfg['nose']
        b.part(f"{nm}_Nose", 'sphere', (0.055, L, 0.075), (0, 0.19 + L * 0.32, hz - 0.02), (-0.15, 0, 0),
               skin, segs=16)
        b.part(f"{nm}_NoseTip", 'sphere', (0.06, 0.05, 0.05), (0, 0.19 + L * 0.72, hz - 0.04), m=skin, segs=12)

    if cfg.get('mole'):  # (x, z offset from head centre); character's left side is -X
        mx, mz = cfg['mole']
        my = math.sqrt(max(0.0, 0.21 ** 2 - mx ** 2 - mz ** 2)) + 0.002
        b.part(f"{nm}_Mole", 'sphere', (0.03, 0.022, 0.03), (mx, my, hz + mz), m=M['eye'], segs=10)

    # --- glasses
    g = cfg.get('glasses')
    if g in ('thin', 'thick'):
        fm = M['frame_metal'] if g == 'thin' else M['frame_black']
        rr = 0.007 if g == 'thin' else 0.013
        for s, side in ((1, 'R'), (-1, 'L')):
            b.part(f"{nm}_GlassRim_{side}", 'torus', R=0.052, r=rr, loc=(0.075 * s, 0.215, hz + 0.01),
                   rot=(math.pi / 2, 0, 0), m=fm)
            b.limb(f"{nm}_GlassArm_{side}", (0.125 * s, 0.205, hz + 0.02), (0.205 * s, 0.0, hz + 0.03), rr, fm)
        b.limb(f"{nm}_GlassBridge", (-0.025, 0.218, hz + 0.02), (0.025, 0.218, hz + 0.02), rr, fm)
    elif g in ('shades_white', 'shades_black'):
        fm = M['frame_white'] if g == 'shades_white' else M['frame_black']
        for s, side in ((1, 'R'), (-1, 'L')):
            b.part(f"{nm}_Lens_{side}", 'cube', (0.11, 0.02, 0.065), (0.068 * s, 0.212, hz + 0.01),
                   m=M['lens_dark'], bevel=0.015)
            b.limb(f"{nm}_ShadeArm_{side}", (0.125 * s, 0.2, hz + 0.03), (0.205 * s, 0.0, hz + 0.035), 0.009, fm)
        b.part(f"{nm}_ShadeBar", 'cube', (0.26, 0.022, 0.022), (0, 0.218, hz + 0.045), m=fm, bevel=0.006)

    # --- hair
    style = cfg['hair']
    rnd = random.Random(cfg['seed'])
    peak = cfg.get('peak', False)  # widow's peak (True or a size multiplier): hairline pushed back at the temples, V point in the middle
    ps = 0.0 if not peak else (1.0 if peak is True else float(peak))
    hc = Vector((0, (-0.085 - 0.03 * (ps - 1.0)) if peak else -0.04, hz + 0.07))
    cap_dims = {'short': (0.44, 0.45, 0.32), 'swept': (0.45, 0.46, 0.35), 'swept_up': (0.45, 0.46, 0.34),
                'messy': (0.46, 0.47, 0.36), 'curly': (0.46, 0.47, 0.36), 'curly_big': (0.48, 0.5, 0.38),
                'volume': (0.47, 0.5, 0.42), 'straight': (0.45, 0.47, 0.35)}[style]
    if style == 'volume':  # tall full dome, combed back
        hc = Vector((0, -0.07, hz + 0.12))
    if cfg.get('flat_hair'):
        cap_dims = (cap_dims[0], cap_dims[1], cap_dims[2] * (0.72 if style == 'volume' else 0.82))
    b.part(f"{nm}_HairCap", 'sphere', cap_dims, hc, m=hair, segs=32)

    def blobs(count, rad, size, zmin_dir):
        made = 0
        tries = 0
        while made < count and tries < count * 20:
            tries += 1
            th = math.acos(rnd.uniform(zmin_dir, 1.0))
            ph = rnd.uniform(0, 2 * math.pi)
            d = Vector((math.sin(th) * math.cos(ph), math.sin(th) * math.sin(ph), math.cos(th)))
            if d.y > 0.25 and d.z < 0.45:   # keep the face clear
                continue
            if peak and d.y > 0.3 and d.z < 0.8:   # receded temples
                continue
            sz = size * rnd.uniform(0.8, 1.2)
            b.part(f"{nm}_Curl_{made:02d}", 'sphere', (sz, sz, sz * 0.9),
                   hc + Vector((0, 0.0, -0.03)) + d * rad, m=hair, segs=12)
            made += 1

    if style == 'curly':
        blobs(42, 0.215, 0.11, -0.15)
    elif style == 'curly_big':
        blobs(60, 0.245, 0.135, -0.2)
    elif style == 'messy':
        blobs(16, 0.21, 0.11, 0.3)
        b.part(f"{nm}_Fringe", 'sphere', (0.34, 0.16, 0.11), (0.02, 0.12, hz + 0.15), (0.3, 0.2, 0.1), hair, segs=16)
    elif style == 'swept':
        b.part(f"{nm}_Fringe", 'sphere', (0.38, 0.18, 0.12), (-0.03, 0.12, hz + 0.15), (0.25, -0.25, 0.15), hair, segs=16)
        b.part(f"{nm}_Volume", 'sphere', (0.42, 0.38, 0.2), (0, -0.01, hz + 0.18), m=hair, segs=16)
    elif style == 'swept_up':
        b.part(f"{nm}_Quiff", 'sphere', (0.34, 0.22, 0.17), (0, 0.09, hz + 0.21), (-0.35, 0, 0), hair, segs=16)
        b.part(f"{nm}_Volume", 'sphere', (0.42, 0.38, 0.2), (0, -0.04, hz + 0.18), m=hair, segs=16)
    elif style == 'short':
        b.part(f"{nm}_Fringe", 'sphere', (0.34, 0.14, 0.09), (0.04, 0.13, hz + 0.14), (0.2, 0.15, 0.2), hair, segs=16)
    elif style == 'volume':  # big, full, neatly combed back
        if cfg.get('flat_hair'):
            b.part(f"{nm}_FrontSwoop", 'sphere', (0.44, 0.3, 0.12), (0, 0.06, hz + 0.2), (0.2, 0, 0), hair, segs=32)
        else:
            b.part(f"{nm}_FrontSwoop", 'sphere', (0.44, 0.3, 0.2), (0, 0.06, hz + 0.24), (0.25, 0, 0), hair, segs=32)
    elif style == 'straight':  # straight hair combed back
        flat = cfg.get('flat_hair', False)
        b.part(f"{nm}_Slick", 'sphere', (0.46, 0.46, 0.14 if flat else 0.25),
               (0, -0.1 - 0.04 * max(0.0, ps - 1), hz + (0.16 if flat else 0.17)), (0.1, 0, 0), hair, segs=24)
        for s, side in ((1, 'R'), (-1, 'L')):
            b.part(f"{nm}_SideHair_{side}", 'sphere', (0.1, 0.3, 0.2), (0.185 * s, -0.06, hz + 0.06),
                   m=hair, segs=16)
    if peak:
        q = Quaternion((1, 0, 0), 0.65) @ Quaternion((0, 1, 0), math.pi)  # point down along the forehead
        b.part(f"{nm}_WidowsPeak", 'cone', (0.2 * ps, 0.05, 0.24 * (1 + 0.5 * (ps - 1))), (0, 0.128 - 0.025 * (ps - 1), hz + 0.16 + 0.075 * (ps - 1)), q, hair, segs=4)

    # --- crown
    if cfg.get('crown') == 'royal':
        au = M['gold_bright']
        cz = hz + 0.33
        band = b.part(f"{nm}_CrownBand", 'cyl', (0.28, 0.28, 0.11), (0, -0.01, cz), m=au, segs=40, open_ends=True)
        sol = band.modifiers.new("Solidify", 'SOLIDIFY'); sol.thickness = 0.02
        for k, zz in enumerate((cz - 0.05, cz + 0.05)):
            b.part(f"{nm}_CrownRim_{k}", 'torus', R=0.143, r=0.012, loc=(0, -0.01, zz), m=au)
        b.part(f"{nm}_CrownVelvet", 'sphere', (0.25, 0.25, 0.16), (0, -0.01, cz + 0.03), m=M['velvet_red'], segs=20)
        for i in range(10):
            a = 2 * math.pi * i / 10 + math.pi / 2
            tall = i % 2 == 0
            h = 0.17 if tall else 0.09
            p = Vector((math.cos(a) * 0.14, math.sin(a) * 0.14 - 0.01, cz + 0.055 + h / 2))
            b.part(f"{nm}_CrownSpike_{i}", 'cone', (0.06, 0.06, h), p, m=au, segs=8)
            if tall:
                b.part(f"{nm}_CrownBall_{i}", 'sphere', (0.035, 0.035, 0.035), p + Vector((0, 0, h / 2 + 0.01)),
                       m=M['pearl'], segs=10)
            gem = (M['gem_red'], M['gem_blue'], M['gem_green'])[i % 3]
            gp = Vector((math.cos(a) * 0.152, math.sin(a) * 0.152 - 0.01, cz))
            b.part(f"{nm}_CrownGem_{i}", 'sphere', (0.03, 0.022, 0.04), gp, (0, 0, a - math.pi / 2), gem, segs=10)
        b.part(f"{nm}_CrownFrontGem", 'sphere', (0.06, 0.03, 0.07), (0, 0.145, cz), m=M['gem_red'], segs=14)
        b.part(f"{nm}_CrownOrb", 'sphere', (0.06, 0.06, 0.06), (0, -0.01, cz + 0.13), m=au, segs=14)
        b.part(f"{nm}_CrownCrossV", 'cube', (0.018, 0.018, 0.07), (0, -0.01, cz + 0.19), m=au)
        b.part(f"{nm}_CrownCrossH", 'cube', (0.05, 0.018, 0.018), (0, -0.01, cz + 0.2), m=au)
    elif cfg.get('crown'):
        au = M['gold']
        cz = hz + 0.32
        band = b.part(f"{nm}_CrownBand", 'cyl', (0.26, 0.26, 0.08), (0, -0.01, cz), m=au, segs=32, open_ends=True)
        sol = band.modifiers.new("Solidify", 'SOLIDIFY'); sol.thickness = 0.018
        for i in range(6):
            a = 2 * math.pi * i / 6 + math.pi / 2
            p = Vector((math.cos(a) * 0.13, math.sin(a) * 0.13 - 0.01, cz + 0.085))
            b.part(f"{nm}_CrownSpike_{i}", 'cone', (0.06, 0.06, 0.1), p, m=au, segs=8)
            b.part(f"{nm}_CrownBall_{i}", 'sphere', (0.03, 0.03, 0.03), p + Vector((0, 0, 0.055)), m=au, segs=10)
            gem = M['gem_red'] if i % 2 == 0 else M['gem_blue']
            gp = Vector((math.cos(a) * 0.137, math.sin(a) * 0.137 - 0.01, cz))
            b.part(f"{nm}_CrownGem_{i}", 'sphere', (0.035, 0.035, 0.035), gp, m=gem, segs=10)

    b.parent = body_parent

    # --- accessories on torso
    if cfg.get('backpack'):
        b.part(f"{nm}_Backpack", 'cube', (0.32, 0.14, 0.36), (0, -0.19, 0.62), m=M['bag'], bevel=0.04)
        b.part(f"{nm}_BackpackPocket", 'cube', (0.22, 0.05, 0.16), (0, -0.27, 0.56), m=M['bag'], bevel=0.02)
        for s, side in ((1, 'R'), (-1, 'L')):
            b.part(f"{nm}_Strap_{side}", 'cube', (0.05, 0.02, 0.3), (0.11 * s, 0.128, 0.63), m=M['bag'])
            b.part(f"{nm}_StrapTop_{side}", 'cube', (0.05, 0.26, 0.02), (0.11 * s, 0.0, 0.795), m=M['bag'])
    if cfg.get('lanyard'):
        ly = mat(f"{nm}_Lanyard", cfg['lanyard'], rough=0.6)
        b.limb(f"{nm}_Lanyard_R", (0.05, 0.11, 0.79), (0.0, 0.128, 0.53), 0.008, ly)
        b.limb(f"{nm}_Lanyard_L", (-0.05, 0.11, 0.79), (0.0, 0.128, 0.53), 0.008, ly)
        b.part(f"{nm}_IDCard", 'cube', (0.07, 0.01, 0.09), (0, 0.13, 0.48), m=M['frame_white'])
    if cfg.get('royal'):
        au = M['gold_bright']
        # gold trim along the open jacket front, gold buttons, chain + medallion
        for s, side in ((1, 'R'), (-1, 'L')):
            b.part(f"{nm}_Lapel_{side}", 'cube', (0.025, 0.02, 0.35), (0.075 * s * bf, 0.132 * bf, 0.61), m=au)
            b.part(f"{nm}_Epaulette_{side}", 'cube', (0.12 * bf, 0.2 * bf, 0.025), (0.2 * s * bf, 0.0, 0.8), m=au, bevel=0.008)
        for k in range(3):
            b.part(f"{nm}_Button_{k}", 'sphere', (0.022, 0.012, 0.022), (-0.105 * bf, 0.135 * bf, 0.68 - k * 0.08), m=au, segs=10)
        b.part(f"{nm}_Chain", 'torus', R=0.1 * bf, r=0.009, loc=(0, 0.05 * bf, 0.74), rot=(-0.95, 0, 0), m=au)
        b.part(f"{nm}_Medallion", 'cyl', (0.07, 0.07, 0.012), (0, 0.137 * bf, 0.64), (math.pi / 2, 0, 0), au, segs=20)
        b.part(f"{nm}_MedallionGem", 'sphere', (0.03, 0.015, 0.03), (0, 0.145 * bf, 0.64), m=M['gem_red'], segs=10)
        b.part(f"{nm}_Belt", 'cube', (0.37 * bf, 0.23 * bf, 0.035), (0, 0, 0.455), m=M['frame_black'])
        b.part(f"{nm}_Buckle", 'cube', (0.06, 0.02, 0.04), (0, 0.117 * bf, 0.455), m=au, bevel=0.006)
        # cape: crimson outside, gold collar bar, flares out behind
        cape = b.part(f"{nm}_Cape", 'cube', (0.5 * bf, 0.025, 0.62), (0, -0.2 * bf, 0.47), (-0.2, 0, 0), M['velvet_red'],
                      bevel=0.01)
        b.part(f"{nm}_CapeTrim", 'cube', (0.5 * bf, 0.03, 0.03), (0, -0.2 * bf - 0.065, 0.165), (-0.2, 0, 0), au)
        b.part(f"{nm}_CapeCollar", 'cube', (0.46 * bf, 0.06, 0.05), (0, -0.13 * bf, 0.8), m=au, bevel=0.01)
    if cfg.get('chain'):
        b.part(f"{nm}_Chain", 'torus', R=0.085, r=0.005, loc=(0, 0.03, 0.775), rot=(-0.5, 0, 0), m=M['silver'])
    if cfg.get('neckband'):
        b.part(f"{nm}_Neckband", 'torus', R=0.09, r=0.014, loc=(0, -0.01, 0.8), rot=(0.25, 0, 0), m=M['frame_black'])
        red = mat(f"{nm}_Wire", "#c8323c", rough=0.4)
        for s, side in ((1, 'R'), (-1, 'L')):
            b.limb(f"{nm}_Wire_{side}", (0.07 * s, 0.07, 0.79), (0.06 * s, 0.13, 0.66), 0.006, red)
            b.part(f"{nm}_Bud_{side}", 'sphere', (0.025, 0.025, 0.03), (0.06 * s, 0.135, 0.65), m=M['frame_black'], segs=10)

    # --- gun + arms
    grip = Vector(cfg.get('grip', (0.05, 0.24, 0.62)))
    gun_root = b.empty(f"{nm}_Gun", grip)
    support = gun(b, cfg['gun'], gun_root, neon)
    hand_R = grip + Vector((0, -0.01, -0.03))
    hand_L = grip + support
    arm_mat_upper = sleeve
    long_sleeve = cfg.get('long_sleeve', False)
    for s, side, hand in ((1, 'R', hand_R), (-1, 'L', hand_L)):
        sh = Vector((0.235 * s * bf, 0.0, 0.73))
        b.part(f"{nm}_Shoulder_{side}", 'sphere', (0.16 * af, 0.16 * af, 0.15 * af), sh, m=arm_mat_upper, segs=16)
        el = (sh + hand) / 2 + Vector((0.09 * s, -0.04, -0.07))
        if long_sleeve:
            b.limb(f"{nm}_UpperArm_{side}", sh, el, 0.058 * af, arm_mat_upper)
            b.part(f"{nm}_Elbow_{side}", 'sphere', (0.112 * af, 0.112 * af, 0.112 * af), el, m=arm_mat_upper, segs=12)
            b.limb(f"{nm}_Forearm_{side}", el, hand, 0.05 * af, arm_mat_upper)
        else:
            mid = sh + (el - sh) * 0.55
            b.limb(f"{nm}_Sleeve_{side}", sh, mid, 0.07 * af, arm_mat_upper)
            if cfg.get('trim'):
                dvec = (mid - sh).normalized()
                b.limb(f"{nm}_Cuff_{side}", mid - dvec * 0.02, mid + dvec * 0.005, 0.074,
                       bpy.data.materials[f"{nm}_Trim"])
            b.limb(f"{nm}_UpperArm_{side}", mid, el, 0.048 * af, skin)
            b.part(f"{nm}_Elbow_{side}", 'sphere', (0.094 * af, 0.094 * af, 0.094 * af), el, m=skin, segs=12)
            b.limb(f"{nm}_Forearm_{side}", el, hand, 0.044 * af, skin)
        b.part(f"{nm}_Hand_{side}", 'sphere', (0.1 * bf, 0.1 * bf, 0.09 * bf), hand, m=skin, segs=14)
        if cfg.get('watch') and side == 'L':
            wm = mat(f"{nm}_Watch", cfg['watch'], rough=0.4)
            wp = hand + (el - hand).normalized() * 0.07
            b.limb(f"{nm}_Watch", wp - (el - hand).normalized() * 0.018, wp + (el - hand).normalized() * 0.018,
                   0.054 if not long_sleeve else 0.06, wm)
    # --- height (ring stays the same size for every player)
    hs = cfg.get('height', 1.0)
    if hs != 1.0:
        root.scale = (hs, hs, hs)
        ring = bpy.data.objects[f"{nm}_NeonRing"]
        ring.scale = (1 / hs, 1 / hs, 1 / hs)
    # --- shirt text
    if cfg.get('shirt_text'):
        cu = bpy.data.curves.new(f"{nm}_ShirtText", 'FONT')
        cu.body = cfg['shirt_text']
        cu.align_x = 'CENTER'; cu.align_y = 'CENTER'
        cu.size = 0.095; cu.extrude = 0.004
        try:
            cu.font = bpy.data.fonts.load("C:/Windows/Fonts/arialbd.ttf", check_existing=True)
        except Exception:
            pass
        t = bpy.data.objects.new(f"{nm}_ShirtText", cu)
        coll.objects.link(t)
        t.parent = root
        t.location = cfg.get('text_loc', (0, 0.126, 0.64))
        t.rotation_euler = (math.pi / 2, 0, math.pi)
        t.data.materials.append(mat(f"{nm}_TextMat", cfg.get('text_col', "#ffffff"), rough=0.5,
                                    emit=cfg.get('text_col', "#ffffff"), strength=0.3))
    if cfg.get('sleeve_text'):  # number on the outside of the upper arm
        for side in cfg.get('sleeve_sides', 'L'):
            sgn = 1 if side == 'R' else -1
            cu = bpy.data.curves.new(f"{nm}_SleeveText_{side}", 'FONT')
            cu.body = cfg['sleeve_text']
            cu.align_x = 'CENTER'; cu.align_y = 'CENTER'
            cu.size = 0.095; cu.extrude = 0.004
            try:
                cu.font = bpy.data.fonts.load("C:/Windows/Fonts/arialbd.ttf", check_existing=True)
            except Exception:
                pass
            t = bpy.data.objects.new(f"{nm}_SleeveText_{side}", cu)
            coll.objects.link(t)
            t.parent = root
            t.location = (0.312 * sgn, 0.0, 0.725)
            t.rotation_euler = (math.pi / 2, 0, math.pi / 2 * sgn)
            col = cfg.get('sleeve_text_col', "#ffffff")
            t.data.materials.append(mat(f"{nm}_SleeveTextMat", col, rough=0.5))
    if cfg.get('back_text'):
        cu = bpy.data.curves.new(f"{nm}_BackText", 'FONT')
        cu.body = cfg['back_text']
        cu.align_x = 'CENTER'; cu.align_y = 'CENTER'
        cu.size = cfg.get('back_size', 0.17); cu.extrude = 0.005
        try:
            cu.font = bpy.data.fonts.load("C:/Windows/Fonts/arialbd.ttf", check_existing=True)
        except Exception:
            pass
        t = bpy.data.objects.new(f"{nm}_BackText", cu)
        coll.objects.link(t)
        t.parent = root
        t.location = (0, -0.124, cfg.get('back_z', 0.6))
        t.rotation_euler = (math.pi / 2, 0, 0)
        if cfg.get('back_text_col'):
            t.data.materials.append(mat(f"{nm}_BackTextMat", cfg['back_text_col'], rough=0.5))
        else:
            t.data.materials.append(bpy.data.materials.get(f"{nm}_Trim") or mat(f"{nm}_BackTextMat", "#c9a24a"))
    rig(cfg, root, coll)
    return root


# ---------------------------------------------------------------- skeleton + animation
LEG_KEYS = ("_Leg_", "_Short_", "_Shin_", "_Shoe_", "_Pocket_", "_Stitch_", "_StitchP_")
ARM_KEYS = ("_Shoulder_", "_Sleeve_", "_UpperArm_", "_Elbow_", "_Forearm_", "_Hand_", "_Watch", "_Cuff_",
            "_SleeveText_")


def rig(cfg, root, coll):
    """Adds an armature (root > hips > spine > head / arms, hips > leg.L / leg.R), parents the rigid
    body parts to its bones, and creates Walk + Idle actions."""
    nm = cfg['name']
    vl = bpy.context.view_layer
    for old in (f"{nm}_Walk", f"{nm}_Idle"):
        if old in bpy.data.actions:
            bpy.data.actions.remove(bpy.data.actions[old])
    if f"{nm}_Rig" in bpy.data.armatures and bpy.data.armatures[f"{nm}_Rig"].users == 0:
        bpy.data.armatures.remove(bpy.data.armatures[f"{nm}_Rig"])
    ad = bpy.data.armatures.new(f"{nm}_Rig")
    ad.display_type = 'STICK'
    arm = bpy.data.objects.new(f"{nm}_Rig", ad)
    coll.objects.link(arm)
    arm.parent = root
    arm.show_in_front = True
    leg_x = abs(bpy.data.objects.get(f"{nm}_Leg_R", bpy.data.objects.get(f"{nm}_Short_R")).location.x)

    prev_active = vl.objects.active
    vl.objects.active = arm
    bpy.ops.object.mode_set(mode='EDIT')
    eb = ad.edit_bones

    def bone(name, head, tail, parent=None):
        b_ = eb.new(name)
        b_.head = head; b_.tail = tail; b_.roll = 0.0
        if parent:
            b_.parent = eb[parent]
        return b_

    bone("root", (0, 0, 0), (0, 0.3, 0))
    bone("hips", (0, 0, 0.42), (0, 0, 0.5), "root")
    bone("spine", (0, 0, 0.5), (0, 0, 0.8), "hips")
    bone("head", (0, 0, 0.82), (0, 0, 1.1), "spine")
    bone("arms", (0, 0, 0.72), (0, 0.3, 0.72), "spine")   # arms + gun move together (aim / sway)
    for side, sx in (("L", -1), ("R", 1)):
        bone(f"leg.{side}", (leg_x * sx, 0, 0.42), (leg_x * sx, 0, 0.05), "hips")
    bpy.ops.object.mode_set(mode='OBJECT')
    vl.objects.active = prev_active

    # ---- parent parts to bones, keeping where they are
    plan = []
    for ob in list(coll.objects):
        if ob is arm or ob.parent is not root:
            continue
        n = ob.name
        if n == f"{nm}_NeonRing":
            bname = "root"
        elif n == f"{nm}_HeadPivot":
            bname = "head"
        elif n == f"{nm}_Gun" or (any(k in n for k in ARM_KEYS) and "ShoulderPipe" not in n):
            bname = "arms"
        elif any(k in n for k in LEG_KEYS):
            bname = "leg.L" if n.endswith("_L") else "leg.R"
        else:
            bname = "spine"
        plan.append((ob, bname, ob.matrix_world.copy()))
    for ob, bname, _ in plan:
        ob.parent = arm
        ob.parent_type = 'BONE'
        ob.parent_bone = bname
        ob.matrix_parent_inverse = Matrix.Identity(4)
    vl.update()
    for ob, _, mw in plan:
        ob.matrix_world = mw
    vl.update()

    # ---- animations
    pb = arm.pose.bones
    for p_ in pb:
        p_.rotation_mode = 'XYZ'
    arm.animation_data_create()
    d = math.radians

    def key(frame, poses):
        for bname, (rot, loc) in poses.items():
            p_ = pb[bname]
            p_.rotation_euler = rot
            p_.location = loc
            p_.keyframe_insert("rotation_euler", frame=frame)
            p_.keyframe_insert("location", frame=frame)

    def walk_pose(phase):  # phase 0..1
        sw = math.sin(phase * 2 * math.pi)
        bob = abs(math.cos(phase * 2 * math.pi))
        return {
            "leg.R": ((d(28) * sw, 0, 0), (0, 0, 0)),
            "leg.L": ((-d(28) * sw, 0, 0), (0, 0, 0)),
            "hips": ((0, d(4) * sw, 0), (0, 0.025 * (1 - bob), 0)),
            "spine": ((d(3), -d(5) * sw, 0), (0, 0, 0)),
            "head": ((0, d(4) * sw, 0), (0, 0, 0)),
            "arms": ((d(2) * (1 - bob), 0, d(2) * sw), (0, 0, 0.01 * (1 - bob))),
            "root": ((0, 0, 0), (0, 0, 0)),
        }

    def idle_pose(phase):
        br = (1 - math.cos(phase * 2 * math.pi)) / 2
        return {
            "leg.R": ((0, 0, 0), (0, 0, 0)), "leg.L": ((0, 0, 0), (0, 0, 0)),
            "hips": ((0, 0, 0), (0, 0.006 * br, 0)),
            "spine": ((d(1.5) * br, 0, 0), (0, 0, 0)),
            "head": ((-d(2) * br, 0, 0), (0, 0, 0)),
            "arms": ((d(2.5) * br, 0, 0), (0, 0, 0.006 * br)),
            "root": ((0, 0, 0), (0, 0, 0)),
        }

    made = {}
    for aname, fn, length, steps in (("Idle", idle_pose, 48, 8), ("Walk", walk_pose, 24, 8)):
        arm.animation_data.action = None
        for i in range(steps + 1):
            key(1 + length * i / steps, fn(i / steps))
        act = arm.animation_data.action
        act.name = f"{nm}_{aname}"
        act.use_fake_user = True
        made[aname] = act
    arm.animation_data.action = made["Walk"]   # default: walk (frames 1-24 loop)
    for p_ in pb:
        p_.rotation_euler = (0, 0, 0); p_.location = (0, 0, 0)
    return arm


# ---------------------------------------------------------------- the 8 characters
CHARS = [
    dict(name="Arya", seed=1, skin="#d2a07e", hair="curly", peak=True, sleeve_text="5", back_text="10", back_text_col="#ffffff", hair_col="#141010", glasses='thin', mustache=True,
         smile=True,
         shirt_mat=lambda nm: band_mat(f"{nm}_Shirt", 'X', [(0.0, "#a50044"), (0.5, "#1d3f9a")], freq=5.0),
         sleeve="#1d3f9a", pants="#2a3242", shoes='shoe_white', lanyard="#2f5fc4",
         watch="#2f5fc4", neon="#24a8ff", gun='rifle', grip=(0.05, 0.2, 0.62)),
    dict(name="Vinay", seed=2, skin="#e8c0a0", hair="volume", flat_hair=True, hair_col="#16110e", mustache='strong', frown=True,
         shirt="#2f6fd6", sleeve="#2f6fd6", pants="#26282e", neon="#ff2a2a", gun='rifle', grip=(0.05, 0.2, 0.62)),
    dict(name="Anagh", seed=3, skin="#d0a07f", hair="short", nose=0.11, hair_col="#24170f", smile=True,
         shirt="#151518", sleeve="#151518", long_sleeve=True, turtleneck=True, chain=True,
         pants="#3f5a80", watch="#101012", neon="#a640ff", gun='rifle', grip=(0.05, 0.2, 0.62)),
    dict(name="Abhyudeet", seed=4, skin="#8e5f42", hair="short", height=0.88,
         shirt_text="GOD", text_col="#62ff2a", text_loc=(0, 0.127, 0.745), hair_col="#0f0d0c",
         shirt_mat=lambda nm: band_mat(f"{nm}_Shirt", 'Z',
                                       [(0.0, "#1d2944"), (0.62, "#e9ecef"), (0.72, "#1d2944"), (0.8, "#3f7a5a"),
                                        (0.86, "#1d2944")], freq=5.0),
         sleeve="#1d2944", pants="#3a3a3e", neon="#62ff2a", gun='rifle', grip=(0.05, 0.2, 0.62)),
    dict(name="Tan", seed=5, skin="#a87552", hair="curly", height=1.12, nose=0.1, hair_col="#0e0c0c", glasses='shades_white',
         shirt="#4f8a86", jacket="#16171c", sleeve="#16171c", long_sleeve=True,
         pants="#121317", cargo=True, neon="#ff2fb4", gun='rifle', grip=(0.05, 0.2, 0.62)),
    dict(name="Smit", seed=6, skin="#d9aa86", hair="straight", flat_hair=True, mole=(-0.05, -0.115),
         sleeve_text="15", sleeve_text_col="#d4a83a", head_scale=(0.76, 0.84, 0.93), nose=0.085, hair_col="#21160f", smile=True,
         shirt="#f7f7f4", sleeve="#f7f7f4", trim="#d4a83a", trim2="#1b2a5e", crest=True, back_text="7", pants="#f2f2ee", shoes='shoe_white', neon="#ff8a1a", gun='rifle', grip=(0.05, 0.2, 0.62)),
    dict(name="Aryan", seed=7, skin="#a57455", hair="straight", peak=1.4, hair_col="#15100d", glasses='shades_black',
         smile=True, shirt="#6f9a97", sleeve="#6f9a97", pants="#1d2440", shorts=True, neckband=True,
         neon="#18ffd5", gun='rifle', grip=(0.05, 0.2, 0.62)),
    dict(name="Rudransh", seed=8, skin="#c39474", hair="curly_big", hair_col="#120e0c", glasses='thick',
         beard='trim', shirt="#f4f2ee", jacket="#4a1a78", sleeve="#4a1a78", buff=1.25,
         pants="#141418", shorts=True, shoes='shoe_white', royal=True,
         neon="#ffc21a", gun='rifle', grip=(0.05, 0.2, 0.62)),
]


# ---------------------------------------------------------------- preview stage
def preview(scene, chars_n, spacing):
    pc = bpy.data.collections.new("_Preview")
    scene.collection.children.link(pc)
    width = chars_n * spacing + 1.5
    me = bpy.data.meshes.new("PreviewGround")
    bm = bmesh.new(); bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=0.5)
    bmesh.ops.scale(bm, vec=(width, 4.0, 1), verts=bm.verts); bm.to_mesh(me); bm.free()
    ground = bpy.data.objects.new("PreviewGround", me); pc.objects.link(ground)
    me.materials.append(mat("Preview_Asphalt", "#17171c", rough=0.85))

    def light(name, kind, loc, col, energy, size=0.5, rot=(0, 0, 0)):
        ld = bpy.data.lights.new(name, kind); ld.energy = energy; ld.color = lin(col)
        if kind in ('POINT', 'SPOT'):
            ld.shadow_soft_size = size
        if kind == 'AREA':
            ld.size = size
        ob = bpy.data.objects.new(name, ld); pc.objects.link(ob)
        ob.location = loc; ob.rotation_euler = rot
        return ob

    light("Prev_Moon", 'SUN', (0, 0, 10), "#8fa6ff", 1.2, rot=(0.5, 0.2, 0.3))
    for i, x in enumerate((-width * 0.33, 0, width * 0.33)):
        light(f"Prev_Lamp_{i}", 'POINT', (x, -1.2, 3.0), "#ff9a3c", 450, 0.3)
    light("Prev_Neon_Pink", 'AREA', (-width * 0.4, 2.0, 2.0), "#ff2fb4", 300, 2.0, (-1.1, 0, 0))
    light("Prev_Neon_Cyan", 'AREA', (width * 0.4, 2.0, 2.0), "#24d8ff", 300, 2.0, (-1.1, 0, 0))
    light("Prev_Fill", 'AREA', (0, 5.0, 3.0), "#d8d8ff", 900, 8.0, (-1.0, 0, 0))

    cd = bpy.data.cameras.new("Cam_TopDown"); cd.type = 'ORTHO'; cd.ortho_scale = width * 0.92
    top = bpy.data.objects.new("Cam_TopDown", cd); pc.objects.link(top)
    top.location = (0, 0, 12)
    # front view looks from +Y, so the row appears mirrored (Arya on the right)
    cd2 = bpy.data.cameras.new("Cam_Front"); cd2.type = 'ORTHO'; cd2.ortho_scale = width * 0.95
    front = bpy.data.objects.new("Cam_Front", cd2); pc.objects.link(front)
    front.location = (0, 10.0, 3.0)
    front.rotation_euler = ((Vector((0, 0, 0.75)) - front.location).to_track_quat('-Z', 'Y').to_euler())
    return top, front


def clear():
    for cname in ("Characters", "_Preview"):
        c = bpy.data.collections.get(cname)
        if not c:
            continue
        stack = [c]
        allc = []
        while stack:
            x = stack.pop(); allc.append(x); stack.extend(x.children)
        for x in allc:
            for ob in list(x.objects):
                bpy.data.objects.remove(ob, do_unlink=True)
        for x in reversed(allc):
            bpy.data.collections.remove(x)
    for name in ("Cube", "Light", "Camera"):  # Blender's default startup objects
        ob = bpy.data.objects.get(name)
        if ob:
            bpy.data.objects.remove(ob, do_unlink=True)
    for coll in (bpy.data.meshes, bpy.data.lights, bpy.data.cameras):
        for d in list(coll):
            if d.users == 0:
                coll.remove(d)


def main():
    scene = bpy.context.scene
    clear()
    shared_mats()
    chars = bpy.data.collections.new("Characters")
    scene.collection.children.link(chars)
    spacing = 1.35
    n = len(CHARS)
    for i, cfg in enumerate(CHARS):
        build(cfg, ((i - (n - 1) / 2) * spacing, 0, 0), chars)
    top, front = preview(scene, n, spacing)
    w = scene.world or bpy.data.worlds.new("World")
    scene.world = w
    try:
        w.use_nodes = True
    except Exception:
        pass
    bg = w.node_tree.nodes.get("Background")
    if bg:
        bg.inputs[0].default_value = (*lin("#0b0d16"), 1)
        bg.inputs[1].default_value = 0.4
    scene.camera = top
    scene.view_settings.view_transform = 'AgX' if 'AgX' in [i.identifier for i in scene.view_settings.bl_rna.properties['view_transform'].enum_items] else 'Filmic'
    return {"characters": [c['name'] for c in CHARS], "objects": len(chars.all_objects)}


def rebuild_one(name):
    """Rebuild a single character in place, leaving the others untouched."""
    global REUSE_MATS
    REUSE_MATS = True
    shared_mats()
    chars = bpy.data.collections["Characters"]
    old = bpy.data.objects[name]
    origin = old.location.copy()
    c = bpy.data.collections[name]
    for ob in list(c.objects):
        bpy.data.objects.remove(ob, do_unlink=True)
    bpy.data.collections.remove(c)
    for d in list(bpy.data.meshes):
        if d.users == 0:
            bpy.data.meshes.remove(d)
    cfg = next(c for c in CHARS if c['name'] == name)
    build(cfg, origin, chars)
    return {"rebuilt": name, "objects": len(bpy.data.collections[name].all_objects)}


if __name__ != "gg_partial":
    RESULT = main()
