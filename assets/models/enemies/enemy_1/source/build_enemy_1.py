"""Dựng con "Liềm gió tha hoá" (chồn liềm): lưới liền khối, xương, 8 clip, xuất .glb.

Chạy (không cần mở Blender):
  blender -b --factory-startup -P build_enemy_1.py -- <thư mục ra> [preview]
Thư mục ra nhận enemy_1.glb, source/enemy_1.blend và source/enemy_1_clips.glb (file tạm, chép clip xong thì xoá). Có "preview" thì chỉ vẽ ảnh xem thử các dáng, không xuất.
Sau khi xuất: chạy extract_enemy_1_animations.gd để chép clip ra entities/enemies/palace/enemy_1/enemy_1_animations.tres.

Toạ độ viết thẳng theo Godot: +X trái quái, +Y lên, +Z phía trước (xuất với export_yup=False).
Dáng nghỉ của xương = thế thủ. Mỗi xương hướng +Y, roll 0 nên trục xương trùng trục model.
Clip mô tả bằng điều khiển cấp cao (hông, ngực, đầu, chỗ đặt chân, cổ tay, hướng liềm); chân tay giải IK từng khung
nên bàn chân luôn bám đất và liềm cắm đâu nằm yên đó.
"""
import math
import os
import sys

import bmesh
import bpy
from mathutils import Euler, Matrix, Quaternion, Vector as V

ARGS = sys.argv[sys.argv.index("--") + 1:]
OUT = ARGS[0]
PREVIEW = "preview" in ARGS
FPS = 60
UP = V((0, 1, 0))


def rgba(code):
    parts = [int(code[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return tuple(c / 12.92 if c <= .04045 else ((c + .055) / 1.055) ** 2.4 for c in parts) + (1.0,)


FUR, BACK, CREAM, INK, STEEL, EDGE, BONE_C, EMBER = map(
    rgba, ["d2c6b6", "a19a94", "fff6e4", "58535f", "b9cad4", "ffffff", "fff6de", "ff7a4d"])

# ---------- Xương (tên, cha, vị trí khớp ở dáng nghỉ) ----------
J = {
    "Hips": (0, .62, -.17), "Spine": (0, .72, -.02), "Chest": (0, .87, .13), "Neck": (0, 1.08, .30), "Head": (0, 1.21, .40),
    "Tail_1": (0, .61, -.26), "Tail_2": (.03, .57, -.52), "Tail_3": (.07, .68, -.74), "Tail_4": (.08, .92, -.86), "Tail_5": (.04, 1.16, -.80),
    "UpperArm_L": (.15, .93, .20), "ForeArm_L": (.27, .72, .12), "Hand_L": (.25, .60, .36),
    "UpperArm_R": (-.15, .95, .20), "ForeArm_R": (-.36, .84, .10), "Hand_R": (-.50, .90, .26),
}
PARENT = {"Spine": "Hips", "Chest": "Spine", "Neck": "Chest", "Head": "Neck", "Tail_1": "Hips", "Tail_2": "Tail_1", "Tail_3": "Tail_2",
          "Tail_4": "Tail_3", "Tail_5": "Tail_4"}
for _s, _q, _z in (("L", 1, 0.0), ("R", -1, -.10)):
    J["Thigh_" + _s] = (.12 * _q, .60, -.15)
    J["Shin_" + _s] = (.19 * _q, .42, .13 + _z)
    J["Foot_" + _s] = (.18 * _q, .20, -.07 + _z)
    J["Toe_" + _s] = (.185 * _q, .035, .05 + _z)
    PARENT.update({"Thigh_" + _s: "Hips", "Shin_" + _s: "Thigh_" + _s, "Foot_" + _s: "Shin_" + _s, "Toe_" + _s: "Foot_" + _s,
                   "UpperArm_" + _s: "Chest", "ForeArm_" + _s: "UpperArm_" + _s, "Hand_" + _s: "ForeArm_" + _s})
J = {k: V(p) for k, p in J.items()}
ORDER = ["Hips", "Spine", "Chest", "Neck", "Head", "Tail_1", "Tail_2", "Tail_3", "Tail_4", "Tail_5"]
for _s in "LR":
    ORDER += ["UpperArm_" + _s, "ForeArm_" + _s, "Hand_" + _s, "Thigh_" + _s, "Shin_" + _s, "Foot_" + _s, "Toe_" + _s]
TAIL_TIP = V((-.03, 1.24, -.60))
HAND_L_TIP = V((.23, .55, .45))
# Hướng liềm ở dáng nghỉ: u dọc lưỡi từ cổ tay, v phía lõm (cạnh sắc)
BLADE_U = V((-.85, .45, .25)).normalized()
BLADE_V = V((.35, .25, .90))
BLADE_V = (BLADE_V - BLADE_U * BLADE_V.dot(BLADE_U)).normalized()
BLADE_LENGTH, BLADE_WIDTH, BLADE_CURVE = 1.02, .25, 1.75


class Builder:
    """Gom đỉnh, mặt, màu mặt và trọng số xương thành một lưới."""

    def __init__(self):
        self.v, self.w, self.f, self.c, self.m = [], [], [], [], []

    def point(self, p, weights):
        self.v.append(V(p))
        self.w.append(weights if isinstance(weights, dict) else {weights: 1.0})

    def face(self, idx, color, mat=0):
        self.f.append(idx)
        self.c.append(color)
        self.m.append(mat)

    def tube(self, rings, sides, color, up=UP, rot=0.0):
        """rings: [(vị trí, bán kính hoặc (ngang, dọc), trọng số)]; color: màu hoặc hàm(đoạn, độ cao -1..1)."""
        base, n = len(self.v), sides
        pts = [V(r[0]) for r in rings]
        for i, (p, radius, weights) in enumerate(rings):
            along = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
            side = along.cross(up)
            side = side.normalized() if side.length > 1e-3 else V((1, 0, 0))
            top = side.cross(along).normalized()
            rx, ry = radius if isinstance(radius, tuple) else (radius, radius)
            for k in range(n):
                a = math.tau * (k + rot) / n
                self.point(pts[i] + side * math.cos(a) * rx + top * math.sin(a) * ry, weights)
        pick = color if callable(color) else (lambda _i, _s: color)
        for i in range(len(rings) - 1):
            for k in range(n):
                s = math.sin(math.tau * (k + .5 + rot) / n)
                a, b = base + i * n + k, base + i * n + (k + 1) % n
                self.face([a, b, b + n, a + n], pick(i, s))
        self.face(list(range(base, base + n))[::-1], pick(0, 0))
        end = base + (len(rings) - 1) * n
        self.face(list(range(end, end + n)), pick(len(rings) - 2, 0))

    def spike(self, at, direction, length, width, color, weights, flat=.45, up=UP, mat=0):
        at, d = V(at), V(direction).normalized()
        side = d.cross(up)
        side = side.normalized() if side.length > 1e-3 else V((1, 0, 0))
        top = side.cross(d)
        i = len(self.v)
        for p in (at + side * width, at + top * width * flat, at - side * width, at - top * width * flat, at + d * length):
            self.point(p, weights)
        for k in range(4):
            self.face([i + k, i + (k + 1) % 4, i + 4], color, mat)

    def limb(self, joints, bones, radii, sides, colors, up, root):
        """Chi nhiều đốt: thêm vòng sát hai bên khớp để gập không bị bẹp."""
        rings = []
        for i in range(len(joints) - 1):
            a, b = V(joints[i]), V(joints[i + 1])
            ra, rb = radii[i], radii[i + 1]
            before = root if i == 0 else bones[i - 1]
            rings.append((a, ra, {before: .5, bones[i]: .5} if before != bones[i] else bones[i]))
            for t in (.24, .76):
                rings.append((a.lerp(b, t), tuple(x + (y - x) * t for x, y in zip(ra, rb)), bones[i]))
        rings.append((V(joints[-1]), radii[-1], bones[-1]))
        self.tube(rings, sides, lambda i, _s: colors[min(i // 3, len(colors) - 1)], up=up)

    def build(self, name, materials):
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata(self.v, [], self.f)
        colors = mesh.color_attributes.new("Col", "BYTE_COLOR", "CORNER")
        for poly, color, mat in zip(mesh.polygons, self.c, self.m):
            poly.material_index = mat
            for loop in poly.loop_indices:
                colors.data[loop].color = color
        for mat in materials:
            mesh.materials.append(mat)
        bm = bmesh.new()
        bm.from_mesh(mesh)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bm.to_mesh(mesh)
        bm.free()
        obj = bpy.data.objects.new(name, mesh)
        bpy.context.scene.collection.objects.link(obj)
        for i, weights in enumerate(self.w):
            for bone, value in weights.items():
                group = obj.vertex_groups.get(bone) or obj.vertex_groups.new(name=bone)
                group.add([i], value, "REPLACE")
        return obj


# ---------- Lưới ----------

def blade_rows(grow=0.0):
    root = J["Hand_R"] + BLADE_U * .08
    radius = BLADE_LENGTH / BLADE_CURVE
    rows = []
    count = 12
    for i in range(count + 1):
        t = i / count
        a = t * BLADE_CURVE
        center = root + (BLADE_U * math.sin(a) + BLADE_V * (1 - math.cos(a))) * radius
        inner = BLADE_U * -math.sin(a) + BLADE_V * math.cos(a)
        width = max(BLADE_WIDTH * (.42 + .9 * t) * (1 - t) ** .62 * 1.5, .004) if t < 1 else .004
        rows.append((t, [center + inner * width * k for k in (-.45, -.16, .38, .62 + grow)]))
    return rows


def add_blade(b):
    normal = BLADE_U.cross(BLADE_V)
    rows = blade_rows()
    for sign in (1, -1):
        start = len(b.v)
        for t, (spine, ridge, edge, tip) in rows:
            thick = .026 * (1 - t * .8) * sign
            for p in (spine, ridge + normal * thick, edge + normal * thick * .7, tip):
                b.point(p, "Hand_R")
        for i in range(len(rows) - 1):
            for k, color in ((0, INK), (1, STEEL), (2, EDGE)):
                a = start + i * 4 + k
                b.face([a, a + 4, a + 5, a + 1], color)


def add_blade_glow(b):
    """Dải mép sắc hơi phồng hơn lưỡi, chỉ hiện lúc khoá hướng."""
    normal = BLADE_U.cross(BLADE_V)
    rows = blade_rows(.10)
    for sign in (1, -1):
        start = len(b.v)
        for t, (_spine, _ridge, edge, tip) in rows:
            b.point(edge + normal * (.026 * (1 - t * .8) * .7 + .008) * sign, "Hand_R")
            b.point(tip, "Hand_R")
        for i in range(len(rows) - 1):
            a = start + i * 2
            b.face([a, a + 2, a + 3, a + 1], EMBER)


def head_frame():
    h = V((0, 1.25, .43))
    d = (V((0, 1.13, .76)) - h).normalized()
    top = (UP - d * UP.dot(d)).normalized()
    return h, d, top, d.cross(top)


def add_eyes(b, size, mat):
    h, d, top, side = head_frame()
    for q in (1, -1):
        b.spike(h + d * .118 + side * q * .094 + top * .042, -d * .8 + side * q * .62 + top * .42, .075 * size, .024 * size, EMBER, "Head", .7, mat=mat)


def build_body(materials):
    b = Builder()
    spine = [((0, .60, -.30), .07, "Hips"), (J["Hips"], (.135, .14), "Hips"), (J["Spine"], (.105, .115), {"Hips": .45, "Spine": .55}),
             (J["Chest"], (.14, .155), {"Spine": .5, "Chest": .5}), ((0, .97, .22), (.145, .155), "Chest"),
             (J["Neck"], (.11, .12), {"Chest": .45, "Neck": .55}), (J["Head"], (.09, .10), {"Neck": .4, "Head": .6})]
    b.tube(spine, 8, lambda _i, s: CREAM if s < -.7 else (BACK if s > .6 else FUR), rot=.5)
    # Đầu chồn: sọ tròn, mõm ngắn tù, mặt nạ sẫm ngang mắt
    h, d, top, side = head_frame()
    shape = [(-.15, .085, .075), (-.07, .135, .115), (.05, .15, .12), (.13, .115, .09), (.21, .07, .055), (.27, .032, .028)]

    def face_color(i, s):
        if i == 4:
            return INK
        if i == 0:
            return BACK
        if s < -.25 or i == 3 or (i == 1 and s < .35 and s < 0):
            return CREAM
        if i == 2 and s < .8:
            return INK
        return BACK if s > .5 else FUR
    b.tube([(h + d * z, (rx, ry), "Head") for z, rx, ry in shape], 10, face_color, up=top, rot=.5)
    for q in (1, -1):
        root = h - d * .05 + side * q * .10 + top * .06
        out = (top * .8 + side * q * .75 - d * .15).normalized()
        b.tube([(root, (.05, .03), "Head"), (root + out * .05, (.066, .03), "Head"), (root + out * .10, (.05, .024), "Head"),
                (root + out * .125, (.018, .012), "Head")], 6, BACK, up=d)
        b.tube([(root + d * .018, (.026, .014), "Head"), (root + out * .05 + d * .024, (.04, .014), "Head"),
                (root + out * .092 + d * .018, (.022, .01), "Head")], 5, CREAM, up=d)
        b.spike(h - d * .02 + side * q * .11 - top * .035, -d + side * q * .75 - top * .35, .09, .045, CREAM, "Head")
    add_eyes(b, 1.0, 1)
    # Bờm cổ hai lớp và gai sống lưng
    axis = (V((0, 1.21, .40)) - V((0, .97, .22))).normalized()
    s0 = axis.cross(UP).normalized()
    u0 = s0.cross(axis)
    for center, gap, length, phase, weights in ((J["Neck"], .10, .19, 0, {"Neck": .7, "Chest": .3}), (V((0, .98, .23)), .145, .20, .5, "Chest")):
        for k in range(9):
            a = math.tau * (k + phase) / 9
            out = s0 * math.cos(a) + u0 * math.sin(a)
            color = CREAM if math.sin(a) < -.25 else (BACK if math.sin(a) > .55 else FUR)
            b.spike(center + out * gap, -axis + out * .62, length * (1.1 if math.sin(a) > 0 else .85), .07, color, weights, .4, up=out)
    for i, t in enumerate((0, .33, .66, 1)):
        weights = {"Spine": t, "Chest": 1 - t} if 0 < t < 1 else ("Spine" if t else "Chest")
        b.spike(J["Chest"].lerp(J["Spine"], t) + V((0, .11, -.05)), (0, .75, -1), .15 - .02 * i, .04, INK, weights, .6)
    # Đuôi dài như luồng gió, chóp sáng
    tail = [J["Tail_%d" % i] for i in range(1, 6)] + [TAIL_TIP]
    radii = [.055, .08, .105, .10, .065, .006]
    rings = []
    for i in range(5):
        name = "Tail_%d" % (i + 1)
        rings.append((tail[i], radii[i], {name: .5, ("Tail_%d" % i if i else "Hips"): .5}))
        rings.append((tail[i].lerp(tail[i + 1], .5), (radii[i] + radii[i + 1]) * .52, name))
    rings.append((TAIL_TIP, .006, "Tail_5"))
    b.tube(rings, 7, lambda i, s: CREAM if i >= 7 else (INK if i >= 5 else (BACK if s > .3 else FUR)))
    for i in (2, 3, 4):
        along = (tail[i + 1] - tail[i]).normalized()
        for q in (1, -1):
            b.spike(tail[i] + V((q * .08, 0, 0)), along + V((q * .5, 0, 0)), .13, .042, CREAM if i == 4 else BACK, "Tail_%d" % (i + 1))
    for s, q in (("L", 1), ("R", -1)):
        names = [n + "_" + s for n in ("Thigh", "Shin", "Foot", "Toe")]
        joints = [J[n] for n in names]
        b.limb(joints, names[:3], [(.115, .145), (.082, .092), (.048, .054), (.056, .036)], 6, [FUR, BACK, INK], V((q * .2, .1, 1)), "Hips")
        b.spike(joints[1] + V((0, 0, .02)), (q * .15, .55, .5), .08, .045, FUR, names[1])
        ball = joints[3]
        for x in (-.035, 0, .035):
            toe = V((x * 3, -.06, 1))
            b.spike(ball + V((x, -.004, -.01)), toe, .13, .028, INK, names[3], .8)
            b.spike(ball + V((x * 1.4, -.010, .085)), (x * 3, -.10, 1), .06, .012, BONE_C, names[3], .8)
    # Tay trái: vuốt
    joints = [J["UpperArm_L"], J["ForeArm_L"], J["Hand_L"], HAND_L_TIP]
    b.limb(joints, ["UpperArm_L", "ForeArm_L", "Hand_L"], [(.088, .088), (.066, .066), (.052, .052), (.058, .046)], 6, [FUR, INK, INK], V((1, 0, 0)), "Chest")
    b.spike(joints[1], joints[1] - joints[2], .13, .045, BACK, "ForeArm_L")
    forward = (joints[3] - joints[2]).normalized()
    for x in (-.04, 0, .04):
        b.spike(joints[3] + V((x, 0, 0)), forward + V((x * 6, 0, 0)), .12, .017, BONE_C, "Hand_L", .9)
    # Tay phải: cẳng tay to dần rồi hoá liềm
    joints = [J["UpperArm_R"], J["ForeArm_R"], J["Hand_R"]]
    b.limb(joints, ["UpperArm_R", "ForeArm_R"], [(.098, .098), (.084, .084), (.09, .09)], 6, [FUR, INK], V((1, 0, 0)), "Chest")
    wrist = joints[2]
    b.tube([(wrist - BLADE_U * .05, .07, "Hand_R"), (wrist + BLADE_U * .04, .085, "Hand_R"), (wrist + BLADE_U * .15, .055, "Hand_R")], 6, INK, up=BLADE_V)
    b.spike(joints[1], joints[1] - joints[2], .17, .055, BACK, "ForeArm_R")
    o1 = BLADE_U.orthogonal().normalized()
    o2 = BLADE_U.cross(o1)
    for k in range(5):
        a = math.tau * k / 5
        out = o1 * math.cos(a) + o2 * math.sin(a)
        b.spike(wrist + out * .055, BLADE_U + out * .35, .21, .05, INK if k % 2 else BACK, "Hand_R", .5, up=out)
    add_blade(b)
    return b.build("Enemy1Body", materials)


# ---------- Giải dáng ----------

def rot(angles):
    x, y, z = (math.radians(a) for a in angles)
    return (Matrix.Rotation(y, 3, "Y") @ Matrix.Rotation(x, 3, "X") @ Matrix.Rotation(z, 3, "Z")).to_quaternion()


def aim(base, rest_dir, target_dir):
    """Xoay thêm ít nhất để hướng nghỉ (đã xoay theo cha) trùng hướng cần."""
    return (base @ rest_dir).rotation_difference(target_dir) @ base


def two_bone(root, target, la, lb, pole):
    """Khớp giữa của chi hai đốt; trả về (khớp giữa, đầu chi thật)."""
    line = target - root
    dist = min(max(line.length, abs(la - lb) + .01), (la + lb) * .998)
    d = line.normalized()
    side = pole - d * pole.dot(d)
    side = side.normalized() if side.length > 1e-4 else V((0, 0, 1))
    cos_a = max(-1.0, min(1.0, (la * la + dist * dist - lb * lb) / (2 * la * dist)))
    return root + d * la * cos_a + side * la * math.sqrt(1 - cos_a * cos_a), root + d * dist


def solve(c, tail_yaw=None):
    """Điều khiển -> xoay toàn cục từng xương và vị trí hông."""
    g, p = {}, {}
    p["Hips"] = V(c["hp"])
    g["Hips"], g["Chest"], g["Head"] = rot(c["hr"]), rot(c["cr"]), rot(c["ed"])
    g["Spine"] = g["Hips"].slerp(g["Chest"], .5)
    g["Neck"] = g["Chest"].slerp(g["Head"], .45)

    def place(name):
        parent = PARENT[name]
        p[name] = p[parent] + g[parent] @ (J[name] - J[parent])
    for name in ("Spine", "Chest", "Neck", "Head"):
        place(name)
    pitch, yaw, curl = c["tl"]
    for i in range(1, 6):
        name = "Tail_%d" % i
        place(name)
        sway = tail_yaw[i - 1] if tail_yaw else yaw
        local = rot((pitch if i == 1 else curl, sway if i == 1 else sway * .55, 0))
        g[name] = (g["Hips"] if i == 1 else g[PARENT[name]]) @ local
    for s in "LR":
        thigh, shin, foot, toe = (n + "_" + s for n in ("Thigh", "Shin", "Foot", "Toe"))
        place(thigh)
        fx, fy, fz, lift, turn = c["f" + s.lower()]
        g[toe] = rot((lift * .25, turn, 0))
        g[foot] = rot((lift, turn, 0))
        hock = V((fx, fy, fz)) - g[foot] @ (J[toe] - J[foot])
        knee, hock = two_bone(p[thigh], hock, (J[shin] - J[thigh]).length, (J[foot] - J[shin]).length,
                              rot((0, turn, 0)) @ V((.25 if s == "L" else -.25, .25, 1)))
        p[shin], p[foot] = knee, hock
        g[thigh] = aim(g["Hips"], J[shin] - J[thigh], knee - p[thigh])
        g[shin] = aim(g[thigh], J[foot] - J[shin], hock - knee)
        p[toe] = hock + g[foot] @ (J[toe] - J[foot])
        upper, fore, hand = (n + "_" + s for n in ("UpperArm", "ForeArm", "Hand"))
        place(upper)
        key = s.lower()
        elbow, wrist = two_bone(p[upper], V(c[key + "h"]), (J[fore] - J[upper]).length, (J[hand] - J[fore]).length, V(c[key + "e"]))
        p[fore], p[hand] = elbow, wrist
        g[upper] = aim(g["Chest"], J[fore] - J[upper], elbow - p[upper])
        g[fore] = aim(g[upper], J[hand] - J[fore], wrist - elbow)
    g["Hand_L"] = aim(g["ForeArm_L"], HAND_L_TIP - J["Hand_L"], V(c["ld"]))
    u = V(c["bu"]).normalized()
    v = V(c["bv"])
    v = (v - u * v.dot(u)).normalized()
    rest = Matrix((BLADE_U, BLADE_V, BLADE_U.cross(BLADE_V))).transposed()
    now = Matrix((u, v, u.cross(v))).transposed()
    g["Hand_R"] = (now @ rest.transposed()).to_quaternion()
    return g, p


def apply_pose(rig, g, p):
    for name in ORDER:
        bone = rig.pose.bones[name]
        bone.rotation_mode = "QUATERNION"
        local = (g[PARENT[name]].inverted() @ g[name]) if name in PARENT else g[name].copy()
        # Trục xương trùng trục model nên xoay cục bộ dùng thẳng được
        if bone.rotation_quaternion.dot(local) < 0:
            local.negate()
        bone.rotation_quaternion = local
        bone.location = p["Hips"] - J["Hips"] if name == "Hips" else V((0, 0, 0))


# ---------- Dáng chính ----------
# hp vị trí hông; hr/cr/ed xoay hông, ngực, đầu (cúi, quay trái, nghiêng) so với dáng nghỉ; tl đuôi (hất, quay, cuộn)
# fl/fr mũi bàn chân (x, y, z, nhấc gót, xoay); lh/rh cổ tay; le/re hướng khuỷu; ld hướng vuốt; bu/bv hướng liềm

READY = dict(hp=(0, .60, -.17), hr=(0, -8, 0), cr=(2, -14, 0), ed=(0, 2, 0), tl=(0, 6, 0),
             fl=(.19, .035, .10, 0, 8), fr=(-.21, .035, -.20, 0, -14),
             lh=(.27, .66, .40), le=(.8, -.3, -.6), ld=(-.1, -.4, .9),
             rh=(-.50, .82, .12), re=(-.8, -.3, -.6), bu=(-.80, .52, .30), bv=(.35, .30, .90))


def pose(base=READY, **over):
    result = dict(base)
    result.update(over)
    return result


BREATH = pose(hp=(0, .575, -.175), cr=(6, -16, 0), ed=(-3, 3, 0), tl=(-5, -8, 5), lh=(.28, .61, .41), rh=(-.51, .77, .10), bu=(-.82, .46, .34))
DIP = pose(hp=(.01, .52, -.12), hr=(6, 6, 0), cr=(18, 8, 0), ed=(-2, 0, 0), tl=(12, -12, 6), rh=(-.42, .62, .28), bu=(-.75, .20, .62), bv=(.60, .30, .70))
COIL = pose(hp=(.02, .53, -.26), hr=(-2, -30, 0), cr=(-12, -52, 4), ed=(-2, 6, 0), tl=(-8, 26, 8),
            fl=(.22, .035, .24, 0, 6), fr=(-.26, .035, -.40, 0, -34),
            lh=(.20, .92, .52), le=(.7, -.6, -.2), ld=(0, .1, 1),
            rh=(-.34, 1.30, -.24), re=(-.9, .1, -.5), bu=(-.38, .68, -.62), bv=(.92, .55, .12))
COIL_2 = pose(COIL, hp=(.02, .51, -.29), cr=(-15, -56, 5), rh=(-.33, 1.33, -.28), bu=(-.36, .64, -.68), tl=(-12, 30, 10))
LOCK = pose(COIL, hp=(.02, .49, -.32), cr=(-17, -60, 6), ed=(2, 7, 0), rh=(-.32, 1.36, -.31), bu=(-.33, .60, -.73), bv=(.93, .52, .10),
            tl=(-18, 32, 12), lh=(.19, .95, .55))
LAUNCH = pose(LOCK, hp=(0, .47, -.10), hr=(20, -22, 0), cr=(26, -40, 0), ed=(4, 2, 0), tl=(10, 14, -4),
              fl=(.18, .035, .24, 0, 0), fr=(-.21, .035, -.42, 38, -8),
              lh=(.30, .72, .52), rh=(-.42, 1.05, -.22), bu=(-.45, .50, -.74), bv=(.80, .55, -.10))
FLY = pose(LAUNCH, hp=(0, .47, -.06), hr=(34, -14, 0), cr=(44, -34, 0), ed=(6, 0, 0), tl=(26, 6, -12),
           fl=(.16, .12, .34, 14, 0), fr=(-.18, .22, -.66, 80, 0),
           lh=(.42, .70, -.02), le=(.6, .5, -.4), ld=(.3, .1, -1), rh=(-.48, .95, -.12), bu=(-.52, .42, -.74), bv=(.75, .60, -.15))


def swing(theta, height, reach, **over):
    """Tay ở góc theta quanh thân (0 = trước, âm = bên phải), lưỡi vuông góc tay, đi từ phải sang trái."""
    def flat(deg, y=0.0):
        a = math.radians(deg)
        return (math.sin(a), y, math.cos(a))
    arm = flat(theta)
    over.setdefault("bu", flat(theta + 58, -.06))
    over.setdefault("bv", flat(theta + 148, .10))
    return pose(CUT, rh=(arm[0] * reach - .04, height, arm[2] * reach + .16), **over)


CUT = pose(hp=(0, .48, -.08), hr=(18, 0, 0), cr=(38, 0, 0), ed=(2, 0, 0), tl=(6, 0, -8),
           fl=(.20, .035, .26, 0, 4), fr=(-.22, .035, -.44, 30, -14), lh=(.44, .74, .02), le=(.5, .6, -.5), ld=(.5, .3, -.9), re=(-.5, .7, -.3))
CUT_0 = swing(-104, .84, .46, hr=(18, -22, 0), cr=(30, -46, 0), tl=(12, 20, -10))
CUT_1 = swing(-50, .70, .52, hr=(20, -6, 0), cr=(36, -18, 0), tl=(8, 0, -10))
CUT_2 = swing(6, .56, .54, hr=(20, 10, 0), cr=(40, 16, 0), tl=(6, -20, -8))
CUT_3 = swing(44, .46, .50, hr=(20, 20, 0), cr=(42, 40, 0), ed=(6, -4, 0), tl=(4, -36, -4))
# Liềm cắm sàn: cổ tay và hướng lưỡi giữ nguyên suốt lúc giằng
STUCK_HAND = dict(rh=(.02, .62, .56), re=(-.7, .6, 0), bu=(.30, -.55, .78), bv=(-.05, -.80, -.55))
STUCK = pose(CUT, hp=(0, .47, -.10), hr=(22, 8, 0), cr=(52, 14, 0), ed=(26, 0, 0), tl=(22, -26, 6), lh=(.30, .42, .34), le=(.8, .2, -.3),
             ld=(.1, -.7, .6), **STUCK_HAND)
STRAIN = pose(STUCK, hp=(0, .50, -.20), hr=(12, 4, 0), cr=(38, 4, 0), ed=(6, 6, 8), tl=(2, 24, 12), lh=(.24, .52, .40))
TUG = pose(hp=(0, .56, -.24), hr=(-4, -4, 0), cr=(-8, -16, 0), ed=(-8, 0, 0), tl=(-14, 20, 8), fl=(.20, .035, .20, 0, 4), fr=(-.22, .035, -.34, 0, -14),
           rh=(-.26, 1.02, .30), bu=(-.25, .85, .45), bv=(.40, .45, -.80))
HIT = pose(hp=(0, .60, -.30), hr=(-10, 14, 0), cr=(-30, 26, 8), ed=(-26, 14, 14), tl=(30, -28, -14), fr=(-.22, .035, -.36, 0, -14),
           lh=(.46, 1.02, .02), le=(.6, -.5, -.6), ld=(.5, .8, .2), rh=(-.52, 1.02, -.16), bu=(-.70, .55, -.45), bv=(.50, .80, .30))
KNEEL = pose(hp=(0, .36, -.16), hr=(16, 10, 6), cr=(48, 14, 12), ed=(48, 6, 12), tl=(20, -10, 10), fl=(.22, .035, .12, 0, 4), fr=(-.22, .035, -.36, 60, -8),
             lh=(.30, .30, .26), ld=(0, -.5, .8), rh=(-.38, .34, .16), bu=(-.75, -.10, .65), bv=(.65, .05, .75))
FALL = pose(KNEEL, hp=(.10, .24, -.14), hr=(6, 16, 78), cr=(10, 12, 84), ed=(20, 8, 86), tl=(16, 0, -10), fl=(.52, .20, .10, 50, 30), fr=(.46, .06, -.26, 60, 20),
            lh=(-.12, .20, .42), le=(.1, .9, .3), ld=(-.2, -.4, .9), rh=(-.34, .12, .36), re=(-.4, .6, -.6), bu=(-.30, 0, .95), bv=(.95, .02, .30))
REST_DOWN = pose(FALL, hp=(.10, .23, -.14), cr=(8, 12, 88), ed=(26, 8, 90), fl=(.54, .15, .06, 50, 30), tl=(10, 0, -4), lh=(-.12, .13, .42))

# ---------- Nhịp ----------


def ease(kind, t):
    if kind == "in":
        return t ** 2.2
    if kind == "out":
        return 1 - (1 - t) ** 2.6
    if kind == "lin":
        return t
    if kind == "back":
        s = 1.6
        return 1 + (s + 1) * (t - 1) ** 3 + s * (t - 1) ** 2
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    return {k: tuple(x + (y - x) * t for x, y in zip(a[k], b[k])) for k in a}


def sample(keys, at):
    for (t0, a, _k0), (t1, b, kind) in zip(keys, keys[1:]):
        if at <= t1:
            return mix(a, b, ease(kind, (at - t0) / (t1 - t0)))
    return dict(keys[-1][1])


def gait(length, stride, lean, bounce, height, blade):
    """Bước chân: chân trụ trượt lùi sát đất, chân vung nhấc cao đưa tới; thân nhún hai lần mỗi chu kỳ."""
    def at(time):
        f = time / length % 1.0
        feet = []
        for q, phase, turn in ((1, 0.0, 4), (-1, .5, -4)):
            s = (f + phase) % 1.0
            if s < .5:
                z, y, lift = stride * (1 - 4 * s), .035, 46 * max(0.0, (s - .30) / .20) ** 1.5
            else:
                k = (s - .5) * 2
                z = stride * (-1 + 2 * ease("mid", k))
                y, lift = .035 + height * math.sin(math.pi * k), 46 * (1 - k) ** 1.2 - 10 * math.sin(math.pi * k)
            feet.append((.13 * q, y, z - .06, lift, turn))
        a = math.tau * f
        sway, dip = math.cos(a), math.cos(2 * a - .5)
        rh, bu, bv = blade
        lag = math.cos(a - .8)
        return pose(hp=(0, .575 - lean * .0018 + dip * bounce, -.10), hr=(lean * .45, -9 * sway, 4 * math.sin(a)), cr=(lean + 3 * dip, 13 * sway - 8, 0),
                    ed=(-2 - 3 * dip, -2 * sway, 0), tl=(6 + lean * .4 + 5 * dip, 14 * lag, -4 + 4 * math.cos(2 * a - 1.4)), fl=feet[0], fr=feet[1],
                    lh=(.28, .66 - lean * .001 + .06 * sway, .24 - stride * .55 * sway), le=(.7, -.1, -.8), ld=(-.1, -.3 + .2 * sway, 1),
                    rh=(rh[0], rh[1] + .02 * dip, rh[2] + .05 * lag), bu=(bu[0], bu[1] + .05 * math.cos(2 * a - 1.2), bu[2] + .08 * lag), bv=bv)
    return at


CLIPS = {
    # tên: (độ dài, lặp, khoá hoặc hàm theo thời gian)
    "Idle": (1.6, True, [(0, READY, ""), (.8, BREATH, "mid"), (1.6, READY, "mid")]),
    "Walk": (.8, True, gait(.8, .20, 12, .012, .09, ((-.50, .74, .02), (-.72, .20, -.66), (.55, .60, -.55)))),
    "Run": (.46, True, gait(.46, .34, 36, .028, .20, ((-.48, .80, -.10), (-.55, .28, -.80), (.62, .62, -.30)))),
    "DashSlash_Windup": (.65, False, [(0, READY, ""), (.07, DIP, "out"), (.27, COIL, "back"), (.44, COIL_2, "lin"), (.50, LOCK, "out"), (.59, LOCK, "lin"),
                                      (.65, LAUNCH, "in")]),
    "DashSlash_Dash": (.25, False, [(0, LAUNCH, ""), (.08, FLY, "out"), (.19, FLY, "lin"), (.25, CUT_0, "in")]),
    "DashSlash_Slash": (.85, False, [(0, CUT_0, ""), (.03, CUT_0, "lin"), (.07, CUT_1, "in"), (.105, CUT_2, "lin"), (.15, CUT_3, "out"), (.24, STUCK, "in"),
                                     (.36, STRAIN, "out"), (.46, STUCK, "mid"), (.57, STRAIN, "out"), (.64, TUG, "in"), (.85, READY, "mid")]),
    "Hurt": (.35, False, [(0, READY, ""), (.06, HIT, "out"), (.14, HIT, "lin"), (.35, READY, "mid")]),
    "Death": (1.0, False, [(0, READY, ""), (.08, HIT, "out"), (.32, KNEEL, "mid"), (.56, FALL, "in"), (.68, REST_DOWN, "out"), (1.0, REST_DOWN, "lin")]),
}
# Đuôi vung trễ theo thân: mỗi đốt đọc góc quay muộn hơn đốt trước (s)
TAIL_LAG = .045


def frame_pose(clip, at):
    length, loop, source = CLIPS[clip]

    def controls(t):
        t = t % length if loop else max(0.0, min(length, t))
        return source(t) if callable(source) else sample(source, t)
    # Cuối clip không lặp thì hết trễ, để nối sang clip sau không giật
    settle = 1.0 if loop else max(0.0, min(1.0, at / .06, (length - at) / .10))
    yaws = [controls(at - TAIL_LAG * i * settle)["tl"][1] for i in range(5)]
    return solve(controls(at), yaws)


def make_material(name, color=None):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    tree = mat.node_tree
    shader = tree.nodes["Principled BSDF"]
    if color:
        shader.inputs["Base Color"].default_value = color
        shader.inputs["Emission Color"].default_value = color
        shader.inputs["Emission Strength"].default_value = 1.0
        mat.diffuse_color = color
    else:
        node = tree.nodes.new("ShaderNodeVertexColor")
        node.layer_name = "Col"
        tree.links.new(node.outputs[0], shader.inputs["Base Color"])
        shader.inputs["Roughness"].default_value = .95
    return mat


def build():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.fps = FPS
    fur, glow = make_material("Kit_Stone"), make_material("Enemy1_Glow", EMBER)
    root = bpy.data.objects.new("Enemy1Model", None)
    scene.collection.objects.link(root)
    data = bpy.data.armatures.new("Enemy1Rig")
    rig = bpy.data.objects.new("Rig", data)
    scene.collection.objects.link(rig)
    rig.parent = root
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    for name in ORDER:
        bone = data.edit_bones.new(name)
        bone.head = J[name]
        bone.tail = J[name] + V((0, .08, 0))
        bone.roll = 0.0
        if name in PARENT:
            bone.parent = data.edit_bones[PARENT[name]]
    bpy.ops.object.mode_set(mode="OBJECT")
    body = build_body([fur, glow])
    body.parent = rig
    body.modifiers.new("Armature", "ARMATURE").object = rig
    for name, bone, fill in (("EyesGlow", "Head", lambda b: add_eyes(b, 1.75, 0)), ("BladeGlow", "Hand_R", add_blade_glow)):
        b = Builder()
        fill(b)
        obj = b.build(name, [glow])
        obj.vertex_groups.clear()
        obj.data.transform(Matrix.Translation(-J[bone]))
        obj.parent = rig
        obj.parent_type = "BONE"
        obj.parent_bone = bone
        bpy.context.view_layer.update()
        obj.matrix_world = Matrix.Translation(J[bone])
    return scene, root, rig, body


def bake(scene, rig):
    rig.animation_data_create()
    for clip, (length, _loop, _source) in CLIPS.items():
        action = bpy.data.actions.new(clip)
        action.use_fake_user = True
        rig.animation_data.action = action
        for i in range(round(length * FPS) + 1):
            apply_pose(rig, *frame_pose(clip, min(i / FPS, length)))
            for bone in rig.pose.bones:
                bone.keyframe_insert("rotation_quaternion", frame=i)
            rig.pose.bones["Hips"].keyframe_insert("location", frame=i)
    rig.animation_data.action = None


def check(rig, body):
    """Điểm thấp nhất mỗi clip (âm = lún sàn, trừ lúc liềm cắm đất) và chỗ mũi liềm khi chém."""
    tip_local = blade_rows()[-1][1][2]
    for clip, (length, _loop, _source) in CLIPS.items():
        low, notes = 9.0, []
        for i in range(0, round(length * FPS) + 1, 2):
            g, p = frame_pose(clip, i / FPS)
            blade_low = 9.0
            for co, weights in body["_verts"]:
                y = sum(w * (p[b] + g[b] @ (co - J[b])).y for b, w in weights.items())
                if "Hand_R" in weights:
                    blade_low = min(blade_low, y)
                else:
                    low = min(low, y)
            tip = p["Hand_R"] + g["Hand_R"] @ (tip_local - J["Hand_R"])
            if clip == "DashSlash_Slash" or blade_low < -.02:
                notes.append("%.2f:(%.2f,%.2f,%.2f)|%.2f" % (i / FPS, tip.x, tip.y, tip.z, blade_low))
        print("CHECK %s thap nhat %.3f %s" % (clip, low, " ".join(notes[:28])))


scene, root, rig, body = build()
print("TRIS", sum(len(p.vertices) - 2 for p in body.data.polygons), "BONES", len(rig.data.bones))


class _Verts(dict):
    pass


names = [g.name for g in body.vertex_groups]
cache = _Verts(_verts=[(v.co.copy(), {names[g.group]: g.weight for g in v.groups}) for v in body.data.vertices])
check(rig, cache)
if PREVIEW:
    exec(compile(open(os.path.join(OUT, "preview.py"), encoding="utf8").read(), "preview.py", "exec"))
else:
    bake(scene, rig)
    os.makedirs(os.path.join(OUT, "source"), exist_ok=True)
    bpy.ops.object.select_all(action="SELECT")
    bpy.context.view_layer.objects.active = root
    # Model vào game chỉ có lưới + xương; động tác xuất riêng, chỉ để extract_enemy_1_animations.gd đọc (khỏi lưu hai lần)
    for path, animated in ((os.path.join(OUT, "enemy_1.glb"), False), (os.path.join(OUT, "source", "enemy_1_clips.glb"), True)):
        bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_yup=False, export_apply=False,
                                  export_lights=False, export_cameras=False, export_animations=animated, export_animation_mode="ACTIONS",
                                  export_force_sampling=True, export_optimize_animation_size=True)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "source", "enemy_1.blend"), compress=True)
    print("DONE")
