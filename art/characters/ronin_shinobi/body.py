"""T-048: the Ronin's body, the layer-0 mesh that the garments are fitted to.

The body is mostly hidden under the clothes. It is a collision and driver mesh, so its job is
clean deformation and correct volumes. Hands, the eye band and a little forearm show, and the
hands get real fingers here. The mesh is grown with Blender's Skin modifier from a joint graph,
as T-046 did, with a ring every 2.5 cm, and heat-weighted to the skeleton in rig.py.
"""
import bpy
from mathutils import Vector

from rig import FINGERS, SIDES, arm_axes

RING_SPACING = 0.025
# Skin radii (first, second) for the flat palm. Which local axis is wide depends on the Skin
# modifier's frame; these were checked against renders so the knuckle line runs across the palm.
PALM_WRIST = (0.03, 0.02)
PALM_MID = (0.042, 0.015)
PALM_KNUCKLES = (0.043, 0.013)


class Graph:
    def __init__(self):
        self.nodes, self.edges = [], []

    def node(self, p, r):
        self.nodes.append((Vector(p), r))
        return len(self.nodes) - 1

    def nearest(self, p):
        return min(range(len(self.nodes)), key=lambda i: (self.nodes[i][0] - Vector(p)).length)

    def chain(self, points, start=None):
        """Nodes along a polyline of (position, (side radius, front radius)); the first point is
        skipped when `start` is given (it is that node)."""
        prev = start
        for (a, ra), (b, rb) in zip(points, points[1:]):
            a, b = Vector(a), Vector(b)
            steps = max(1, round((b - a).length / RING_SPACING))
            for k in range(0 if prev is None else 1, steps + 1):
                t = k / steps
                i = self.node(a.lerp(b, t), (ra[0] + (rb[0] - ra[0]) * t, ra[1] + (rb[1] - ra[1]) * t))
                if prev is not None:
                    self.edges.append((prev, i))
                prev = i
        return prev


def graph(j):
    g = Graph()
    pelvis, top = (0, 0, 0.9), (0, -0.005, 1.44)
    torso = [(pelvis, (0.135, 0.098)), ((0, 0, 0.98), (0.135, 0.096)), ((0, 0, 1.07), (0.122, 0.088)),
             ((0, 0, 1.17), (0.135, 0.096)), ((0, 0, 1.28), (0.155, 0.104)), ((0, -0.005, 1.37), (0.15, 0.096)),
             (top, (0.085, 0.07))]
    chest = g.chain(torso)
    g.chain([(top, (0.085, 0.07)), ((0, -0.005, 1.48), (0.054, 0.054)), ((0, -0.01, 1.54), (0.05, 0.05)),
             ((0, -0.015, 1.59), (0.073, 0.083)), ((0, -0.02, 1.67), (0.083, 0.098)),
             ((0, -0.012, 1.745), (0.068, 0.082)), ((0, -0.008, 1.778), (0.02, 0.02))], chest)
    for s, x in SIDES:
        sh, el, fm, wr, pm = (j[k + s] for k in ("shoulder_", "elbow_", "forearm_mid_", "wrist_", "palm_"))
        along, _palm_normal = arm_axes(x)
        knuckles = wr + along * 0.08
        g.chain([(top, (0.085, 0.07)), ((x * 0.1, -0.005, 1.425), (0.068, 0.064)), (tuple(sh), (0.06, 0.06)),
                 (tuple(sh.lerp(el, 0.5)), (0.048, 0.048)), (tuple(el), (0.041, 0.041)), (tuple(fm), (0.039, 0.036)),
                 (tuple(wr), PALM_WRIST), (tuple(pm), PALM_MID), (tuple(knuckles), PALM_KNUCKLES)], chest)
        knuckle_node = g.nearest(knuckles)
        for name in FINGERS:
            n = name.lower()
            radius = 0.0085 if name != "Pinky" else 0.0075
            g.chain([(tuple(knuckles), (radius, radius))] + [(tuple(j[f"{n}{k}_{s}"]), (radius * (1 - 0.08 * k),) * 2)
                                                               for k in range(4)], knuckle_node)
        g.chain([(tuple(pm), (0.014, 0.014))] + [(tuple(j[f"thumb{k}_{s}"]), ((0.0125 - 0.0012 * k),) * 2)
                                                  for k in range(4)], g.nearest(wr + along * 0.025))
        hp, kn, an, ball, toe = (j[k + s] for k in ("hip_", "knee_", "ankle_", "ball_", "toe_"))
        g.chain([(pelvis, (0.135, 0.098)), (tuple(hp), (0.086, 0.088)), (tuple(hp.lerp(kn, 0.5)), (0.068, 0.07)),
                 (tuple(kn), (0.053, 0.053)), (tuple(kn.lerp(an, 0.4)), (0.05, 0.053)), (tuple(an), (0.036, 0.036)),
                 (tuple(ball), (0.044, 0.024)), (tuple(toe), (0.039, 0.019))], 0)
        g.chain([(tuple(an), (0.034, 0.034)), (tuple(an + Vector((0, 0.05, -0.055))), (0.031, 0.029))], g.nearest(an))
    return g


def build_body(j):
    g = graph(j)
    mesh = bpy.data.meshes.new("RoninBody")
    mesh.from_pydata([tuple(p) for p, _r in g.nodes], g.edges, [])
    body = bpy.data.objects.new("RoninBody", mesh)
    bpy.context.collection.objects.link(body)
    skin = body.modifiers.new("Skin", "SKIN")
    skin.use_smooth_shade = True
    for i, (_p, r) in enumerate(g.nodes):
        mesh.skin_vertices[0].data[i].radius = r
    mesh.skin_vertices[0].data[0].use_root = True
    body.modifiers.new("Smooth", "SUBSURF").levels = 1
    bpy.context.view_layer.objects.active = body
    for m in list(body.modifiers):
        bpy.ops.object.modifier_apply(modifier=m.name)
    return body


def skin_to(body, rig, scale=10.0):
    """Heat weights, solved on copies scaled up 10x (Blender's heat solver fails on small, detailed
    geometry such as fingers at real size) and copied back by vertex index. Any vertex the solver
    still misses gets its nearest deform bone."""
    scene = bpy.context.scene.collection
    body_c = body.copy()
    body_c.data = body.data.copy()
    rig_c = rig.copy()
    rig_c.data = rig.data.copy()
    for obj in (body_c, rig_c):
        scene.objects.link(obj)
        obj.scale = (scale,) * 3
    bpy.ops.object.select_all(action="DESELECT")
    body_c.select_set(True)
    rig_c.select_set(True)
    bpy.context.view_layer.objects.active = rig_c
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    bpy.ops.object.parent_set(type="ARMATURE_AUTO")
    names = {g.index: g.name for g in body_c.vertex_groups}
    groups = {}
    for v in body_c.data.vertices:
        for g in v.groups:
            if g.weight > 0:
                name = names[g.group]
                if name not in groups:
                    groups[name] = body.vertex_groups.get(name) or body.vertex_groups.new(name=name)
                groups[name].add([v.index], g.weight, "REPLACE")
    for obj in (body_c, rig_c):
        data = obj.data
        bpy.data.objects.remove(obj, do_unlink=True)
        (bpy.data.meshes if isinstance(data, bpy.types.Mesh) else bpy.data.armatures).remove(data)
    for bone in rig.data.bones:
        if bone.use_deform and bone.name not in body.vertex_groups:
            body.vertex_groups.new(name=bone.name)
    body.parent = rig
    body.modifiers.new("Armature", "ARMATURE").object = rig
    deform = [b for b in rig.data.bones if b.use_deform]
    missing = [v.index for v in body.data.vertices if not any(g.weight > 0 for g in v.groups)]
    for i in missing:
        p = body.data.vertices[i].co
        best = min(deform, key=lambda b: _seg_dist(p, b.head_local, b.tail_local))
        body.vertex_groups[best.name].add([i], 1.0, "REPLACE")
    return len(missing)


def _seg_dist(p, a, b):
    d = b - a
    t = max(0.0, min(1.0, (p - a).dot(d) / max(1e-9, d.length_squared)))
    return (p - (a + d * t)).length


def hand_pose(rig, s, curls):
    """Curl each finger chain: curls maps finger name -> degrees per joint (all three bones)."""
    for finger, degrees in curls.items():
        for k in (1, 2, 3):
            pb = rig.pose.bones[f"{finger}{k}_{s}"]
            axis = pb.matrix.to_3x3() @ Vector((1, 0, 0))
            _turn(pb, axis, degrees)


def _turn(pb, axis, degrees):
    import math
    from mathutils import Matrix
    m = pb.matrix.copy()
    head = m.translation.copy()
    r = Matrix.Rotation(math.radians(degrees), 4, axis.normalized())
    pb.matrix = Matrix.Translation(head) @ r @ Matrix.Translation(-head) @ m
    bpy.context.view_layer.update()


def palm_normal(s):
    return arm_axes(-1.0 if s == "L" else 1.0)[1]

def expose_hands(body, joints):
    """Keep the full driver available for fitting. Only the exposed hands enter the portrait."""
    import bmesh
    hands = body.copy()
    hands.data = body.data.copy()
    hands.name = "Hands"
    bpy.context.collection.objects.link(hands)
    bm = bmesh.new()
    bm.from_mesh(hands.data)
    def exposed(p):
        side = "L" if p.x < 0 else "R"
        delta = p - joints["wrist_" + side]
        return delta.length < .24 and delta.dot(arm_axes(-1 if side == "L" else 1)[0]) > -.014
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not exposed(v.co)], context="VERTS")
    bm.to_mesh(hands.data)
    bm.free()
    body.hide_render = True
    body.hide_set(True)
