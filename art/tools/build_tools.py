"""T-094: procedural ninja tool models (ninjato, jian, kunai, shuriken, giant shuriken).

    blender --background --factory-startup --python art/tools/build_tools.py

Builds every tool at the origin, exports one GLB per tool to game/actors/tools/model/, then
renders flat toon previews (the same toon pass as the Ronin previews) to art/tools/previews/.

Conventions (shared by every tool, so rigging can treat them the same way):
- Blender Z-up. Blades point along +Z, which is +Y in Godot after glTF export.
- The origin is where the hand closes: the top of the handle, just under the guard.
- The flat of each blade faces -Y (the Blender front view), the cutting edge points +X.
- Shuriken lie flat in the XY plane with their centre at the origin.
- Sockets are empties parented to the tool, exported as Node3D children:
  Grip (hand), Tip (point, for trails and hit probes), Wire (where the wire ties on).
"""

import math
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector

HERE = Path(__file__).resolve().parent
# Every tool is modelled at real-world size, then scaled up uniformly so blades, guards and wraps
# stay readable at the game's 640x360 pixel resolution.
TOOL_SCALE = 1.15
ROOT = HERE.parent.parent
GAME_MODELS = ROOT / "game" / "actors" / "tools" / "model"
PREVIEWS = HERE / "previews"
sys.path.insert(0, str(ROOT / "art" / "characters" / "ronin_shinobi"))

# Linear base colours. Metals stay matte-ish so the game's light bands read cleanly.
PALETTE = {
    "blade_blued": ((0.055, 0.065, 0.085), 0.9, 0.35),  # ninjato: blackened, blue sheen
    "steel": ((0.30, 0.31, 0.33), 0.9, 0.3),
    "steel_dark": ((0.11, 0.115, 0.125), 0.85, 0.4),
    "edge": ((0.72, 0.74, 0.78), 1.0, 0.18),  # honed bevel, the bright line on every blade
    "iron_black": ((0.025, 0.025, 0.03), 0.7, 0.5),
    "bronze": ((0.42, 0.25, 0.085), 0.9, 0.35),
    "cord_black": ((0.018, 0.018, 0.022), 0.0, 0.8),
    "same_grey": ((0.16, 0.16, 0.17), 0.0, 0.7),  # rayskin under the ninjato wrap
    "cord_brown": ((0.10, 0.045, 0.02), 0.0, 0.8),
    "wood_dark": ((0.035, 0.02, 0.012), 0.0, 0.7),
    "cloth_wrap": ((0.05, 0.055, 0.08), 0.0, 0.85),  # kunai grip wrap, indigo
    # T-095: carry gear.
    "leather": ((0.22, 0.12, 0.055), 0.0, 0.75),  # mid tan, so the gear reads against the dark robe
    "lacquer": ((0.05, 0.012, 0.01), 0.0, 0.35),  # ninjato saya: oxblood, matches the madder pennon
    "horn": ((0.02, 0.018, 0.016), 0.0, 0.4),
}


# ---------------------------------------------------------------------------------- helpers


def material(name):
    mat = bpy.data.materials.get(name)
    if mat:
        return mat
    color, metallic, rough = PALETTE[name]
    mat = bpy.data.materials.new(name)
    mat.diffuse_color = (*color, 1.0)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = rough
    return mat


def mesh_object(name, mats):
    mesh = bpy.data.meshes.new(name)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    for m in mats:
        mesh.materials.append(material(m))
    return obj


def loft(name, rings, edge_mats, mats, cap_start=True, cap_end=True, closed=False):
    """Skin a list of equal-length rings (lists of 3D points) into one mesh.

    edge_mats[i] is the material slot for the side faces between ring point i and i+1.
    A ring whose points all coincide collapses to a single vertex (a sharp tip).
    closed=True also joins the last ring to the first (a torus-like loop, no caps).
    """
    obj = mesh_object(name, mats)
    bm = bmesh.new()
    vrings = []
    for ring in rings:
        first = Vector(ring[0])
        if all((Vector(p) - first).length < 1e-7 for p in ring):
            v = bm.verts.new(first)
            vrings.append([v] * len(ring))
        else:
            vrings.append([bm.verts.new(p) for p in ring])
    n = len(rings[0])
    pairs = list(zip(vrings, vrings[1:]))
    if closed:
        pairs.append((vrings[-1], vrings[0]))
    for a, b in pairs:
        for i in range(n):
            j = (i + 1) % n
            quad = [a[i], a[j], b[j], b[i]]
            unique = list(dict.fromkeys(quad))
            if len(unique) < 3:
                continue
            try:
                f = bm.faces.new(unique)
            except ValueError:
                continue
            f.material_index = edge_mats[i]
    for ring, use, flip in ((vrings[0], cap_start and not closed, True), (vrings[-1], cap_end and not closed, False)):
        if use and len(set(ring)) > 2:
            f = bm.faces.new(list(reversed(ring)) if flip else ring)
            f.material_index = edge_mats[0]
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(obj.data)
    bm.free()
    return obj


def ellipse(rx, ry, z, n=16, phase=0.0):
    return [(rx * math.cos(phase + 2 * math.pi * i / n), ry * math.sin(phase + 2 * math.pi * i / n), z) for i in range(n)]


def round_rect(hx, hy, r, z, n_corner=4):
    pts = []
    for cx, cy, a0 in ((hx - r, hy - r, 0), (-hx + r, hy - r, 90), (-hx + r, -hy + r, 180), (hx - r, -hy + r, 270)):
        for k in range(n_corner + 1):
            a = math.radians(a0 + 90 * k / n_corner)
            pts.append((cx + r * math.cos(a), cy + r * math.sin(a), z))
    return pts


def revolve(name, profile, mat, n=20, sx=1.0, sy=1.0):
    """Lathe a (radius, z) profile around Z, squashed by sx, sy for oval sections."""
    rings = [ellipse(r * sx, r * sy, z, n) if r > 1e-6 else [(0, 0, z)] * n for r, z in profile]
    return loft(name, rings, [0] * n, [mat])


def wrap_band(name, rx, ry, zc, tilt, mat, width=0.0055, lift=0.0016, n=24):
    """One turn of cord around an oval handle, tilted so the front view shows a diagonal."""
    rings = []
    for k in range(n):
        a = 2 * math.pi * k / n
        c, s = math.cos(a), math.sin(a)
        z = zc + math.tan(tilt) * rx * c
        ring = []
        for dr, dz in ((-0.0004, -width / 2), (lift, -width / 2), (lift, width / 2), (-0.0004, width / 2)):
            ring.append(((rx + dr) * c, (ry + dr) * s, z + dz))
        rings.append(ring)
    return loft(name, rings, [0, 0, 0, 0], [mat], closed=True)


def torus(name, major, minor, mat, center=(0, 0, 0), plane="XZ", n_major=24, n_minor=8):
    rings = []
    for k in range(n_major):
        u = 2 * math.pi * k / n_major
        ring = []
        for j in range(n_minor):
            v = 2 * math.pi * j / n_minor
            r = major + minor * math.cos(v)
            a, b, h = r * math.cos(u), r * math.sin(u), minor * math.sin(v)
            if plane == "XZ":  # ring hole seen from the front
                p = (a, h, b)
            else:  # XY: lies flat
                p = (a, b, h)
            ring.append((p[0] + center[0], p[1] + center[1], p[2] + center[2]))
        rings.append(ring)
    return loft(name, rings, [0] * n_minor, [mat], closed=True)


def finish(name, parts, sockets, smooth_angle=38):
    """Join parts into one object, auto-smooth by angle, and parent socket empties."""
    bpy.ops.object.select_all(action="DESELECT")
    for p in parts:
        p.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    if len(parts) > 1:
        bpy.ops.object.join()
    obj = bpy.context.view_layer.objects.active
    obj.name = obj.data.name = name
    mesh = obj.data
    for poly in mesh.polygons:
        poly.use_smooth = True
    mesh.set_sharp_from_angle(angle=math.radians(smooth_angle))
    # Join keeps duplicate slots per part; merge slots that share a material.
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.object.mode_set(mode="OBJECT")
    _dedupe_slots(obj)
    for sname, value in sockets.items():
        # A socket is a location, or (location, XYZ euler in radians) for a seated tool.
        loc, rot = (value if isinstance(value[0], (tuple, list)) else (value, (0.0, 0.0, 0.0)))
        empty = bpy.data.objects.new(sname, None)
        empty.empty_display_type = "PLAIN_AXES"
        empty.empty_display_size = 0.02
        empty.location = loc
        empty.rotation_euler = rot
        bpy.context.scene.collection.objects.link(empty)
        empty.parent = obj
    return obj


def _dedupe_slots(obj):
    mesh = obj.data
    unique, remap = [], {}
    for i, m in enumerate(mesh.materials):
        if m not in unique:
            unique.append(m)
        remap[i] = unique.index(m)
    idx = [remap[p.material_index] for p in mesh.polygons]
    mesh.materials.clear()
    for m in unique:
        mesh.materials.append(m)
    for p, i in zip(mesh.polygons, idx):
        p.material_index = i


# ---------------------------------------------------------------------------------- blades


def single_edge_section(w, t, z, spine_x=None, edge_x=None, shinogi=0.62):
    """Ninjato section: flat spine at -X, bevel to a cutting edge at +X.
    Edge slots: 0 flat, 1 bevel, 2 bevel, 3 flat, 4 spine."""
    left = -w / 2 if spine_x is None else spine_x
    right = w / 2 if edge_x is None else edge_x
    s = left + (right - left) * shinogi
    return [(left, -t / 2, z), (s, -t / 2, z), (right, 0, z), (s, t / 2, z), (left, t / 2, z)]


SINGLE_EDGE_MATS = [0, 1, 1, 0, 0]


def double_edge_section(w, t, z, bevel=0.3):
    """Jian/kunai section: centre ridge, flats, bright bevels to both edges.
    Edge slots: 0 bevel, 1 flat, 2 flat, 3 bevel, 4 bevel, 5 flat, 6 flat, 7 bevel."""
    h = w / 2
    b = h * (1 - bevel)
    a = t * 0.22
    return [(-h, 0, z), (-b, -a, z), (0, -t / 2, z), (b, -a, z), (h, 0, z), (b, a, z), (0, t / 2, z), (-b, a, z)]


DOUBLE_EDGE_MATS = [1, 0, 0, 1, 1, 0, 0, 1]


def ninjato():
    blade_len, w, t = 0.56, 0.034, 0.0075
    base = 0.008  # top of the tsuba
    tip = 0.05  # angled chisel tip, point on the spine line
    rings = []
    for k in range(13):
        z = base + (blade_len - tip) * k / 12
        rings.append(single_edge_section(w, t * (1 - 0.15 * k / 12), z))
    for k in range(1, 7):
        f = k / 6
        z = base + blade_len - tip + tip * f
        right = (w / 2) * (1 - f) + (-w / 2 + 0.002) * f
        rings.append(single_edge_section(w, t * 0.85 * (1 - 0.7 * f), z, edge_x=right))
    rings[-1] = [(-w / 2, 0, base + blade_len)] * 5
    blade = loft("ninjato_blade", rings, SINGLE_EDGE_MATS, ["blade_blued", "edge"])

    habaki = loft(
        "habaki",
        [single_edge_section(w + 0.006, t + 0.005, z) for z in (base, base + 0.028)],
        SINGLE_EDGE_MATS,
        ["iron_black", "iron_black"],
    )
    tsuba = loft("tsuba", [round_rect(0.039, 0.039, 0.007, z, 3) for z in (0.0, base)], [0] * 16, ["iron_black"])
    # Handle: oval core, metal collar (fuchi) and cap (kashira), crossing cord (tsuka-ito).
    handle_len, rx, ry = 0.26, 0.0155, 0.0115
    core = revolve("tsuka", [(0.0, -handle_len), (1.0, -handle_len), (1.0, 0.0), (0.0, 0.0)], "same_grey", n=20, sx=rx, sy=ry)
    fuchi = revolve("fuchi", [(0, -0.014), (1.07, -0.014), (1.07, -0.001), (1.0, 0.0), (0, 0.0)], "iron_black", n=20, sx=rx, sy=ry)
    kashira = revolve(
        "kashira",
        [(0, -handle_len - 0.012), (0.85, -handle_len - 0.011), (1.08, -handle_len - 0.006), (1.08, -handle_len + 0.004), (0, -handle_len + 0.004)],
        "iron_black", n=20, sx=rx, sy=ry,
    )
    bands = []
    z, step, tilt = -0.026, 0.0215, math.radians(24)
    while z > -handle_len + 0.012:
        for sign in (1, -1):
            bands.append(wrap_band("ito", rx, ry, z, sign * tilt, "cord_black"))
        z -= step
    obj = finish(
        "Ninjato",
        [blade, habaki, tsuba, core, fuchi, kashira, *bands],
        {"Grip": (0, 0, -0.06), "Tip": (-w / 2, 0, base + blade_len), "Pommel": (0, 0, -handle_len - 0.012)},
    )
    return obj


def jian():
    blade_len, t = 0.70, 0.0068
    guard_h = 0.026
    tip = 0.055

    def width(f):  # f: 0 at the guard, 1 where the tip starts
        return 0.035 * (1 - f) + 0.027 * f

    rings = []
    body = blade_len - tip
    for k in range(15):
        f = k / 14
        rings.append(double_edge_section(width(f), t * (1 - 0.25 * f), guard_h + body * f))
    for k in range(1, 7):
        f = k / 6
        shape = math.sqrt(1 - f * f) if f < 1 else 0  # rounded point, the classic jian tip
        w = width(1) * (0.12 + 0.88 * shape) if k < 6 else 0
        rings.append(double_edge_section(max(w, 1e-5), t * 0.75 * (1 - 0.75 * f), guard_h + body + tip * f))
    rings[-1] = [(0, 0, guard_h + blade_len)] * 8
    blade = loft("jian_blade", rings, DOUBLE_EDGE_MATS, ["steel", "edge"])

    # Guard: a thick bronze lozenge whose wings sweep up toward the blade.
    gr = []
    for k in range(7):
        f = k / 6
        z = guard_h * f
        bulge = math.sin(math.pi * f)
        hx, hy = 0.04 + 0.008 * bulge, 0.009 + 0.006 * bulge
        ring = []
        n = 24
        for i in range(n):
            a = 2 * math.pi * i / n
            c, s = math.cos(a), math.sin(a)
            x = hx * c
            y = hy * s * (1 - 0.6 * abs(c) ** 2)  # thins toward the wing tips
            ring.append((x, y, z * (1 - 0.55 * abs(c) ** 2) + 0.016 * abs(c) ** 3))  # wings sweep up
        gr.append(ring)
    guard = loft("jian_guard", gr, [0] * 24, ["bronze"])
    bead = revolve("guard_bead", [(0, guard_h - 0.002), (0.008, guard_h + 0.0005), (0.006, guard_h + 0.004), (0, guard_h + 0.004)], "bronze", n=12, sx=1.6, sy=1.0)

    handle_len, rx, ry = 0.19, 0.0135, 0.0112
    core = revolve(
        "jian_grip",
        [(0, -handle_len), (0.95, -handle_len), (1.0, -handle_len * 0.7), (0.92, -handle_len * 0.45), (1.0, -handle_len * 0.15), (1.02, 0), (0, 0)],
        "wood_dark", n=18, sx=rx, sy=ry,
    )
    bands = []
    z = -0.01
    while z > -handle_len + 0.008:
        bands.append(wrap_band("jian_cord", rx * 0.98, ry * 0.98, z, math.radians(9), "cord_brown", width=0.0048, lift=0.0014))
        z -= 0.0062
    pommel = revolve(
        "jian_pommel",
        [
            (0, -handle_len - 0.002), (0.012, -handle_len - 0.002), (0.011, -handle_len - 0.008),
            (0.019, -handle_len - 0.016), (0.022, -handle_len - 0.026), (0.019, -handle_len - 0.035),
            (0.010, -handle_len - 0.041), (0.006, -handle_len - 0.046), (0.0045, -handle_len - 0.051), (0, -handle_len - 0.053),
        ],
        "bronze", n=18, sx=1.0, sy=0.72,
    )
    return finish(
        "Jian",
        [blade, guard, bead, core, *bands, pommel],
        {"Grip": (0, 0, -0.05), "Tip": (0, 0, guard_h + blade_len), "Pommel": (0, 0, -handle_len - 0.053)},
    )


def kunai():
    blade_len, t = 0.19, 0.0085
    rings = []
    n = 16
    for k in range(n + 1):
        f = k / n
        z = blade_len * f
        # Leaf: narrow neck, widest a third of the way up, long straight taper to the point.
        if f < 0.3:
            w = 0.02 + 0.03 * math.sin(f / 0.3 * math.pi / 2)
        else:
            w = 0.05 * (1 - (f - 0.3) / 0.7) ** 0.92
        rings.append(double_edge_section(max(w, 1e-5), t * (1 - 0.6 * f) + 0.002, z, bevel=0.42))
    rings[-1] = [(0, 0, blade_len)] * 8
    blade = loft("kunai_blade", rings, DOUBLE_EDGE_MATS, ["steel_dark", "edge"])

    handle_len = 0.105
    core = revolve("kunai_handle", [(0, -handle_len), (0.0072, -handle_len), (0.0085, -0.01), (0.011, 0.0), (0.0, 0.004)], "steel_dark", n=12, sx=1.0, sy=0.8)
    bands = []
    z = -0.008
    while z > -handle_len + 0.006:
        bands.append(wrap_band("kunai_wrap", 0.0086, 0.0071, z, math.radians(13), "cloth_wrap", width=0.009, lift=0.0018, n=16))
        z -= 0.0078
    ring_r, ring_t = 0.0185, 0.0042
    ring_z = -handle_len - ring_r - 0.003
    neck = revolve("kunai_neck", [(0, -handle_len - 0.006), (0.0055, -handle_len - 0.006), (0.0072, -handle_len + 0.001), (0, -handle_len + 0.001)], "steel_dark", n=12, sx=1.0, sy=0.8)
    ring = torus("kunai_ring", ring_r, ring_t, "steel_dark", center=(0, 0, ring_z), plane="XZ", n_major=28)
    return finish(
        "Kunai",
        [blade, core, *bands, neck, ring],
        {"Grip": (0, 0, -0.05), "Tip": (0, 0, blade_len), "Wire": (0, 0, ring_z - ring_r)},
    )


def star_radius(points, radius, valley, n, twist=0.0):
    """Sample a star outline in polar form: r(theta) for n evenly spaced angles.

    Each blade runs tip -> valley -> next tip as two quadratic Beziers. `valley` is the radius of
    the deepest point between blades; `twist` (0..1) slides the valley toward the next tip for a
    pinwheel (giant shuriken)."""
    seg = 2 * math.pi / points
    outline = []
    for b in range(points):
        a0 = b * seg
        tipa = Vector((radius * math.cos(a0), radius * math.sin(a0)))
        tipb = Vector((radius * math.cos(a0 + seg), radius * math.sin(a0 + seg)))
        va = a0 + seg * (0.5 + 0.4 * twist)
        v = Vector((valley * math.cos(va), valley * math.sin(va)))
        c1 = tipa.lerp(v, 0.55 + 0.25 * twist) * (0.78 - 0.18 * twist)
        c2 = v.lerp(tipb, 0.5) * (1.0 + 0.1 * twist)
        for k in range(40):
            s = k / 40
            outline.append((1 - s) ** 2 * tipa + 2 * (1 - s) * s * c1 + s * s * v)
        for k in range(40):
            s = k / 40
            outline.append((1 - s) ** 2 * v + 2 * (1 - s) * s * c2 + s * s * tipb)
    polar = sorted((math.atan2(p.y, p.x) % (2 * math.pi), p.length) for p in outline)
    polar = [(a - 2 * math.pi, r) for a, r in polar[-3:]] + polar + [(a + 2 * math.pi, r) for a, r in polar[:3]]
    out = []
    for i in range(n):
        th = 2 * math.pi * i / n
        for (a0, r0), (a1, r1) in zip(polar, polar[1:]):
            if a0 <= th <= a1:
                out.append(r0 + (r1 - r0) * ((th - a0) / max(a1 - a0, 1e-9)))
                break
    for b in range(points):  # make the tips exactly sharp
        out[b * n // points] = radius
    return out


def star_plate(name, points, radius, valley, thickness, hole, bevel, mats, twist=0.0, n=192):
    """Flat star with a centre hole. Rings run outward: hole wall, flat face, bevel, edge.
    Slot 0: flat face and hole; slot 1: the honed bevel."""
    r = star_radius(points, radius, valley, n, twist)
    h = thickness / 2
    obj = mesh_object(name, mats)
    bm = bmesh.new()

    def ring(radii, z):
        return [bm.verts.new((rr * math.cos(2 * math.pi * i / n), rr * math.sin(2 * math.pi * i / n), z)) for i, rr in enumerate(radii)]

    hole_top, hole_bot = ring([hole] * n, h), ring([hole] * n, -h)
    inset = [max(hole + 0.002, rr - bevel * (rr / radius) ** 0.5 - bevel * 0.35) for rr in r]
    flat_top, flat_bot = ring(inset, h), ring(inset, -h)
    edge = ring(r, 0.0)
    strips = [(hole_bot, hole_top, 0), (hole_top, flat_top, 0), (flat_top, edge, 1), (edge, flat_bot, 1), (flat_bot, hole_bot, 0)]
    for a, b, m in strips:
        for i in range(n):
            j = (i + 1) % n
            f = bm.faces.new((a[i], a[j], b[j], b[i]))
            f.material_index = m
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(obj.data)
    bm.free()
    return obj


def shuriken():
    radius = 0.068  # about 13.5 cm tip to tip: a touch over real size so it reads in pixels
    plate = star_plate("shuriken_plate", 4, radius, radius * 0.36, 0.0042, radius * 0.19, radius * 0.16, ["steel_dark", "edge"])
    return finish("Shuriken", [plate], {"Grip": (0, 0, 0), "Tip": (radius, 0, 0), "Wire": (radius * 0.19, 0, 0)}, smooth_angle=20)


def giant_shuriken(folded=False):
    """Fuma style: four broad ridged blades riveted to a ring hub, pinwheel-offset so the leading
    edge runs almost straight from the hub to the point.

    folded=True (T-095) swings the blades into two stacked pairs, one up and one down: the long,
    narrow shape carried on the back. The hub and sockets don't move."""
    radius = 0.56  # 112 cm tip to tip (T-108: larger, imposing silhouette)
    hole, hub_r = 0.042, 0.088
    blades = []
    fold_angles = (math.pi / 2 - 0.07, math.pi / 2 + 0.07, -math.pi / 2 - 0.07, -math.pi / 2 + 0.07)
    fold_lift = (0.013, -0.013, 0.013, -0.013)
    for b in range(4):
        a = fold_angles[b] if folded else b * math.pi / 2
        lift = fold_lift[b] if folded else 0.0
        u = Vector((math.cos(a), math.sin(a), 0))
        v = Vector((-math.sin(a), math.cos(a), 0))
        n = Vector((0, 0, 1))
        rings = []
        steps = 14
        for k in range(steps + 1):
            f = k / steps
            d = 0.055 + (radius - 0.055) * f
            w = 0.27 * (1 - f) ** 0.85 + 0.008 * (1 - f)
            t = 0.026 * (1 - f) + 0.005 * f
            shift = w * 0.28  # pinwheel: the blade leans toward its trailing side
            ring = []
            for x, y, _ in double_edge_section(max(w, 1e-5), t, 0, bevel=0.34):
                ring.append(tuple(u * d + v * (x + shift) + n * (y + lift)))
            rings.append(ring)
        rings[-1] = [tuple(u * radius + n * lift)] * 8
        blades.append(loft(f"fuma_blade{b}", rings, DOUBLE_EDGE_MATS, ["steel_dark", "edge"]))
    disc = []
    for r, z in ((hole, -0.013), (hub_r, -0.013), (hub_r, 0.013), (hole, 0.013)):
        disc.append(ellipse(r, r, z, 40))
    # Rings around Z with a closed profile: transpose to loft loops around the axis.
    loops = [[disc[p][i] for p in range(4)] for i in range(40)]
    hub_disc = loft("fuma_disc", loops, [0, 0, 0, 0], ["iron_black"], closed=True)
    hub = torus("fuma_hub", hole + 0.004, 0.0085, "iron_black", plane="XY", n_major=32, n_minor=10)
    rivets = []
    for k in range(4):
        a = math.pi / 4 + k * math.pi / 2
        cx, cy = 0.064 * math.cos(a), 0.064 * math.sin(a)
        rv = revolve(f"rivet{k}", [(0, -0.016), (0.008, -0.016), (0.008, 0.016), (0, 0.016)], "edge", n=10)
        rv.data.transform(Matrix.Translation((cx, cy, 0)))
        rivets.append(rv)
    return finish(
        "GiantShurikenFolded" if folded else "GiantShuriken",
        [*blades, hub_disc, hub, *rivets],
        {"Grip": (hole, 0, 0), "Tip": (radius, 0, 0), "Wire": (hub_r, 0, 0)},
        smooth_angle=20,
    )


# ---------------------------------------------------------------------------------- carry gear (T-095)
#
# Every holder is modelled around its tool at the tool's own scale. `Tool` (or `Tool0`, `Tool1`,
# ...) sockets give the tool's origin and rotation inside the holder, so the game drops the tool
# model onto the socket with no per-tool maths.


def jian_scabbard():
    """Dark wood, bronze throat, two bronze bands with strap lugs, bronze chape. Origin = the jian's."""
    top, bottom = 0.024, 0.75
    end = bottom - 0.03

    def radii(z):
        f = min(1.0, max(0.0, (z - top) / (end - top)))
        return 0.0255 * (1 - f) + 0.0195 * f, 0.0105 * (1 - f) + 0.0085 * f

    rings = []
    for k in range(13):
        z = top + (end - top) * k / 12
        rings.append(ellipse(*radii(z), z, 20))
    for k in range(1, 5):
        f = k / 4
        z = end + 0.03 * f
        sh = math.sqrt(max(0.0, 1 - f * f))
        rx, ry = radii(end)
        rings.append(ellipse(max(rx * sh, 1e-4), max(ry * sh, 1e-4), z, 20))
    parts = [loft("qiao", rings, [0] * 20, ["wood_dark"])]
    parts.append(revolve("qiao_throat", [(0, top - 0.002), (1.08, top - 0.002), (1.1, top + 0.04), (1.0, top + 0.044), (0, top + 0.044)],
                         "bronze", n=20, sx=0.0255, sy=0.0105))
    for zc in (0.2, 0.39):
        rx, ry = radii(zc)
        parts.append(revolve(f"qiao_band{zc}", [(0, zc - 0.012), (1.1, zc - 0.012), (1.1, zc + 0.012), (0, zc + 0.012)],
                             "bronze", n=20, sx=rx, sy=ry))
        parts.append(torus(f"qiao_lug{zc}", 0.009, 0.0022, "bronze", center=(-rx - 0.006, 0, zc), plane="XZ", n_major=12, n_minor=6))
    rx, ry = radii(end)
    parts.append(revolve("qiao_chape", [(0, bottom - 0.075), (1.1, bottom - 0.075), (1.06, bottom - 0.02), (0.6, bottom), (0, bottom + 0.003)],
                         "bronze", n=20, sx=rx, sy=ry))
    return finish("JianScabbard", parts, {"Tool": (0, 0, 0), "Strap": (0, 0, 0.3)})


def ninjato_saya():
    """Oxblood lacquer, horn mouth (koiguchi), iron end cap (kojiri), cord knob and a sageo wrap."""
    top, bottom = 0.006, 0.59
    body = loft("saya", [round_rect(0.0225, 0.0105, 0.009, top, 4), round_rect(0.0225, 0.0105, 0.009, bottom - 0.02, 4),
                         round_rect(0.02, 0.009, 0.008, bottom, 4)], [0] * 20, ["lacquer"])
    mouth = loft("koiguchi", [round_rect(0.024, 0.0118, 0.009, z, 4) for z in (top - 0.002, top + 0.03)], [0] * 20, ["horn"])
    cap = loft("kojiri", [round_rect(0.0235, 0.0115, 0.009, z, 4) for z in (bottom - 0.045, bottom + 0.003)], [0] * 20, ["iron_black"])
    knob = loft("kurikata", [round_rect(0.008, 0.006, 0.003, z, 2) for z in (0.09, 0.115)], [0] * 12, ["horn"])
    knob.data.transform(Matrix.Translation((-0.026, 0, 0)))
    cords = [wrap_band("sageo", 0.0235, 0.012, z, math.radians(sg * 20), "cord_brown", width=0.005, lift=0.002)
             for z, sg in ((0.125, 1), (0.125, -1), (0.145, 1))]
    return finish("NinjatoSaya", [body, mouth, cap, knob, *cords], {"Tool": (0, 0, 0), "Strap": (0, 0, 0.12)})


KUNAI_HOLSTER_X = (-0.047, 0.0, 0.047)
KUNAI_HOLSTER_FAN = (math.radians(-9), 0.0, math.radians(9))


def kunai_holster():
    """A leather panel worn on the outer thigh with three kunai point-down in sleeves.

    Holster space: +Z up the thigh (toward the hip), the panel's outer face is -Y and the leg is
    behind it (+Y). Two strap stubs curve back round the leg."""
    panel = loft("holster_panel", [round_rect(0.088, 0.005, 0.004, z, 2) for z in (-0.205, 0.018)], [0] * 20, ["leather"])
    panel.data.transform(Matrix.Translation((0, 0.004, 0)))
    parts = [panel]
    sockets = {}
    for i, (x, fan) in enumerate(zip(KUNAI_HOLSTER_X, KUNAI_HOLSTER_FAN)):
        rings = []
        for k in range(7):
            f = k / 6
            rings.append(ellipse(0.028 * (1 - f) + 0.007 * f, 0.0095 * (1 - 0.4 * f), 0.006 - 0.19 * f, 14))
        sleeve = loft(f"sleeve{i}", rings, [0] * 14, ["leather"])
        sleeve.data.transform(Matrix.Translation((x, -0.011, 0)) @ Matrix.Rotation(fan, 4, "Y"))
        parts.append(sleeve)
        rot = (Matrix.Rotation(fan, 4, "Y") @ Matrix.Rotation(math.pi, 4, "Y")).to_euler()  # point down, fanned
        sockets[f"Tool{i}"] = ((x, -0.011, 0.0), tuple(rot))
    for zc in (-0.03, -0.165):  # strap stubs wrapping back round the leg
        arc = []
        n = 16
        r = 0.098
        for k in range(n + 1):
            a = math.radians(-160 + 320 * k / n)
            arc.append([(r * dr * math.sin(a), r + 0.002 - r * dr * math.cos(a), zc + dz)
                        for dr, dz in ((1.0, -0.011), (1.06, -0.011), (1.06, 0.011), (1.0, 0.011))])
        parts.append(loft(f"strap{zc}", arc, [0, 0, 0, 0], ["leather"]))
    return finish("KunaiHolster", parts, sockets)


def shuriken_pouch():
    """A small leather box pouch for the belt with two stars standing in it. Pouch space: origin on
    the belt, the pouch sticks out toward -Y, +Z is up."""
    box = loft("pouch", [round_rect(0.072, 0.028, 0.012, z, 3) for z in (-0.065, 0.035)], [0] * 16, ["leather"])
    box.data.transform(Matrix.Translation((0, -0.03, 0)))
    flap = loft("flap", [round_rect(0.074, 0.004, 0.006, z, 2) for z in (0.0, 0.05)], [0] * 12, ["leather"])
    flap.data.transform(Matrix.Translation((0, 0.0, 0.03)) @ Matrix.Rotation(math.radians(-25), 4, "X"))
    loop = loft("belt_loop", [round_rect(0.03, 0.003, 0.002, z, 1) for z in (-0.03, 0.03)], [0] * 8, ["cord_brown"])
    loop.data.transform(Matrix.Translation((0, 0.006, 0)))
    sockets = {
        "Tool0": ((-0.026, -0.022, 0.04), (math.pi / 2, 0.0, 0.0)),
        "Tool1": ((0.03, -0.038, 0.032), (math.pi / 2, math.radians(30), 0.0)),
    }
    return finish("ShurikenPouch", [box, flap, loop], sockets)


# ---------------------------------------------------------------------------------- export


def export(obj, filename):
    GAME_MODELS.mkdir(parents=True, exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    for child in obj.children:
        child.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.export_scene.gltf(
        filepath=str(GAME_MODELS / filename),
        use_selection=True,
        export_apply=True,
        export_animations=False,
        export_extras=True,
    )


def upscale(obj, factor):
    """Bake a uniform scale into the mesh and move the sockets with it (no node scale in the GLB)."""
    obj.data.transform(Matrix.Scale(factor, 4))
    obj.data.update()
    for child in obj.children:
        child.location = child.location * factor
    bpy.context.view_layer.update()


def report(obj):
    corners = [obj.matrix_world @ Vector(c) for c in obj.bound_box]
    lo = Vector([min(c[i] for c in corners) for i in range(3)])
    hi = Vector([max(c[i] for c in corners) for i in range(3)])
    size = hi - lo
    print(f"T-094 {obj.name:14s} {len(obj.data.polygons):5d} faces  size x{size.x:.3f} y{size.y:.3f} z{size.z:.3f} m")


# ---------------------------------------------------------------------------------- previews


def _camera(scene, location, target, ortho):
    cam = bpy.data.objects.get("PreviewCam")
    if cam is None:
        cam = bpy.data.objects.new("PreviewCam", bpy.data.cameras.new("PreviewCam"))
        scene.collection.objects.link(cam)
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = ortho
    cam.location = location
    direction = Vector(target) - Vector(location)
    cam.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam


def _render(scene, path, res):
    scene.render.resolution_x, scene.render.resolution_y = res
    scene.render.filepath = str(path)
    bpy.ops.render.render(write_still=True)


def _scale_figure():
    """The game's Ronin model as a flat grey silhouette, for true scale."""
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=str(ROOT / "game" / "actors" / "player" / "model" / "shinobi_mage.glb"))
    new = [o for o in bpy.data.objects if o not in before]
    grey = material("same_grey")
    root = next(o for o in new if o.parent is None)
    for o in new:
        if o.type == "MESH":
            o.data.materials.clear()
            o.data.materials.append(grey)
            o.hide_render = False
    root.rotation_euler.z = math.pi  # face the camera
    return root, new


def previews(tools):
    import toon

    toon.OUTLINE = 0.0009
    scene = bpy.context.scene
    toon.apply(scene, list(tools.values()))
    scene.render.film_transparent = False
    bg = scene.world.node_tree.nodes["Background"]
    bg.inputs[0].default_value = (0.74, 0.72, 0.67, 1)
    bg.inputs[1].default_value = 1.0
    PREVIEWS.mkdir(parents=True, exist_ok=True)

    # 1. Line-up at true scale beside a 1.85 m figure: blades up, shuriken stood on edge.
    figure, figure_objs = _scale_figure()
    figure.location = (-0.75, 0.3, 0)
    layout = {"Ninjato": (0.0, 0.30), "Jian": (0.22, 0.25), "Kunai": (0.42, 0.18), "Shuriken": (0.60, 1.0), "GiantShuriken": (1.17, 1.0)}
    for name, (x, z) in layout.items():
        obj = tools[name]
        obj.location = (x, 0, z)
        if "Shuriken" in name:
            obj.rotation_euler = (math.pi / 2, 0, math.radians(8))
    _camera(scene, (0.34, -5, 1.0), (0.34, 0, 1.0), 2.7)
    _render(scene, PREVIEWS / "lineup_scale.png", (1500, 1500))

    # 2. One close 3/4 shot per tool.
    for o in figure_objs:
        bpy.data.objects.remove(o)
    for name, obj in tools.items():
        for other in tools.values():
            other.hide_render = other is not obj
        loc = obj.location.copy()
        corners = [obj.matrix_world @ Vector(c) for c in obj.bound_box]
        center = sum(corners, Vector()) / 8
        span = max((max(c[i] for c in corners) - min(c[i] for c in corners)) for i in range(3))
        flat = "Shuriken" in name
        view = Vector((0.55, -1.0, 0.35)) if not flat else Vector((0.25, -1.0, 0.55))
        _camera(scene, center + view.normalized() * 3, center, span * 1.15)
        _render(scene, PREVIEWS / f"{name.lower()}.png", (900, 900))
        obj.location = loc
    for other in tools.values():
        other.hide_render = False


def _socket_matrix(holder, name):
    sock = next(c for c in holder.children if c.name.split(".")[-1] == name)
    return holder.matrix_world @ sock.matrix_local


def carry_previews(tools, gear):
    """T-095: each holder with its tools seated on the sockets, for checking the fit."""
    import toon

    scene = bpy.context.scene
    toon.apply(scene, list(gear.values()))
    for t in tools.values():
        t.hide_render = True
    copies = []
    layout = {"JianScabbard": (-0.5, (("Jian", "Tool"),)), "NinjatoSaya": (-0.3, (("Ninjato", "Tool"),)),
              "KunaiHolster": (0.0, (("Kunai", "Tool0"), ("Kunai", "Tool1"), ("Kunai", "Tool2"))),
              "ShurikenPouch": (0.3, (("Shuriken", "Tool0"), ("Shuriken", "Tool1"))),
              "GiantShurikenFolded": (0.75, ())}
    for name, (x, seats) in layout.items():
        g = gear[name]
        g.hide_render = False
        g.rotation_euler = (0, 0, 0)
        g.location = (x, 0, 0.55 if name in ("KunaiHolster", "ShurikenPouch") else 0.15)
        if name == "GiantShurikenFolded":
            g.rotation_euler = (math.pi / 2, 0, 0)
            g.location = (x, 0, 0.6)
        bpy.context.view_layer.update()
        for tool_name, sock in seats:
            dup = tools[tool_name].copy()
            scene.collection.objects.link(dup)
            dup.matrix_world = _socket_matrix(g, sock)
            dup.hide_render = False
            copies.append((dup, g))
    _camera(scene, (0.15, -5, 0.6), (0.15, 0, 0.6), 1.9)
    _render(scene, PREVIEWS / "carry_gear.png", (1500, 1200))
    for name in ("KunaiHolster", "ShurikenPouch"):
        g = gear[name]
        for other in gear.values():
            other.hide_render = other is not g
        for dup, holder in copies:
            dup.hide_render = holder is not g
        corners = [g.matrix_world @ Vector(c) for c in g.bound_box]
        center = sum(corners, Vector()) / 8
        _camera(scene, center + Vector((0.6, -1.0, 0.35)).normalized() * 3, center, 0.42)
        _render(scene, PREVIEWS / f"{name.lower()}.png", (900, 900))


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    builders = {
        "ninjato.glb": ninjato,
        "jian.glb": jian,
        "kunai.glb": kunai,
        "shuriken.glb": shuriken,
        "giant_shuriken.glb": giant_shuriken,
        # T-095 carry gear.
        "giant_shuriken_folded.glb": lambda: giant_shuriken(folded=True),
        "jian_scabbard.glb": jian_scabbard,
        "ninjato_saya.glb": ninjato_saya,
        "kunai_holster.glb": kunai_holster,
        "shuriken_pouch.glb": shuriken_pouch,
    }
    tools = {}
    for filename, build in builders.items():
        # Blender names are unique per file, so build and export each tool before the next one
        # claims "Grip", "Tip" and "Wire"; then prefix the sockets to free the names.
        obj = build()
        upscale(obj, TOOL_SCALE)
        report(obj)
        export(obj, filename)
        for child in obj.children:
            child.name = f"{obj.name}.{child.name}"
        tools[obj.name] = obj
    if "--no-previews" not in sys.argv:
        gear = {k: tools.pop(k) for k in ("GiantShurikenFolded", "JianScabbard", "NinjatoSaya", "KunaiHolster", "ShurikenPouch")}
        for g in gear.values():
            g.hide_render = True
        previews(tools)
        carry_previews(tools, gear)


if __name__ == "__main__":
    main()
