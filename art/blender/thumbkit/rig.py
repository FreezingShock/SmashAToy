"""Poses the R15 blocky rig and the tool in its hands, from a named pose and grip.

A pose is data: angles for hips, chest and head (degrees), then where the hands and feet go.
Arms and legs are solved from those targets, so the hands always sit on the handle."""
import math

from mathutils import Matrix, Vector

Z = Vector((0, 0, 1))
MIRROR = Matrix(((-1, 0, 0), (0, 1, 0), (0, 0, 1)))


def B(v):
    """Roblox (x right, y up, -z front) -> Blender (-y front, z up)."""
    return Vector((-v[0], v[2], v[1]))


# joint pivots of the rest pose; limb pivots sit on the limb's own axis so boxes break cleanly
J = {"LowerTorso": Vector((0, 0, 2.0)), "UpperTorso": Vector((0, 0, 2.4)), "Head": Vector((0, 0, 3.8))}
PARENT = {"LowerTorso": None, "UpperTorso": "LowerTorso", "Head": "UpperTorso"}
for side, sx in (("Right", 1.0), ("Left", -1.0)):
    for name, parent, pivot in (("UpperArm", "UpperTorso", (1.5 * sx, 3.70)), ("LowerArm", side + "UpperArm", (1.5 * sx, 3.035)),
                                ("Hand", side + "LowerArm", (1.5 * sx, 2.275)), ("UpperLeg", "LowerTorso", (.5 * sx, 2.0)),
                                ("LowerLeg", side + "UpperLeg", (.5 * sx, 1.178)), ("Foot", side + "LowerLeg", (.5 * sx, .252))):
        J[side + name] = B((pivot[0], pivot[1], 0))
        PARENT[side + name] = parent


def yaw(deg):
    return Matrix.Rotation(math.radians(deg), 3, "Z")


def pitch(deg):
    """Positive leans forward."""
    return Matrix.Rotation(math.radians(deg), 3, "X")


def roll(deg):
    return Matrix.Rotation(math.radians(deg), 3, "Y")


def frame(axis, ref):
    a = axis.normalized()
    n = ref - a * ref.dot(a)
    if n.length < 1e-4:
        n = a.orthogonal()
    n.normalize()
    return Matrix((a, n, a.cross(n))).transposed()


class Poser:
    def __init__(self, at):
        self.R, self.P = {}, {}
        self.at = Vector(at)

    def root(self, R):
        self.R["LowerTorso"], self.P["LowerTorso"] = R, self.at

    def joint(self, name):
        p = PARENT[name]
        return self.P[p] + self.R[p] @ (J[name] - J[p])

    def turn(self, name, R):
        self.P[name], self.R[name] = self.joint(name), R

    def limb(self, side, kind, target, pole, slide=.55):
        """Two boxes reaching `target` (hand centre or ankle). The root joint may slide, as Roblox animations do.
        Returns how far short of the target it ended."""
        up, low, end = (side + n for n in (("UpperArm", "LowerArm", "Hand") if kind == "arm" else ("UpperLeg", "LowerLeg", "Foot")))
        a = J[low] - J[up]
        tip = B((0, 2.15, 0)) + Vector((J[end].x, J[end].y, 0)) if kind == "arm" else J[end]
        b = tip - J[low]
        l1, l2 = a.length, b.length
        S = self.joint(up)
        T = Vector(target)
        d = T - S
        excess = d.length - (l1 + l2 - .03)
        if excess > 0:
            S = S + d.normalized() * min(excess, slide)
            d = T - S
        D = max(min(d.length, l1 + l2 - .001), abs(l1 - l2) + .001)
        u = d.normalized()
        along = (l1 * l1 - l2 * l2 + D * D) / (2 * D)
        w = Vector(pole) - u * Vector(pole).dot(u)
        E = S + u * along + w.normalized() * math.sqrt(max(l1 * l1 - along * along, 0))
        H = S + u * D
        n = (E - S).cross(H - E)
        if n.length < 1e-4:
            n = u.orthogonal()
        rest_n = Vector((-1, 0, 0)) if kind == "arm" else Vector((1, 0, 0))
        self.P[up], self.R[up] = S, frame(E - S, n) @ frame(a, rest_n).transposed()
        self.P[low], self.R[low] = E, frame(H - E, n) @ frame(b, rest_n).transposed()
        self.P[end] = E + self.R[low] @ (J[end] - J[low])
        self.R[end] = self.R[low]
        return (H - T).length


def solve(pose, grip, parts):
    """The pose in its own space. Returns (poser, butt of the handle, direction to the tool's head, misses)."""
    P = Poser(pose["at"])
    P.root(yaw(pose["hips_yaw"]) @ pitch(pose["lean"] * .45))
    P.turn("UpperTorso", yaw(pose["chest_yaw"]) @ pitch(pose["lean"]) @ roll(pose.get("roll", 0)))
    h = pose["head"]
    P.turn("Head", yaw(h[0]) @ pitch(h[1]) @ roll(h[2]))
    ahead_of_chest, right = yaw(pose["chest_yaw"]) @ Vector((0, -1, 0)), yaw(pose["chest_yaw"]) @ Vector((-1, 0, 0))
    mid = (P.joint("RightUpperArm") + P.joint("LeftUpperArm")) / 2
    g = pose["hands"]
    butt = mid + ahead_of_chest * g[0] + right * g[1] + Z * g[2]
    way = Vector(pose["handle"]).normalized()
    miss = {}
    for side, hand in grip["hands"].items():
        if "along" in hand:  # a hand on the handle, this far up from the butt
            miss[side] = P.limb(side, "arm", butt + way * hand["along"], hand["elbow"])
        else:  # a free hand, placed from the shoulders
            f = pose.get(side.lower(), pose.get("free", [.6, -1.6, .2]))  # [ahead, to the right, up]
            elbow = pose.get(side.lower() + "_elbow", hand["elbow"])
            miss[side] = P.limb(side, "arm", mid + ahead_of_chest * f[0] + right * f[1] + Z * f[2], elbow)

    forward = yaw(pose["step_yaw"]) @ Vector((0, -1, 0))
    for side, reach, turn in (("Left", -pose["back_reach"], pose["back_turn"]), ("Right", pose["front_reach"], pose["step_yaw"])):
        hip = P.joint(side + "UpperLeg")
        ankle = Vector((hip.x + forward.x * reach, hip.y + forward.y * reach, .26))
        for _ in range(8):
            miss[side + "Leg"] = P.limb(side, "leg", ankle, forward + Vector((0, 0, .25)), slide=0)
            if side == "Right":
                P.R["RightFoot"] = yaw(turn)
                break
            low = "LeftLowerLeg"
            P.R["LeftFoot"] = yaw(turn) @ pitch(pose.get("heel_up", 5))
            P.P["LeftFoot"] = P.P[low] + P.R[low] @ (J["LeftFoot"] - J[low])
            lowest = min((P.P["LeftFoot"] + P.R["LeftFoot"] @ (v.co - J["LeftFoot"])).z for v in parts["LeftFoot"].data.vertices)
            ankle.z += -lowest * .9  # keep the back foot on the floor
    return P, butt, way, miss


def place(P, butt, way, mirror=False, turn=0.0, at=(0, 0)):
    """Mirrors, turns and moves a solved pose. Left and right swap under a mirror."""
    pivot = Vector((P.at.x, P.at.y, 0))
    T = yaw(turn)
    shift = Vector((at[0], at[1], 0))
    move = lambda p: shift + T @ ((MIRROR @ (p - pivot)) if mirror else (p - pivot))
    rot = lambda R: T @ (MIRROR @ R @ MIRROR) if mirror else T @ R
    swap = lambda n: n.replace("Left", "#").replace("Right", "Left").replace("#", "Right") if mirror else n
    out = Poser(shift)
    for name in J:
        out.P[swap(name)], out.R[swap(name)] = move(P.P[name]), rot(P.R[name])
    w = T @ (MIRROR @ way if mirror else way)
    return out, move(butt), w.normalized()


def apply(P, rig):
    import bpy
    for name in J:  # parents come first
        pb = rig.pose.bones[name]
        world = Matrix.Translation(P.P[name]) @ P.R[name].to_4x4() @ Matrix.Translation(-J[name])
        pb.matrix = world @ pb.bone.matrix_local
        bpy.context.view_layer.update()
    for name in ("LeftLowerArm", "RightLowerArm", "LeftLowerLeg", "RightLowerLeg"):
        rig.pose.bones[name].scale = (.975, 1, .975)  # a bent limb's halves overlap; equal widths flicker into stripes
    bpy.context.view_layer.update()


def grow_head(rig, factor):
    """A bigger head and face, hair with it, for a picture read on a phone."""
    import bpy
    rig.pose.bones["Head"].scale = (factor,) * 3
    bpy.context.view_layer.update()


def hold(tool, butt, way, length, size, strike=(0, 0, -1)):
    """Puts the tool so the handle runs through the hands; `length` is butt to head centre in tool units."""
    x = way.normalized()
    s = Vector(strike)
    z = s - x * s.dot(x)
    if z.length < 1e-3:
        z = x.orthogonal()
    z.normalize()
    tool.rotation_euler = Matrix((x, z.cross(x), z)).transposed().to_euler()
    tool.location = butt + way * length * size
    tool.scale = (size,) * 3
