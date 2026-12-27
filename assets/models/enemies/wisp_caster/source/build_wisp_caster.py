"""Dựng "Pháp sư Hồn Trôi": lưới liền khối, xương, 8 clip, xuất .glb.

Chạy (không cần mở Blender):
  blender -b --factory-startup -P build_wisp_caster.py -- <thư mục ra> [preview]
Thư mục ra nhận wisp_caster.glb, source/wisp_caster.blend và source/wisp_caster_clips.glb (file tạm, chép clip xong thì xoá).
Có "preview" thì chỉ vẽ ảnh xem thử các dáng, không xuất.
Sau khi xuất: chạy extract_wisp_caster_animations.gd để chép clip ra wisp_caster_animations.tres.

Toạ độ viết thẳng theo Godot: +X bên cầm trượng, +Y lên, +Z phía trước (xuất với export_yup=False).
Mỗi xương hướng +Y, roll 0 nên trục xương trùng trục model. Thân, đầu, tay đặt bằng khoá; áo, khăn, chóp mũ là chuỗi
lò xo mô phỏng lúc xuất nên tự kéo trễ theo quán tính, vào game không tốn thêm gì.
"""
import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Quaternion, Vector as V

ARGS = sys.argv[sys.argv.index("--") + 1:]
OUT = ARGS[0]
PREVIEW = "preview" in ARGS
FPS = 60
UP = V((0, 1, 0))
FRONT = V((0, 0, 1))


def rgba(code):
    parts = [int(code[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return tuple(c / 12.92 if c <= .04045 else ((c + .055) / 1.055) ** 2.4 for c in parts) + (1.0,)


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
        """rings: [(vị trí, bán kính hoặc (ngang, dọc), trọng số)]; color: màu hoặc hàm(đoạn, cạnh thứ k)."""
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
        pick = color if callable(color) else (lambda _i, _k: color)
        for i in range(len(rings) - 1):
            for k in range(n):
                a, b = base + i * n + k, base + i * n + (k + 1) % n
                self.face([a, b, b + n, a + n], pick(i, k))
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


ROBE, DARK, CAPE, GOLD, PAPER, VOID, WOOD, BONE_C, EYE, GEM = map(
    rgba, ["a99bd0", "7a6aa8", "8f7fbe", "f3dc9f", "fff5e0", "2c2542", "94725f", "f1e9da", "ff86d2", "cf8dff"])

# ---------- Xương ----------
J = {
    "Hips": (0, .80, -.02), "Chest": (0, 1.02, .02), "Head": (0, 1.17, .04),
    "Hat_1": (0, 1.40, .03), "Hat_2": (0, 1.57, .01), "Hat_3": (.03, 1.72, -.06),
    "Skirt": (0, .77, -.02), "Hem_F": (0, .47, .17), "Hem_B": (0, .47, -.29), "Hem_L": (.23, .47, -.06), "Hem_R": (-.23, .47, -.06),
    "Stole": (0, 1.0, .19),
    "UpperArm_L": (.15, 1.06, .02), "ForeArm_L": (.35, .86, .04), "Hand_L": (.50, .92, .20), "Staff": (.53, .94, .24),
    "UpperArm_R": (-.15, 1.06, .02), "ForeArm_R": (-.34, .86, .08), "Hand_R": (-.41, .93, .32), "Book": (-.41, 1.13, .42),
}
PARENT = {"Chest": "Hips", "Head": "Chest", "Hat_1": "Head", "Hat_2": "Hat_1", "Hat_3": "Hat_2", "Skirt": "Hips", "Stole": "Chest", "Staff": "Hand_L"}
for _s in "FBLR":
    PARENT["Hem_" + _s] = "Skirt"
for _s, _q in (("L", 1), ("R", -1)):
    PARENT.update({"UpperArm_" + _s: "Chest", "ForeArm_" + _s: "UpperArm_" + _s, "Hand_" + _s: "ForeArm_" + _s})
    for _i in range(3):
        J["Sash_%s%d" % (_s, _i + 1)] = (_q * (.07 + .02 * _i), 1.03 - .13 * _i, -.15 - .10 * _i)
        PARENT["Sash_%s%d" % (_s, _i + 1)] = "Chest" if _i == 0 else "Sash_%s%d" % (_s, _i)
J = {k: V(p) for k, p in J.items()}
RIGID = ["Hips", "Chest", "Head", "UpperArm_L", "ForeArm_L", "Hand_L", "Staff", "UpperArm_R", "ForeArm_R", "Hand_R", "Book"]
# Chuỗi lò xo: (xương, đầu mút ở dáng nghỉ, độ cứng, độ hãm, mức ăn gió)
SOFT = [("Skirt", V((0, .47, -.06)), 170, 17, .55), ("Hem_F", V((0, .27, .20)), 90, 11, .9), ("Hem_B", V((0, .22, -.50)), 60, 9, 1.0),
        ("Hem_L", V((.30, .26, -.12)), 80, 10, .9), ("Hem_R", V((-.30, .26, -.12)), 80, 10, .9), ("Stole", V((0, .50, .24)), 90, 11, .5),
        ("Hat_1", J["Hat_2"], 420, 26, .10), ("Hat_2", J["Hat_3"], 170, 14, .35), ("Hat_3", V((.08, 1.69, -.24)), 90, 9, .8)]
for _s, _q in (("L", 1), ("R", -1)):
    SOFT += [("Sash_%s1" % _s, J["Sash_%s2" % _s], 80, 10, .8), ("Sash_%s2" % _s, J["Sash_%s3" % _s], 55, 8, 1.0),
             ("Sash_%s3" % _s, V((_q * .14, .66, -.46)), 40, 7, 1.2)]
SOFT_NAMES = [s[0] for s in SOFT]
ORDER = RIGID + SOFT_NAMES
STAFF_DIR = V((.11, 1, -.04)).normalized()
GEM_AT = J["Staff"] + STAFF_DIR * .66


# ---------- Lưới ----------

def hem_weights(angle, own):
    """Chia trọng số gấu áo cho bốn xương trước / sau / hai bên theo góc quanh thân (0 = +X, 90 độ = trước)."""
    out = {"Skirt": 1 - own}
    for name, at in (("Hem_L", 0), ("Hem_F", 90), ("Hem_R", 180), ("Hem_B", 270)):
        w = max(0.0, math.cos(angle - math.radians(at))) ** 2
        if w > .01:
            out[name] = w * own
    return out


def build_body(materials):
    b = Builder()
    n = 10

    def ring_at(center, rx, rz, weights, wave=0.0, count=n, tilt=0.0):
        base = len(b.v)
        for k in range(count):
            a = math.tau * k / count
            p = V(center) + V((math.cos(a) * rx, wave * (1 if k % 2 else -.35) + tilt * math.sin(a), math.sin(a) * rz))
            b.point(p, weights(a) if callable(weights) else weights)
        return base

    def bridge(rows, count, color):
        for i, (lo, hi) in enumerate(zip(rows, rows[1:])):
            for k in range(count):
                b.face([lo + k, lo + (k + 1) % count, hi + (k + 1) % count, hi + k], color(i, k))
    rows = [ring_at((0, 1.11, .03), .10, .09, "Chest"), ring_at((0, 1.02, .02), .175, .135, "Chest"),
            ring_at((0, .81, -.02), .145, .13, {"Hips": .8, "Chest": .2}), ring_at((0, .64, -.04), .205, .195, {"Skirt": .6, "Hips": .4}),
            ring_at((0, .47, -.06), .295, .275, lambda a: hem_weights(a, .4))]
    bridge(rows, n, lambda i, k: CAPE if i == 0 else (DARK if i >= 2 and k % 2 else ROBE))
    # Gấu rách: vạt sau dài hơn, kéo thành đuôi
    for k in range(n):
        a = math.tau * k / n
        out = V((math.cos(a), 0, math.sin(a)))
        back = max(0.0, -math.sin(a))
        root = V((0, .47, -.06)) + out * .25 + V((0, .04, 0))
        side = V((-out.z, 0, out.x))
        length = .20 + .20 * back + (.05 if k % 2 else 0)
        tip = root + V((0, -1, 0)) * length + out * (.05 + .16 * back)
        start = len(b.v)
        for p in (root + side * .10, root + out * .045, root - side * .10, root - out * .03):
            b.point(p, hem_weights(a, .45))
        b.point(tip, hem_weights(a, 1.0))
        for j in range(4):
            b.face([start + j, start + (j + 1) % 4, start + 4], ROBE if k % 2 else DARK)
    b.tube([((0, .785, -.02), (.168, .152), "Hips"), ((0, .845, -.015), (.158, .145), "Hips")], n, GOLD, up=FRONT)
    # Dải lễ phục trước ngực
    start = len(b.v)
    for i, (y, z, w) in enumerate(((1.0, .175, .05), (.82, .155, .052), (.63, .19, .062), (.46, .245, .07), (.40, .262, .0))):
        for q in (1, -1):
            b.point((q * w, y, z + .012), {"Stole": .75, "Chest": .25} if i == 0 else "Stole")
    for i in range(4):
        b.face([start + 2 * i, start + 2 * i + 1, start + 2 * i + 3, start + 2 * i + 2], GOLD if i == 3 else PAPER)
    # Áo choàng vai, gấu răng cưa
    count = 18
    bridge([ring_at((0, 1.17, .035), .095, .09, "Chest", count=count), ring_at((0, 1.09, .03), .205, .17, "Chest", count=count),
            ring_at((0, .955, .015), .275, .225, "Chest", wave=-.05, count=count)], count, lambda i, k: CAPE if i else DARK)
    # Đầu: mũ trùm, khoảng tối, hai mắt
    c = V((0, 1.28, .05))
    b.tube([(c + V((0, 0, z)), (rx, ry), "Head") for z, rx, ry in ((-.15, .08, .09), (-.08, .155, .16), (.04, .165, .175), (.13, .135, .15))],
           8, ROBE, rot=.5)
    b.tube([(c + V((0, 0, .115)), (.112, .125), "Head"), (c + V((0, 0, .137)), (.105, .118), "Head")], 8, VOID, rot=.5)
    # Mũ rộng vành, chóp gập ba đốt
    brim = V((0, 1.395, .04))
    b.tube([(brim - UP * .035, (.41, .38), "Head"), (brim, (.39, .36), "Head"), (brim + UP * .05, (.175, .175), "Head")], 12,
           lambda i, _k: DARK if i == 0 else ROBE, up=FRONT)
    b.tube([(brim + UP * .035, .183, "Head"), (brim + UP * .09, .172, "Head")], 10, GOLD, up=FRONT)
    tip = SOFT[8][1]
    b.tube([(brim + UP * .06, .167, "Head"), (J["Hat_1"].lerp(J["Hat_2"], .5), .145, {"Hat_1": .7, "Head": .3}),
            (J["Hat_2"], .11, {"Hat_1": .5, "Hat_2": .5}), (J["Hat_2"].lerp(J["Hat_3"], .55), .085, "Hat_2"),
            (J["Hat_3"], .058, {"Hat_2": .5, "Hat_3": .5}), (J["Hat_3"].lerp(tip, .5), .035, "Hat_3"), (tip, .006, "Hat_3")], 8,
           lambda i, _k: DARK if i in (1, 4, 5) else ROBE, up=FRONT)
    # Tay áo loe
    for s in "LR":
        up_, fore, hand = (J[x + "_" + s] for x in ("UpperArm", "ForeArm", "Hand"))
        d = (hand - fore).normalized()
        names = ("UpperArm_" + s, "ForeArm_" + s)
        b.tube([(up_, .078, {"Chest": .4, names[0]: .6}), (up_.lerp(fore, .5), .086, names[0]), (fore, .094, {names[0]: .5, names[1]: .5}),
                (fore.lerp(hand, .6), (.115, .125), names[1]), (hand - d * .03, (.105, .165), names[1])], 8,
               lambda i, _k: ROBE if i < 3 else DARK)
        b.tube([(hand - d * .045, (.112, .172), names[1]), (hand - d * .018, (.115, .177), names[1])], 8, GOLD)
        b.tube([(hand - d * .03, (.100, .160), names[1]), (hand - d * .012, (.100, .160), names[1])], 8, VOID)
        bone = "Hand_" + s
        b.tube([(hand - d * .05, .036, bone), (hand + d * .05, .044, bone), (hand + d * .09, .03, bone)], 6, BONE_C)
        if s == "R":
            side = d.cross(UP).normalized()
            for k in (-1, 0, 1):
                b.spike(hand + d * .08 + side * k * .03, d + side * k * .35 + UP * .3, .11, .016, BONE_C, bone, .9)
    # Trượng: thân gỗ, trăng khuyết ôm ngọc
    at, d = J["Staff"], STAFF_DIR
    top = at + d * .47
    b.tube([(at - d * .60, .012, "Staff"), (at - d * .40, .024, "Staff"), (at, .026, "Staff"), (top, .03, "Staff")], 6, WOOD, up=FRONT)
    b.tube([(top - d * .02, .048, "Staff"), (top + d * .045, .054, "Staff")], 6, GOLD, up=FRONT)
    side = V((1, 0, 0)) - d * d.x
    side.normalize()
    rings = []
    for i in range(11):
        a = math.radians(-215 + i * 25)
        w = .036 * math.sin(math.pi * (i + .6) / 11.2) + .004
        rings.append((GEM_AT + side * math.cos(a) * .155 + d * math.sin(a) * .155, (w * .7, w), "Staff"))
    b.tube(rings, 5, GOLD, up=FRONT)
    # Sách mở lơ lửng
    at = J["Book"]
    for q in (1, -1):
        wing = V((q, .35, 0)).normalized()
        nn = V((-q * .35, 1, 0)).normalized()
        for shift, color, w, length in ((-.014, CAPE, .18, .13), (.012, PAPER, .165, .118)):
            start = len(b.v)
            for dz in (-.011, .011):
                for e, f in ((0, -1), (1, -1), (1, 1), (0, 1)):
                    b.point(at + wing * w * e + FRONT * length * f + nn * (shift + dz), "Book")
            for idx in ((0, 1, 2, 3), (7, 6, 5, 4), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)):
                b.face([start + j for j in idx], color)
    # Hai dải khăn sau lưng
    for s in "LR":
        pts = [J["Sash_%s%d" % (s, i + 1)] for i in range(3)] + [next(x[1] for x in SOFT if x[0] == "Sash_%s3" % s)]
        names = ["Sash_%s%d" % (s, i + 1) for i in range(3)]
        start = len(b.v)
        for i, (p, w) in enumerate(zip(pts, (.04, .055, .055, .0))):
            weights = "Chest" if i == 0 else ({names[i - 1]: .5, names[i]: .5} if i < 3 else names[2])
            for q in (1, -1):
                b.point(p + V((q * w, 0, 0)), weights)
        for i in range(3):
            b.face([start + 2 * i, start + 2 * i + 1, start + 2 * i + 3, start + 2 * i + 2], GOLD if i == 2 else CAPE)
    return b.build("WispCasterBody", materials)


def add_eyes(b):
    for q in (1, -1):
        eye = V((q * .052, .008, 0))
        b.spike(eye, (q, .55, 0), .055, .024, EYE, "Head", .6, up=FRONT)
        b.spike(eye, (-q, -.45, 0), .036, .024, EYE, "Head", .6, up=FRONT)


def add_gem(b):
    start = len(b.v)
    for k in range(4):
        a = math.tau * k / 4
        b.point((math.cos(a) * .062, 0, math.sin(a) * .062), "Staff")
    b.point((0, .115, 0), "Staff")
    b.point((0, -.08, 0), "Staff")
    for k in range(4):
        b.face([start + k, start + (k + 1) % 4, start + 4], GEM)
        b.face([start + (k + 1) % 4, start + k, start + 5], GEM)


# ---------- Dáng ----------
# hp hông; hr/cr/ed xoay hông, ngực, đầu (cúi, quay, nghiêng); lh/rh cổ tay, le/re hướng khuỷu; sd hướng trượng, rd hướng bàn tay sách
# bk vị trí sách, br xoay sách; wind hướng gió thổi vải; spin xoay cả người quanh trục đứng (độ)

READY = dict(hp=(0, .80, -.02), hr=(0, 0, 0), cr=(2, -4, 0), ed=(2, 2, 0), lh=(.50, .92, .20), le=(1, -.9, -.4), sd=(.11, 1, -.04),
             rh=(-.41, .93, .32), re=(-1, -.8, -.3), rd=(-.25, .35, .9), bk=(-.41, 1.13, .42), br=(-6, 10, 0), wind=(0, 0, -.12), spin=(0,))


def pose(base=READY, **over):
    result = dict(base)
    result.update(over)
    return result


LEAN = pose(hp=(.01, .77, -.10), cr=(-10, 14, 0), ed=(4, -8, 0), lh=(.50, 1.05, .02), sd=(.14, 1, -.22), rh=(-.42, 1.0, .34), bk=(-.42, 1.24, .46), br=(-14, 14, 0), wind=(0, 0, .1))
RAISE = pose(hp=(.02, .79, -.16), hr=(-8, 10, 0), cr=(-22, 24, 0), ed=(-6, -16, 0), lh=(.46, 1.26, -.02), le=(1, -.3, -.6), sd=(.16, 1, -.24),
             rh=(-.40, 1.18, .30), re=(-1, -.6, 0), rd=(-.2, .75, .6), bk=(-.43, 1.46, .42), br=(-26, 18, 0), wind=(0, .10, -.25))
RAISE_2 = pose(RAISE, hp=(.02, .81, -.18), cr=(-25, 27, 0), lh=(.46, 1.29, -.05), sd=(.16, 1, -.28), bk=(-.43, 1.50, .42))
WHIP = pose(hp=(0, .79, -.02), hr=(6, -4, 0), cr=(6, -6, 0), ed=(4, 2, 0), lh=(.49, 1.05, .26), sd=(.10, 1, .04), rh=(-.46, 1.05, .16), bk=(-.46, 1.34, .30),
            br=(-10, 0, 0), wind=(0, 0, -.5))
THRUST = pose(hp=(0, .76, .10), hr=(18, -14, 0), cr=(30, -26, 0), ed=(-2, 18, 0), lh=(.30, .98, .52), le=(1, -.4, 0), sd=(-.04, .55, .84),
              rh=(-.54, .92, -.10), re=(-.8, -.2, -1), rd=(-.6, .2, -.5), bk=(-.58, 1.10, -.02), br=(6, -30, 14), wind=(0, .10, -1.0))
RECOIL = pose(hp=(0, .80, -.14), hr=(-6, 6, 0), cr=(-14, 10, 0), ed=(4, -4, 0), lh=(.47, 1.04, .18), sd=(.10, 1, -.10), rh=(-.46, .98, .22), bk=(-.46, 1.20, .32),
              br=(-12, 4, -6), wind=(0, 0, .25))
SLUMP = pose(hp=(0, .76, -.04), cr=(12, 0, 0), ed=(14, 0, 0), lh=(.50, .88, .20), bk=(-.41, 1.06, .42))
WRAP = pose(hp=(0, .74, 0), cr=(16, 0, 0), ed=(18, 0, 0), lh=(.26, .96, .24), le=(1, -.6, 0), sd=(0, 1, .02), rh=(-.22, .98, .26), re=(-1, -.6, 0), rd=(.6, .5, .5),
            bk=(-.12, 1.10, .34), br=(-40, 0, 0), wind=(0, .25, 0))
VORTEX = pose(WRAP, hp=(0, .86, 0), cr=(4, 0, 0), ed=(-8, 0, 0), wind=(0, .7, 0), spin=(400,))
VORTEX_IN = pose(VORTEX, spin=(-300,))
OPEN = pose(hp=(0, .84, -.04), cr=(-14, 0, 0), ed=(-10, 0, 0), lh=(.52, 1.10, .10), sd=(.30, 1, -.05), rh=(-.52, 1.10, .16), rd=(-.7, .6, .4), bk=(-.50, 1.32, .30), wind=(0, .2, 0))
HIT = pose(hp=(0, .80, -.18), hr=(-14, 12, 0), cr=(-30, 22, 8), ed=(-22, 10, 14), lh=(.52, 1.10, .02), sd=(.45, 1, -.35), rh=(-.52, 1.12, .10), rd=(-.6, .8, .2),
           bk=(-.60, 1.36, .22), br=(-50, 30, 30), wind=(0, .15, .5))
CRUMPLE = pose(hp=(0, .50, -.06), hr=(18, 6, 4), cr=(44, 10, 10), ed=(52, 0, 14), lh=(.38, .62, .30), sd=(.75, .6, .3), rh=(-.36, .56, .28), rd=(-.2, -.6, .7),
               bk=(-.50, .60, .46), br=(40, 40, 60), wind=(0, .5, 0))
HEAP = pose(CRUMPLE, hp=(0, .24, -.08), hr=(26, 8, 8), cr=(66, 12, 16), ed=(74, 0, 18), lh=(.40, .22, .36), sd=(1, .10, .35), rh=(-.36, .20, .34),
            bk=(-.56, .10, .50), br=(8, 60, 4), wind=(0, .1, 0))


def ease(kind, t):
    if kind == "in":
        return t ** 2.2
    if kind == "out":
        return 1 - (1 - t) ** 2.6
    if kind == "lin":
        return t
    if kind == "back":
        s = 1.5
        return 1 + (s + 1) * (t - 1) ** 3 + s * (t - 1) ** 2
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    return {k: tuple(x + (y - x) * t for x, y in zip(a[k], b[k])) for k in a}


def sample(keys, at):
    for (t0, a, _k0), (t1, b, kind) in zip(keys, keys[1:]):
        if at <= t1:
            return mix(a, b, ease(kind, (at - t0) / (t1 - t0)))
    return dict(keys[-1][1])


def drift(length, lean, sway, trail):
    """Vòng lặp trôi: người nhấp nhô, sách lệch nhịp với người, tay trượng nhún theo."""
    def at(time):
        a = math.tau * time / length
        up, side = math.sin(a), math.cos(a)
        late = math.sin(a - 1.1)
        return pose(hp=(0, .80 + .022 * up, -.02 + lean * .0016), hr=(lean * .5, 0, sway * side), cr=(2 + lean + 1.6 * late, -4 + 2 * side, -sway * .6 * side),
                    ed=(2 - lean * .8 - 2 * late, 2 - 2 * side, 0), lh=(.50, .92 + .02 * late, .20 - lean * .001), sd=(.11 + .02 * side, 1, -.04 - lean * .010),
                    rh=(-.41, .93 + .025 * late, .32), bk=(-.41, 1.13 + .035 * math.sin(a - 1.9), .42), br=(-6 + 4 * late, 10 + 5 * side, 3 * side),
                    wind=(.05 * side, 0, -.12 - trail))
    return at


CLIPS = {
    # tên: (độ dài, lặp, khoá hoặc hàm theo thời gian). Cast: khoá hướng 0.50 s, cầu rời tay 0.70 s
    "Idle": (1.8, True, drift(1.8, 0, 1.5, 0)),
    "Walk": (1.0, True, drift(1.0, 12, 2.5, .45)),
    "Run": (.7, True, drift(.7, 24, 3, .9)),
    "Cast": (1.15, False, [(0, READY, ""), (.12, LEAN, "out"), (.38, RAISE, "back"), (.62, RAISE_2, "lin"), (.70, WHIP, "in"), (.77, THRUST, "lin"),
                           (.86, THRUST, "lin"), (.97, RECOIL, "mid"), (1.15, READY, "mid")]),
    "Vanish": (.35, False, [(0, READY, ""), (.12, WRAP, "out"), (.35, VORTEX, "in")]),
    "Appear": (.35, False, [(0, VORTEX_IN, ""), (.22, OPEN, "out"), (.35, READY, "mid")]),
    "Hurt": (.30, False, [(0, READY, ""), (.06, HIT, "out"), (.13, HIT, "lin"), (.30, READY, "mid")]),
    "Death": (.70, False, [(0, READY, ""), (.08, HIT, "out"), (.34, CRUMPLE, "mid"), (.56, HEAP, "in"), (.70, HEAP, "lin")]),
}


def solve_rigid(c):
    g, p = {}, {}
    p["Hips"] = V(c["hp"])
    g["Hips"], g["Chest"], g["Head"] = rot(c["hr"]), rot(c["cr"]), rot(c["ed"])
    # Hông xoay quanh thắt lưng nhưng phần thân trên theo ngực
    p["Chest"] = p["Hips"] + g["Hips"].slerp(g["Chest"], .6) @ (J["Chest"] - J["Hips"])
    p["Head"] = p["Chest"] + g["Chest"] @ (J["Head"] - J["Chest"])
    for s, key in (("L", "l"), ("R", "r")):
        upper, fore, hand = (n + "_" + s for n in ("UpperArm", "ForeArm", "Hand"))
        p[upper] = p["Chest"] + g["Chest"] @ (J[upper] - J["Chest"])
        elbow, wrist = two_bone(p[upper], V(c[key + "h"]), (J[fore] - J[upper]).length, (J[hand] - J[fore]).length, V(c[key + "e"]))
        p[fore], p[hand] = elbow, wrist
        g[upper] = aim(g["Chest"], J[fore] - J[upper], elbow - p[upper])
        g[fore] = aim(g[upper], J[hand] - J[fore], wrist - elbow)
    g["Hand_L"] = g["ForeArm_L"].copy()
    g["Hand_R"] = aim(g["ForeArm_R"], J["Hand_R"] - J["ForeArm_R"], V(c["rd"]))
    p["Staff"] = p["Hand_L"] + g["Hand_L"] @ (J["Staff"] - J["Hand_L"])
    g["Staff"] = STAFF_DIR.rotation_difference(V(c["sd"]).normalized())
    p["Book"], g["Book"] = V(c["bk"]), rot(c["br"])
    if abs(c["spin"][0]) > .01:
        turn = rot((0, c["spin"][0], 0))
        for name in g:
            g[name], p[name] = turn @ g[name], turn @ p[name]
    return g, p


class Cloth:
    """Trạng thái lò xo của áo, khăn, chóp mũ; mỗi đốt giữ một hướng, bị kéo về hướng nghỉ + gió, và trễ khi gốc chuyển động."""

    def __init__(self):
        self.dir, self.speed, self.last, self.last_move = {}, {}, {}, {}

    def step(self, g, p, wind, dt):
        for name, tip, stiff, damp, catch in SOFT:
            parent = PARENT[name]
            p[name] = p[parent] + g[parent] @ (J[name] - J[parent])
            rest = tip - J[name]
            length = rest.length
            base = g[parent] @ rest.normalized()
            target = (base + V(wind) * catch).normalized()
            if name not in self.dir:
                self.dir[name], self.speed[name], self.last[name], self.last_move[name] = target.copy(), V((0, 0, 0)), p[name].copy(), V((0, 0, 0))
            move = (p[name] - self.last[name]) / dt
            pull = (move - self.last_move[name]) / dt
            self.last[name], self.last_move[name] = p[name].copy(), move
            if pull.length > 60:
                pull *= 60 / pull.length
            force = (target - self.dir[name]) * stiff - self.speed[name] * damp - pull * .55 * catch - move * 4.0 * catch / max(length, .12) * .25
            self.speed[name] += force * dt
            d = self.dir[name] + self.speed[name] * dt
            d.normalize()
            # Không cho gập ngược quá 100 độ so với hướng nghỉ
            angle = base.angle(d, 0.0)
            if angle > 1.75:
                d = base.lerp(d, 1.75 / angle).normalized()
            self.dir[name] = d
            g[name] = base.rotation_difference(d) @ g[parent]


SUB = 4


def simulate(clip):
    """Trả về danh sách (xoay, vị trí) cho từng khung của clip, đã tính vải."""
    length, loop, source = CLIPS[clip]
    frames = round(length * FPS)
    dt = 1 / FPS / SUB

    def controls(t):
        t = t % length if loop else max(0.0, min(length, t))
        return source(t) if callable(source) else sample(source, t)
    cloth = Cloth()
    # Clip lặp: chạy trước vài vòng cho khớp đầu đuôi; clip một lần: để vải đứng yên ở dáng đầu
    warm = round(4 * length * FPS) if loop else 0
    if not loop:
        first = controls(0)
        for _i in range(FPS * 2 * SUB):
            g, p = solve_rigid(first)
            cloth.step(g, p, first["wind"], dt)
    result = []
    for i in range(-warm, frames + 1):
        for s in range(SUB if result or i > -warm else 1):
            c = controls((i + (s + 1 - SUB) / SUB) / FPS)
            g, p = solve_rigid(c)
            cloth.step(g, p, c["wind"], dt)
        if i >= 0:
            result.append((g, p))
    if not loop and source[-1][1] is READY:
        rest, idle = settled(), 9
        for back in range(idle):
            g, p = result[-1 - back]
            for name in SOFT_NAMES:
                g[name] = g[name].slerp(rest[name], 1 - back / idle)
    return result


_settled = {}


def settled():
    if not _settled:
        cloth = Cloth()
        for _i in range(FPS * 2 * SUB):
            g, p = solve_rigid(READY)
            cloth.step(g, p, READY["wind"], 1 / FPS / SUB)
        _settled.update(g)
    return _settled


def apply_pose(rig, g, p):
    for name in ORDER:
        bone = rig.pose.bones[name]
        bone.rotation_mode = "QUATERNION"
        local = (g[PARENT[name]].inverted() @ g[name]) if name in PARENT else g[name].copy()
        if bone.rotation_quaternion.dot(local) < 0:
            local.negate()
        bone.rotation_quaternion = local
        bone.location = p[name] - J[name] if name not in PARENT else V((0, 0, 0))


def make_material(name, glow):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    tree = mat.node_tree
    shader = tree.nodes["Principled BSDF"]
    node = tree.nodes.new("ShaderNodeVertexColor")
    node.layer_name = "Col"
    tree.links.new(node.outputs[0], shader.inputs["Base Color"])
    shader.inputs["Roughness"].default_value = .95
    if glow:
        tree.links.new(node.outputs[0], shader.inputs["Emission Color"])
        shader.inputs["Emission Strength"].default_value = 1.0
    return mat


def build():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.fps = FPS
    palette, glow = make_material("Main_Palette", False), make_material("Spirit_Glow", True)
    root = bpy.data.objects.new("WispCasterModel", None)
    scene.collection.objects.link(root)
    data = bpy.data.armatures.new("WispCasterRig")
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
    body = build_body([palette])
    body.parent = rig
    body.modifiers.new("Armature", "ARMATURE").object = rig
    # Phần sáng là mảnh riêng gắn vào xương: glTF của Blender chỉ giữ màu đỉnh cho vật liệu đầu tiên của mỗi lưới
    for name, bone, at, add in (("Crystal", "Staff", GEM_AT, add_gem), ("Eyes", "Head", V((0, 1.28, .192)), add_eyes)):
        b = Builder()
        add(b)
        part = b.build(name, [glow])
        part.vertex_groups.clear()
        part.parent = rig
        part.parent_type = "BONE"
        part.parent_bone = bone
        bpy.context.view_layer.update()
        part.matrix_world = Matrix.Translation(at)
    return scene, root, rig, body


def bake(rig):
    rig.animation_data_create()
    for clip in CLIPS:
        action = bpy.data.actions.new(clip)
        action.use_fake_user = True
        rig.animation_data.action = action
        for i, (g, p) in enumerate(simulate(clip)):
            apply_pose(rig, g, p)
            for bone in rig.pose.bones:
                bone.keyframe_insert("rotation_quaternion", frame=i)
            for name in ("Hips", "Book"):
                rig.pose.bones[name].keyframe_insert("location", frame=i)
    rig.animation_data.action = None


scene, root, rig, body = build()
print("TRIS", sum(len(p.vertices) - 2 for p in body.data.polygons), "BONES", len(rig.data.bones))
frames = simulate("Cast")
for at in (0, .5, .7, .75, .8):
    g, p = frames[round(at * FPS)]
    print("GEM %.2f" % at, [round(x, 2) for x in p["Staff"] + g["Staff"] @ (GEM_AT - J["Staff"])])
if PREVIEW:
    exec(compile(open(os.path.join(OUT, "preview.py"), encoding="utf8").read(), "preview.py", "exec"))
else:
    bake(rig)
    os.makedirs(os.path.join(OUT, "source"), exist_ok=True)
    bpy.ops.object.select_all(action="SELECT")
    bpy.context.view_layer.objects.active = root
    # Model vào game chỉ có lưới + xương; động tác xuất riêng, chỉ để script chép clip đọc (khỏi lưu hai lần)
    for path, animated in ((os.path.join(OUT, "wisp_caster.glb"), False), (os.path.join(OUT, "source", "wisp_caster_clips.glb"), True)):
        bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_yup=False, export_apply=False,
                                  export_lights=False, export_cameras=False, export_animations=animated, export_animation_mode="ACTIONS",
                                  export_force_sampling=True, export_optimize_animation_size=True)
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "source", "wisp_caster.blend"), compress=True)
    print("DONE")
