"""Dựng lại Đền Tứ Linh kiểu low-poly: khối to, cạnh vát, mỗi phiến một sắc độ. Giữ nguyên mây, cung điện, va chạm.

Thay: sân, lan can, cầu thang, mạch năng lượng, bệ + quả cầu thiên văn, bốn cổng, cầu và đảo dưới cung điện.
Giữ từ temple_hub.blend: cung điện, đảo xa, collection Collision (va chạm). Không xuất lại backdrop (mây, vách núi).
Kích thước lấy từ build_temple_hub.py để hình luôn khớp va chạm và các node của Godot (cổng khu, SectorAwaken).

Màu nằm ở màu đỉnh (color attribute "Col"), cả đền dùng chung một material TL_Stone -> ít lệnh vẽ.
Trong Godot TL_Stone được thay bằng assets/materials/map_temple/stone/lowpoly.tres.

Chạy trong Blender đang mở (MCP): exec file này rồi gọi build(), export(). Dựng trong scene riêng "TempleHub",
không đụng scene đang mở. Hoặc: blender -b -P build_temple_lowpoly.py
"""

import hashlib
import json
import math
import os
import random
from collections.abc import Callable

import bpy
import bmesh
from mathutils import Matrix, Vector

HERE: str = os.path.dirname(os.path.abspath(__file__))
OUT_ROOT: str = os.path.dirname(HERE)
SCENE_NAME: str = "TempleHub"

# ---- Kích thước chung với build_temple_hub.py (đổi ở đây thì phải đổi cả va chạm) --------------------------------
PLATFORM_RADIUS: float = 28.0
DAIS_RADIUS: float = 6.0
RAIL_RADIUS: float = PLATFORM_RADIUS - 0.45
RAIL_HEIGHT: float = 1.17
GATE_HALF_WIDTH: float = 3.2
STAIR_HALF_WIDTH: float = 3.5
STAIR_DROP: float = 3.0
STAIR_RUN: float = 8.0
GATE_LANDING_END: float = 33.0
ISLE_RADIUS: float = 9.5
CORE_Z: float = 8.4
SECTORS: dict[str, float] = {"wind": 135.0, "fire": 45.0, "ice": -45.0, "thunder": 225.0}
PALACE_DISTANCE: dict[str, float] = {"wind": 44.0, "fire": 44.0, "ice": 58.0, "thunder": 58.0}
SOUTH_ANGLE: float = 270.0

# Mặt phiến thấp hơn hoặc bằng mặt va chạm (0): bóng chân, hiệu ứng sát đất không bị phiến che
Z_BASE: float = -0.16
GAP: float = 0.09
# Độ dài mỗi đoạn thẳng trên cung tròn (m): lớn hơn = ít tam giác hơn, góc cạnh hơn
CHORD: float = 2.0
# Hoa văn khảm nổi trên mặt phiến: 4 cm đủ để hai mặt không tranh nhau (vệt nhấp nháy)
Z_INLAY: float = 0.04
SLAB_TONE: tuple[float, float] = (0.95, 1.05)

# ---- Bảng màu (sRGB): MỘT tông đá ấm nhiều bậc sáng (kiểu Death's Door), màu khác chỉ có đồng và ánh nguyên tố ----
STONE: str = "#a9a093"
LIGHT: str = "#cac3b5"
FIELD: str = "#938879"
BAND: str = "#75695f"
GROOVE: str = "#4c4340"
BRONZE: str = "#9a7b55"
BRONZE_DARK: str = "#665040"
BRONZE_LIGHT: str = "#c3a679"
ROCK_TOP: str = "#85786f"
ROCK_LOW: str = "#54484d"
# Lõi quả cầu, tuyến tính: dưới hổ phách, trên vàng kem
CORE_LOW: tuple[float, float, float] = (0.85, 0.36, 0.08)
CORE_HIGH: tuple[float, float, float] = (1.00, 0.80, 0.42)

# (đá khung, biểu tượng)
GATE_STONE: dict[str, tuple[str, str]] = {
	"wind": ("#b3ab9b", "#5aa393"),
	"fire": ("#94796b", "#d0673a"),
	"ice": ("#a3adb0", "#8fc3dc"),
	"thunder": ("#978ba3", "#d0ab55"),
}
GLOW: dict[str, tuple[float, float, float]] = {
	"wind": (0.10, 0.80, 0.68),
	"fire": (1.00, 0.26, 0.04),
	"ice": (0.24, 0.58, 1.00),
	"thunder": (0.46, 0.14, 1.00),
}

# Vật liệu cũ (TH_*) chỉnh lại khi xuất: chỉ phát sáng HOẶC ăn nắng, không cộng cả hai (cộng lại là cháy trắng).
# Tên có chứa khoá -> độ phát sáng; khớp khoá đầu tiên
EMISSION_LEVEL: tuple[tuple[str, float], ...] = (("FlameCore", 0.95), ("Flame", 0.8), ("Lava", 0.7), ("Bolt", 0.8),
	("_Lit", 0.65), ("_Soft", 0.4), ("Beam", 0.3), ("Crystal", 0.25), ("Waterfall", 0.12),
	("Cloth", 0.06))
# Phần màu nền còn ăn nắng của vật phát sáng
EMISSIVE_BASE: float = 0.15
# Màu nền đặt lại: kim loại bóng -> màu mờ, thác và hơi nước dịu xuống. (r, g, b, a) tuyến tính
MATTE: dict[str, tuple[float, float, float, float]] = {
	"TH_Gold": (0.40, 0.31, 0.11, 1.0),
	"TH_Copper": (0.32, 0.17, 0.09, 1.0),
	"TH_Silver": (0.30, 0.35, 0.42, 1.0),
	"TH_Patina": (0.07, 0.24, 0.22, 1.0),
	"TH_WindCloth": (0.16, 0.36, 0.33, 1.0),
	"TH_FireCloth": (0.42, 0.05, 0.03, 1.0),
	"TH_Crystal": (0.30, 0.42, 0.50, 0.8),
	"TH_Waterfall": (0.34, 0.46, 0.55, 0.4),
	"TH_Mist": (0.42, 0.44, 0.50, 0.25),
}

rng: random.Random = random.Random(7)


# ---- Màu, vật liệu ----------------------------------------------------------------------------------------------
def linear(hex_color: str | tuple[float, ...], gain: float = 1.0) -> tuple[float, float, float, float]:
	"""Mã màu sRGB, hoặc bộ ba đã tuyến tính (màu phát sáng) -> màu tuyến tính nhân gain."""
	if not isinstance(hex_color, str):
		return (*(min(c * gain, 1.0) for c in hex_color[:3]), 1.0)
	out = []
	for i in (1, 3, 5):
		c = int(hex_color[i:i + 2], 16) / 255.0
		c = c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
		out.append(min(c * gain, 1.0))
	return (out[0], out[1], out[2], 1.0)


def _shader(mat: bpy.types.Material) -> bpy.types.Node:
	return next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")


def stone_material() -> bpy.types.Material:
	mat = bpy.data.materials.get("TL_Stone") or bpy.data.materials.new("TL_Stone")
	mat.use_nodes = True
	shader = _shader(mat)
	shader.inputs["Roughness"].default_value = 0.9
	nodes = mat.node_tree.nodes
	color = next((n for n in nodes if n.type == "VERTEX_COLOR"), None) or nodes.new("ShaderNodeVertexColor")
	color.layer_name = "Col"
	mat.node_tree.links.new(color.outputs["Color"], shader.inputs["Base Color"])
	return mat


def glow_material() -> bpy.types.Material:
	"""Vật phát sáng: màu đỉnh, không nhận nắng. Độ sáng chỉnh một chỗ ở stone/lowpoly_glow.tres trong Godot."""
	mat = bpy.data.materials.get("TL_Glow") or bpy.data.materials.new("TL_Glow")
	mat.use_nodes = True
	shader = _shader(mat)
	nodes = mat.node_tree.nodes
	color = next((n for n in nodes if n.type == "VERTEX_COLOR"), None) or nodes.new("ShaderNodeVertexColor")
	color.layer_name = "Col"
	mat.node_tree.links.new(color.outputs["Color"], shader.inputs["Base Color"])
	mat.node_tree.links.new(color.outputs["Color"], shader.inputs["Emission Color"])
	shader.inputs["Emission Strength"].default_value = 0.6
	return mat


# ---- Ánh sáng nung sẵn vào màu đỉnh: tốn 0 lệnh vẽ, thay cho đèn và bóng tiếp xúc ---------------------------------
def pool(p: Vector) -> float:
	"""Quầng sáng quanh quả cầu và trước mỗi cổng: kéo mắt về nơi quan trọng."""
	r = math.hypot(p.x, p.y)
	gain = 0.90 + 0.34 * math.exp(-((r / 11.5) ** 2))
	for angle in SECTORS.values():
		d = (Vector((p.x, p.y, 0.0)) - polar(angle, PLATFORM_RADIUS - 2.5)).length
		gain += 0.14 * math.exp(-((d / 4.5) ** 2))
	return gain


def floor_light(p: Vector) -> float:
	return pool(p)


def wall_light(p: Vector) -> float:
	"""Khối đứng: chân tối (bóng tiếp xúc), phần buông dưới mép sân tối dần xuống vực."""
	if p.z < -0.02:
		return max(0.42, 0.92 + p.z * 0.2)
	return pool(p) * (0.74 + 0.26 * min(p.z / 0.7, 1.0)) if p.z > 0.02 else pool(p)


# ---- Hình học ---------------------------------------------------------------------------------------------------
def polar(angle_deg: float, radius: float, z: float = 0.0) -> Vector:
	a = math.radians(angle_deg)
	return Vector((math.cos(a) * radius, math.sin(a) * radius, z))


def frame_at(angle_deg: float, radius: float, z: float = 0.0) -> Matrix:
	"""Hệ toạ độ tại một điểm trên vòng tròn: x = tiếp tuyến, y = hướng ra ngoài, z = lên."""
	return Matrix.Translation(polar(angle_deg, radius, z)) @ Matrix.Rotation(math.radians(angle_deg - 90.0), 4, "Z")


class Kit:
	"""Gom nhiều khối vào một mesh, tô màu theo mặt: mặt trên sáng, cạnh vát sáng hơn, mặt hông trầm hơn."""

	EDGE_GAIN: float = 1.22
	SIDE_GAIN: float = 0.86

	def __init__(self) -> None:
		self.bm = bmesh.new()
		self.layer = self.bm.loops.layers.float_color.new("Col")
		# Độ đậm nhạt nhân vào khối đang dựng
		self.tone = 1.0

	def face(self, points: list[Vector], color: tuple[float, float, float, float], inside: Vector) -> None:
		"""inside = một điểm trong lòng khối: mặt luôn quay ra ngoài. Mặt lật ngược thì Blender vẫn vẽ nhưng Godot bỏ, thành lỗ."""
		center = sum(points, Vector()) / len(points)
		normal = Vector()
		for i, p in enumerate(points):
			q = points[(i + 1) % len(points)]
			normal += (p - center).cross(q - center)
		if normal.dot(center - inside) < 0.0:
			points = list(reversed(points))
		face = self.bm.faces.new([self.bm.verts.new(p) for p in points])
		for loop in face.loops:
			loop[self.layer] = (color[0] * self.tone, color[1] * self.tone, color[2] * self.tone, 1.0)

	def prism(self, poly: list[tuple[float, float]], z0: float, z1: float, color: str, chamfer: float = 0.06,
			xf: Matrix | None = None, top_scale: float = 1.0, bottom: bool = False) -> None:
		"""Khối đứng từ đa giác lồi (ngược chiều kim đồng hồ), vát mép trên. top_scale < 1: thon dần lên.
		Mặc định bỏ mặt đáy: camera luôn nhìn từ trên xuống nên không bao giờ thấy."""
		m = xf or Matrix.Identity(4)
		cx = sum(p[0] for p in poly) / len(poly)
		cy = sum(p[1] for p in poly) / len(poly)
		shoulder = [(cx + (x - cx) * top_scale, cy + (y - cy) * top_scale) for x, y in poly]
		low = [m @ Vector((x, y, z0)) for x, y in poly]
		mid = [m @ Vector((x, y, z1 - chamfer)) for x, y in shoulder]
		n = len(poly)
		core = sum(low + mid, Vector()) / (2 * n)
		for i in range(n):
			j = (i + 1) % n
			self.face([low[i], low[j], mid[j], mid[i]], linear(color, self.SIDE_GAIN), core)
		top = mid
		if chamfer > 0.0:
			top = [m @ Vector((x, y, z1)) for x, y in inset(shoulder, chamfer)]
			for i in range(n):
				j = (i + 1) % n
				self.face([mid[i], mid[j], top[j], top[i]], linear(color, self.EDGE_GAIN), core)
		self.face(top, linear(color), core)
		if bottom:
			self.face(list(reversed(low)), linear(color, 0.7), core)

	def box(self, size: tuple[float, float, float], center: tuple[float, float, float], color: str,
			chamfer: float = 0.06, xf: Matrix | None = None, top_scale: float = 1.0) -> None:
		"""center = tâm đáy."""
		hx, hy = size[0] * 0.5, size[1] * 0.5
		x, y, z = center
		self.prism([(x - hx, y - hy), (x + hx, y - hy), (x + hx, y + hy), (x - hx, y + hy)], z, z + size[2], color,
			chamfer, xf, top_scale)

	def ngon(self, sides: int, radius: float, z0: float, z1: float, color: str, chamfer: float = 0.08,
			xf: Matrix | None = None, top_scale: float = 1.0, turn: float = 0.0) -> None:
		poly = [(math.cos(math.tau * (i + turn) / sides) * radius, math.sin(math.tau * (i + turn) / sides) * radius)
			for i in range(sides)]
		self.prism(poly, z0, z1, color, chamfer, xf, top_scale)

	def spike(self, sides: int, radius: float, height: float, color: str, xf: Matrix, belly: float = 0.3,
			root: float = 0.7) -> None:
		"""Mũi nhọn nhiều cạnh: phình ở belly rồi nhọn lên đỉnh (tinh thể, sừng, chóp)."""
		def ring(r: float, z: float) -> list[Vector]:
			return [xf @ Vector((math.cos(math.tau * i / sides) * r, math.sin(math.tau * i / sides) * r, z))
				for i in range(sides)]
		low, mid, tip = ring(radius * root, 0.0), ring(radius, height * belly), xf @ Vector((0, 0, height))
		core = (sum(mid, Vector()) / sides) * 0.8 + tip * 0.2
		for i in range(sides):
			j = (i + 1) % sides
			if belly > 0.0:
				self.face([low[i], low[j], mid[j], mid[i]], linear(color, 0.85), core)
			self.face([mid[i], mid[j], tip], linear(color, 1.0 if i % 2 else 1.18), core)
		self.face(list(reversed(low)), linear(color, 0.7), core)

	def fan(self, r0: float, r1: float, a0: float, a1: float, z1: float, color: str, z0: float = Z_BASE,
			chamfer: float = 0.045, gap: float = 0.06, xf: Matrix | None = None, outer_wall: bool = True) -> None:
		"""Phiến hình quạt cong thật ở cả hai mép, vát cạnh, khe đều tính bằng mét.
		Vách trong và vách hai đầu nằm sâu trong khe hẹp nên không dựng; outer_wall = vách ngoài (mép sân, bậc bệ)."""
		m = xf or Matrix.Identity(4)
		parts = max(1, round(math.radians(a1 - a0) * r1 / CHORD))
		half = gap * 0.5

		def arc(radius: float, margin: float, z: float) -> list[Vector]:
			pad = math.degrees(margin / radius)
			return [m @ polar(a0 + pad + (a1 - a0 - 2 * pad) * k / parts, radius, z) for k in range(parts + 1)]

		out_low = arc(r1 - half, half, z0)
		in_mid, out_mid = arc(r0 + half, half, z1 - chamfer), arc(r1 - half, half, z1 - chamfer)
		in_top, out_top = arc(r0 + half + chamfer, half + chamfer, z1), arc(r1 - half - chamfer, half + chamfer, z1)
		side, edge, top = linear(color, self.SIDE_GAIN), linear(color, self.EDGE_GAIN), linear(color)
		for k in range(parts):
			n = k + 1
			core = (in_mid[k] + out_mid[n]) * 0.5 - Vector((0, 0, 0.5 * (z1 - z0)))
			self.face([in_top[k], out_top[k], out_top[n], in_top[n]], top, core)
			self.face([out_mid[k], out_mid[n], out_top[n], out_top[k]], edge, core)
			self.face([in_mid[k], in_mid[n], in_top[n], in_top[k]], edge, core)
			if outer_wall:
				self.face([out_low[k], out_low[n], out_mid[n], out_mid[k]], side, core)
		core = (in_mid[0] + out_mid[-1]) * 0.5 - Vector((0, 0, 0.5 * (z1 - z0)))
		for k in (0, -1):
			self.face([in_mid[k], out_mid[k], out_top[k], in_top[k]], edge, core)

	def hoop(self, major: float, width: float, depth: float, color: str, xf: Matrix, segments: int = 24) -> None:
		"""Vòng dày tiết diện chữ nhật vát, ít đoạn: mỗi đoạn một mặt phẳng, hai sắc độ xen kẽ."""
		c = min(width, depth) * 0.28
		w, d = width * 0.5, depth * 0.5
		profile = [(d, -w + c), (d, w - c), (d - c, w), (-d + c, w), (-d, w - c), (-d, -w + c), (-d + c, -w), (d - c, -w)]
		rings = []
		for i in range(segments):
			a = math.tau * i / segments
			rings.append([xf @ Vector((math.cos(a) * (major + p), math.sin(a) * (major + p), q)) for p, q in profile])
		for i in range(segments):
			a, b = rings[i], rings[(i + 1) % segments]
			core = (sum(a, Vector()) + sum(b, Vector())) / (2 * len(profile))
			for k in range(len(profile)):
				n = (k + 1) % len(profile)
				gain = (1.2 if k % 2 else 1.0) * (1.0 if i % 2 else 0.92)
				self.face([a[k], b[k], b[n], a[n]], linear(color, gain), core)

	def rock(self, center: Vector, radius: float, depth: float, sides: int, rings: int = 4) -> None:
		"""Đáy đá treo: các vòng méo thu nhỏ dần, mặt tam giác lệch màu theo độ cao."""
		levels = []
		core = center + Vector((0, 0, -depth * 0.35))
		for j in range(rings + 1):
			t = j / rings
			r = radius * (1.0 - t) ** 0.75
			ring = []
			for i in range(sides):
				jitter = 1.0 if j == 0 else 1.0 + rng.uniform(-0.16, 0.14)
				a = math.tau * (i + (0.5 if j % 2 else 0.0)) / sides
				z = -depth * t + (0.0 if j == 0 else rng.uniform(-0.05, 0.05) * depth)
				ring.append(center + Vector((math.cos(a) * r * jitter, math.sin(a) * r * jitter, z)))
			levels.append(ring if j < rings else [center + Vector((0, 0, -depth))] * sides)
		self.face(levels[0], linear(ROCK_TOP), core)
		for j in range(rings):
			t = (j + 0.5) / rings
			for i in range(sides):
				k = (i + 1) % sides
				up, low = levels[j], levels[j + 1]
				quads = ([up[i], low[i], up[k]], [up[k], low[i], low[k]]) if j % 2 == 0 else (
					[up[i], low[i], low[k]], [up[i], low[k], up[k]])
				for tri in quads:
					if (tri[0] - tri[1]).length < 1e-4 or (tri[1] - tri[2]).length < 1e-4 or (tri[2] - tri[0]).length < 1e-4:
						continue
					self.face(tri, blend(ROCK_TOP, ROCK_LOW, t, rng.uniform(0.88, 1.14)), core)

	def finish(self, name: str, mat: bpy.types.Material, coll: bpy.types.Collection,
			light: Callable[[Vector], float] | None = None) -> bpy.types.Object:
		"""light: ánh sáng nung sẵn theo vị trí đỉnh, nhân vào màu."""
		if light is not None:
			for face in self.bm.faces:
				for loop in face.loops:
					gain = light(loop.vert.co)
					c = loop[self.layer]
					loop[self.layer] = (min(c[0] * gain, 1.0), min(c[1] * gain, 1.0), min(c[2] * gain, 1.0), 1.0)
		mesh = bpy.data.meshes.new(name)
		self.bm.to_mesh(mesh)
		self.bm.free()
		# Phải chọn là màu đang dùng thì glTF mới xuất COLOR_0; thiếu nó cả đền trắng tinh
		mesh.color_attributes.active_color = mesh.color_attributes["Col"]
		mesh.color_attributes.render_color_index = 0
		mesh.materials.append(mat)
		obj = bpy.data.objects.new(name, mesh)
		coll.objects.link(obj)
		return obj


def blend(top: str, low: str, t: float, gain: float) -> tuple[float, float, float, float]:
	a, b = linear(top), linear(low)
	return (*(min((a[i] + (b[i] - a[i]) * t) * gain, 1.0) for i in range(3)), 1.0)


def inset(poly: list[tuple[float, float]], amount: float) -> list[tuple[float, float]]:
	"""Thu đa giác lồi vào trong đúng amount mét ở mọi cạnh (không phải thu theo tỉ lệ)."""
	n = len(poly)
	out = []
	for i in range(n):
		p0, p1, p2 = Vector(poly[i - 1]), Vector(poly[i]), Vector(poly[(i + 1) % n])
		d0, d1 = (p1 - p0).normalized(), (p2 - p1).normalized()
		n0, n1 = Vector((-d0.y, d0.x)), Vector((-d1.y, d1.x))
		bis = n0 + n1
		out.append(tuple(p1 + bis * (amount / max(1.0 + n0.dot(n1), 0.2))))
	return out


# ---- Sân, lan can, cầu thang -------------------------------------------------------------------------------------
def rail_gaps() -> list[tuple[float, float]]:
	gaps = []
	for angle in list(SECTORS.values()) + [SOUTH_ANGLE]:
		half = GATE_HALF_WIDTH if angle != SOUTH_ANGLE else STAIR_HALF_WIDTH
		half_deg = math.degrees(half / PLATFORM_RADIUS)
		gaps.append(((angle - half_deg) % 360.0, (angle + half_deg) % 360.0))
	return sorted(gaps)


def slab_ring(kit: Kit, r0: float, r1: float, count: int, turn: float, color: str) -> None:
	"""Một vòng phiến cùng tông, mỗi phiến lệch rất nhẹ (mắt thấy là đá thật, không thấy ô vá)."""
	step = 360.0 / count
	for k in range(count):
		kit.tone = rng.uniform(*SLAB_TONE)
		kit.fan(r0, r1, turn + k * step, turn + (k + 1) * step, 0.0, color, outer_wall=False)
	kit.tone = 1.0


def block_course(kit: Kit, r0: float, r1: float, z0: float, z1: float, color: str, jitter: float, chamfer: float,
		xf: Matrix | None = None, span: tuple[float, float] = (4.4, 8.4)) -> None:
	"""Một hàng khối đá mép sân dài ngắn, lồi lõm không đều. jitter = độ lồi lõm tối đa (m)."""
	angles = [0.0]
	while angles[-1] < 360.0:
		angles.append(angles[-1] + rng.uniform(*span))
	scale = 360.0 / angles[-1]
	angles = [a * scale for a in angles]
	for a0, a1 in zip(angles, angles[1:]):
		middle = (a0 + a1) * 0.5
		# Trước cầu thang không được lồi ra, kẻo đè lên bậc đầu
		at_stairs = xf is None and abs(middle - SOUTH_ANGLE) < 13.0
		out = 0.0 if at_stairs else rng.uniform(-jitter, jitter)
		kit.tone = rng.uniform(0.92, 1.07)
		kit.fan(r0, r1 + out, a0, a1, z1 - (0.0 if at_stairs else rng.uniform(0.0, 0.03)), color, z0, chamfer, 0.07, xf)
	kit.tone = 1.0


def star_point(kit: Kit, angle: float, r_base: float, r_tip: float, half_deg: float) -> None:
	"""Một cánh sao khảm: hai nửa sáng / tối như la bàn chạm nổi, cao hơn mặt phiến 4 cm."""
	tip, back = polar(angle, r_tip, Z_INLAY), polar(angle, r_base - 0.25, Z_INLAY)
	core = polar(angle, (r_base + r_tip) * 0.5, -1.0)
	for side, color in ((-1, LIGHT), (1, BAND)):
		wing = polar(angle + side * half_deg, r_base + 0.35, Z_INLAY)
		kit.face([back, wing, tip], linear(color), core)
		low = [Vector((p.x, p.y, 0.0)) for p in (back, wing, tip)]
		top = [back, wing, tip]
		for i, j in ((0, 1), (1, 2)):
			kit.face([low[i], low[j], top[j], top[i]], linear(color, 0.7), core + Vector((0, 0, 1.02)))


def build_platform(coll: bpy.types.Collection, stone: bpy.types.Material) -> None:
	base = Kit()
	base.ngon(48, PLATFORM_RADIUS - 0.2, -0.95, Z_BASE, GROOVE, 0.0)
	# Lõi tối sau các hàng đá mép sân: nhìn qua khe thấy bóng tối, không thấy trời
	base.ngon(48, PLATFORM_RADIUS - 0.6, -2.5, -0.95, GROOVE, 0.0)
	base.finish("Platform_Base", stone, coll, floor_light)

	floor = Kit()
	slab_ring(floor, DAIS_RADIUS + 0.45, DAIS_RADIUS + 1.3, 24, 0.0, BAND)
	slab_ring(floor, DAIS_RADIUS + 1.3, 14.5, 16, 11.25, FIELD)
	slab_ring(floor, 14.5, 15.5, 32, 0.0, BAND)
	slab_ring(floor, 15.5, 20.2, 24, 7.5, STONE)
	slab_ring(floor, 20.2, 22.5, 24, 0.0, FIELD)
	slab_ring(floor, 22.5, 26.3, 32, 5.625, STONE)
	floor.finish("Platform_Floor", stone, coll, floor_light)

	# Hoa văn khảm: sao la bàn quanh bệ (hướng chính dài, hướng phụ ngắn; bốn hướng chéo nhường cho mạch năng lượng)
	inlay = Kit()
	for k in range(4):
		star_point(inlay, k * 90.0, DAIS_RADIUS + 1.6, 14.1, 11.4)
	for k in range(8):
		star_point(inlay, 22.5 + k * 45.0, DAIS_RADIUS + 1.6, 11.6, 10.8)
	# Dải ô thoi nối đuôi nhau, chừa chỗ mạch năng lượng đi qua
	for k in range(48):
		a = 3.75 + k * 7.5
		if any(abs(a - angle % 360.0) < 5.0 for angle in SECTORS.values()):
			continue
		inlay.prism([(-1.3, 0.0), (0.0, -0.68), (1.3, 0.0), (0.0, 0.68)], 0.0, Z_INLAY, LIGHT, 0.03, frame_at(a, 21.35))
	inlay.finish("Platform_Inlay", stone, coll, floor_light)

	rim = Kit()
	block_course(rim, 26.3, PLATFORM_RADIUS + 0.45, -0.95, 0.0, LIGHT, 0.12, 0.13)
	block_course(rim, 26.3, PLATFORM_RADIUS + 0.15, -1.75, -0.98, STONE, 0.12, 0.08)
	block_course(rim, 26.3, PLATFORM_RADIUS - 0.25, -2.5, -1.78, FIELD, 0.15, 0.08)
	rim.finish("Platform_Rim", stone, coll, wall_light)

	under = Kit()
	under.rock(Vector((0, 0, -2.35)), PLATFORM_RADIUS - 0.8, 23.0, 18, 5)
	under.finish("Platform_Underside", stone, coll)

	rails = Kit()
	gaps = rail_gaps()
	for i, (_lo, hi) in enumerate(gaps):
		start, end = hi, gaps[(i + 1) % len(gaps)][0]
		span = (end - start) % 360.0
		count = max(1, round(span / 9.5))
		angles = [start + span * k / count for k in range(count + 1)]
		for k, a in enumerate(angles):
			rail_post(rails, frame_at(a, RAIL_RADIUS), 1.15 if k in (0, count) else 1.0)
		for a, b in zip(angles, angles[1:]):
			rail_span(rails, polar(a, RAIL_RADIUS), polar(b, RAIL_RADIUS))
	rails.finish("Platform_Balustrade", stone, coll, wall_light)


def rail_post(kit: Kit, xf: Matrix, scale: float = 1.0) -> None:
	"""Trụ vuông có chân, mũ dày và chóp thấp: cùng một màu đá với lan can."""
	size = 0.72 * scale
	kit.box((size + 0.14, size + 0.14, 0.3), (0, 0, 0), STONE, 0.06, xf)
	kit.box((size, size, RAIL_HEIGHT - 0.35), (0, 0, 0.29), LIGHT, 0.0, xf, 0.94)
	kit.box((size + 0.2, size + 0.2, 0.24), (0, 0, RAIL_HEIGHT), LIGHT, 0.08, xf)
	kit.box((size, size, 0.2), (0, 0, RAIL_HEIGHT + 0.24), STONE, 0.0, xf, 0.35)


def rail_span(kit: Kit, a: Vector, b: Vector) -> None:
	"""Một nhịp lan can: bờ thấp, hàng con tiện thon một khúc, tay vịn dày."""
	d = b - a
	xf = Matrix.Translation((a + b) * 0.5) @ Matrix.Rotation(math.atan2(d.y, d.x), 4, "Z")
	length = Vector((d.x, d.y)).length - 0.6
	kit.box((length, 0.5, 0.26), (0, 0, 0), STONE, 0.06, xf)
	kit.box((length + 0.1, 0.46, 0.24), (0, 0, RAIL_HEIGHT - 0.24), LIGHT, 0.07, xf)
	count = max(2, round(length / 1.0))
	for k in range(count):
		at = xf @ Matrix.Translation(((k + 0.5) * length / count - length * 0.5, 0, 0.0))
		kit.ngon(5, 0.24, 0.26, RAIL_HEIGHT - 0.24, STONE, 0.0, at, 0.62)


def build_stairs(coll: bpy.types.Collection, stone: bpy.types.Material) -> None:
	kit = Kit()
	steps = 12
	rise, run = STAIR_DROP / steps, STAIR_RUN / steps
	y_top = -PLATFORM_RADIUS + 0.4
	for i in range(steps):
		# Bậc đầu bắt đầu ngay ngoài vành mép sân; mặt bậc sát dưới dốc va chạm
		front = y_top - run * (i + 1)
		back = min(y_top - run * i, -PLATFORM_RADIUS - 0.45)
		if back - front < 0.05:
			continue
		kit.tone = rng.uniform(*SLAB_TONE)
		kit.box((STAIR_HALF_WIDTH * 2 - 0.04, back - front - 0.02, 2.4), (0, (front + back) * 0.5, -rise * i - 0.04 - 2.4),
			STONE, 0.05)
	landing_y = y_top - STAIR_RUN - 3.0
	kit.tone = 1.0
	kit.box((STAIR_HALF_WIDTH * 2 + 2.4, 6.4, 1.6), (0, landing_y, -STAIR_DROP - 1.76), BAND, 0.0)
	for ix in range(3):
		for iy in range(2):
			w, h = (STAIR_HALF_WIDTH * 2 + 1.5) / 3, 5.9 / 2
			kit.tone = rng.uniform(*SLAB_TONE)
			kit.box((w - GAP, h - GAP, 0.16), ((ix - 1) * w, landing_y + (iy - 0.5) * h, -STAIR_DROP - 0.16), STONE, 0.05)
	kit.finish("Stairs_Steps", stone, coll)

	rails = Kit()
	slope = math.atan2(STAIR_DROP, STAIR_RUN)
	length = math.hypot(STAIR_DROP, STAIR_RUN)
	for side in (-1, 1):
		x = side * (STAIR_HALF_WIDTH + 0.25)
		mid = Matrix.Translation((x, -PLATFORM_RADIUS - STAIR_RUN * 0.5, -STAIR_DROP * 0.5)) @ Matrix.Rotation(slope, 4, "X")
		# Bờ thang đặc, tay vịn dày: một khối lớn thay cho nhiều con tiện vụn
		rails.box((0.5, length - 0.7, 3.5), (0, 0, -2.6), STONE, 0.0, mid)
		rails.box((0.66, length - 0.7, 0.28), (0, 0, RAIL_HEIGHT - 0.28), LIGHT, 0.08, mid)
		rail_post(rails, Matrix.Translation((x, -PLATFORM_RADIUS - STAIR_RUN, -STAIR_DROP)), 1.15)
		wall_x = side * (STAIR_HALF_WIDTH + 1.0)
		for k in range(3):
			rail_post(rails, Matrix.Translation((wall_x, landing_y + (k - 1) * 2.8, -STAIR_DROP)))
		for k in range(2):
			rail_span(rails, Vector((wall_x, landing_y + (k - 1) * 2.8, -STAIR_DROP)),
				Vector((wall_x, landing_y + k * 2.8, -STAIR_DROP)))
	for k in range(3):
		w = (STAIR_HALF_WIDTH + 1.0) * 2 / 3
		a = Vector((-(STAIR_HALF_WIDTH + 1.0) + k * w, landing_y - 2.8, -STAIR_DROP))
		rail_span(rails, a, a + Vector((w, 0, 0)))
		if k > 0:
			rail_post(rails, Matrix.Translation(a))
	rails.finish("Stairs_Rails", stone, coll)

	rock = Kit()
	rock.rock(Vector((0, landing_y, -STAIR_DROP - 1.7)), 4.2, 13.0, 9, 4)
	rock.finish("Stairs_Rock", stone, coll)


def build_conduits(coll: bpy.types.Collection, stone: bpy.types.Material) -> None:
	"""Mạch năng lượng: máng đá tối thẳng từ cổng vào bệ, khu đã mở có vạch sáng mảnh. SectorAwaken bật / tắt theo node."""
	r0, r1 = DAIS_RADIUS + 0.55, PLATFORM_RADIUS - 3.4
	trough = Kit()
	for angle in SECTORS.values():
		count = 5
		seg = (r1 - r0) / count
		for k in range(count):
			trough.box((1.1, seg - 0.07, 0.1), (0, 0, -0.06), BAND, 0.03, frame_at(angle, r0 + seg * (k + 0.5)))
	trough.finish("Platform_ConduitTrough", stone, coll, floor_light)
	for element, angle in SECTORS.items():
		kit = Kit()
		kit.box((0.26, r1 - r0 - 0.3, 0.09), (0, 0, 0.0), GLOW[element], 0.0, frame_at(angle, (r0 + r1) * 0.5))
		for r in (15.0, 21.35):
			kit.prism([(-0.62, 0), (0, -0.62), (0.62, 0), (0, 0.62)], 0.0, 0.13, GLOW[element], 0.0, frame_at(angle, r))
		kit.finish(f"Conduit_{element}", glow_material(), coll)


# ---- Bệ và quả cầu thiên văn --------------------------------------------------------------------------------------
def build_center(coll: bpy.types.Collection, stone: bpy.types.Material) -> None:
	dais = Kit()
	sides = 16
	for radius, z0, z1, color in ((DAIS_RADIUS + 0.05, 0.0, 0.5, STONE), (DAIS_RADIUS - 1.3, 0.5, 1.0, FIELD),
			(DAIS_RADIUS - 2.6, 1.0, 1.4, STONE)):
		dais.ngon(32, radius - 0.12, z0 - 0.02, z1 - 0.06, GROOVE, 0.0)
		inner = max(radius - 1.7, 0.4)
		for k in range(sides):
			a0 = 360.0 * (k + 0.5) / sides
			dais.tone = rng.uniform(*SLAB_TONE)
			dais.fan(inner, radius, a0, a0 + 360.0 / sides, z1, color, z0, 0.1, 0.06)
		dais.tone = 1.0
	dais.finish("Center_Dais", stone, coll, wall_light)

	pedestal = Kit()
	pedestal.ngon(12, 1.7, 1.36, 1.9, STONE, 0.12)
	pedestal.ngon(12, 1.25, 1.9, 2.2, BRONZE_DARK, 0.08)
	pedestal.ngon(12, 0.95, 2.2, 4.3, BRONZE, 0.0, top_scale=0.6)
	pedestal.ngon(12, 1.0, 4.3, 4.62, BRONZE_LIGHT, 0.1)
	pedestal.ngon(12, 0.42, 4.62, 6.7, BRONZE_DARK, 0.0, top_scale=0.7)
	pedestal.finish("Center_Pedestal", stone, coll)

	# Lõi: viên đá nhiều mặt sáng ấm như ngọn đèn, mỗi mặt một sắc; không ăn nắng nên không cháy trắng
	ball = bmesh.new()
	bmesh.ops.create_icosphere(ball, subdivisions=2, radius=1.75)
	core = Kit()
	middle = Vector((0, 0, CORE_Z))
	for k, face in enumerate(ball.faces):
		up = face.normal.z * 0.5 + 0.5
		tint = tuple(CORE_LOW[i] + (CORE_HIGH[i] - CORE_LOW[i]) * up for i in range(3))
		core.tone = 0.88 + 0.16 * ((k * 7 + k // 5) % 4) / 3.0
		core.face([v.co + middle for v in face.verts], (*tint, 1.0), middle)
	ball.free()
	core.finish("Center_Core", glow_material(), coll)

	at = Matrix.Translation((0, 0, CORE_Z))
	frame = Kit()
	quarter = math.pi / 2
	frame.hoop(6.2, 0.5, 0.5, BRONZE, at @ Matrix.Rotation(quarter, 4, "X"), 24)
	frame.hoop(6.2, 0.4, 0.3, BRONZE, at @ Matrix.Rotation(quarter, 4, "X") @ Matrix.Rotation(quarter, 4, "Y"), 24)
	frame.hoop(6.24, 0.42, 0.62, BRONZE_DARK, at, 24)
	frame.finish("Center_Frame", stone, coll)

	rings = Kit()
	for major, tilt, turn, width, color in ((5.0, 28.0, 10.0, 0.34, BRONZE_LIGHT), (4.25, -48.0, 65.0, 0.3, BRONZE),
			(3.5, 62.0, 130.0, 0.28, BRONZE_LIGHT), (2.8, 15.0, 200.0, 0.24, BRONZE)):
		xf = at @ Matrix.Rotation(math.radians(turn), 4, "Z") @ Matrix.Rotation(math.radians(tilt), 4, "X")
		rings.hoop(major, width, width * 0.8, color, xf, 20)
	rings.finish("Center_Rings", stone, coll)

	for element, angle in SECTORS.items():
		gem = Kit()
		xf = frame_at(angle, 6.3, CORE_Z)
		gem.spike(6, 0.55, 0.85, GLOW[element], xf, 0.0, 1.0)
		gem.spike(6, 0.55, 0.85, GLOW[element], xf @ Matrix.Rotation(math.pi, 4, "X"), 0.0, 1.0)
		gem.finish(f"Center_Gem_{element}", glow_material(), coll)


# ---- Cổng khu, cầu, đảo -------------------------------------------------------------------------------------------
# Bốn cổng chung một khung đá; mỗi khu MỘT biểu tượng lớn trên đỉnh, đọc được từ xa. Gốc: giữa đỉnh xà
def crest_wind(kit: Kit, top: Matrix, accent: str) -> None:
	"""Gió: đôi cánh xoè, mỗi bên ba lông lớn."""
	for side in (-1, 1):
		for k, (lean, size) in enumerate(((32.0, 3.1), (56.0, 3.3), (80.0, 2.9))):
			feather = top @ Matrix.Translation((side * 0.55, 0.12 * (k - 1), 0.25)) @ Matrix.Rotation(
				math.radians(side * lean), 4, "Y") @ Matrix.Diagonal((1.0, 0.42, 1.0, 1.0))
			kit.tone = 1.12 - 0.14 * k
			kit.spike(6, 0.62, size, accent, feather, 0.62, 0.45)


def crest_fire(kit: Kit, top: Matrix, accent: str) -> None:
	"""Lửa: một ngọn lửa đá, giữa cao hai bên thấp dần."""
	for x, height, radius, lean, tone in ((0.0, 3.2, 0.85, 0.0, 1.2), (0.85, 2.3, 0.68, 14.0, 1.0), (-0.85, 2.3, 0.68, -14.0, 1.0),
			(1.65, 1.45, 0.52, 28.0, 0.82), (-1.65, 1.45, 0.52, -28.0, 0.82)):
		kit.tone = tone
		kit.spike(6, radius, height, accent, top @ Matrix.Translation((x, 0, -0.05)) @ Matrix.Rotation(math.radians(lean), 4,
			"Y") @ Matrix.Diagonal((1.0, 0.7, 1.0, 1.0)), 0.3, 0.72)


def crest_ice(kit: Kit, top: Matrix, accent: str) -> None:
	"""Băng: cụm tinh thể đầu vát, giữa cao."""
	for x, height, radius, lean, tone in ((0.0, 3.3, 0.72, 0.0, 1.12), (0.8, 2.4, 0.56, 24.0, 0.96), (-0.8, 2.4, 0.56, -24.0, 1.04),
			(1.5, 1.6, 0.44, 48.0, 0.86), (-1.5, 1.6, 0.44, -48.0, 0.92)):
		kit.tone = tone
		kit.spike(6, radius, height, accent, top @ Matrix.Translation((x, 0, -0.1)) @ Matrix.Rotation(math.radians(lean), 4,
			"Y"), 0.72, 0.8)


def crest_thunder(kit: Kit, top: Matrix, accent: str) -> None:
	"""Sét: một tia chớp lớn dựng đứng."""
	# Xoay cho mặt tia chớp nhìn về camera (phía nam), không thì chỉ thấy cạnh mỏng
	facing = Matrix.Rotation(math.radians(90.0 - SECTORS["thunder"]), 4, "Z")
	bolt = top @ facing @ Matrix.Translation((0, 0.3, -0.1)) @ Matrix.Rotation(math.pi / 2, 4, "X") @ Matrix.Diagonal((1.35, 1.1, 1, 1))
	kit.tone = 1.1
	kit.prism([(-0.75, 1.3), (0.3, 1.3), (1.0, 3.1), (0.1, 3.1)], 0.0, 0.6, accent, 0.1, bolt)
	kit.prism([(-0.35, 0.0), (0.85, 1.8), (-0.12, 1.8)], 0.04, 0.56, accent, 0.1, bolt)


# Đỉnh biểu tượng phải thấp hơn nhãn tên khu (Label trong temple_zone_gate.tscn, cao 10.4)
CREST_SCALE: float = 0.85
CRESTS = {"wind": crest_wind, "fire": crest_fire, "ice": crest_ice, "thunder": crest_thunder}


def build_gate(element: str, coll: bpy.types.Collection, stone: bpy.types.Material) -> None:
	angle = SECTORS[element]
	xf = frame_at(angle, PLATFORM_RADIUS - 0.3)
	main, accent = GATE_STONE[element]
	kit = Kit()
	for side in (-1, 1):
		at = xf @ Matrix.Translation((side * (GATE_HALF_WIDTH - 0.5), 0, 0))
		kit.tone = 0.9
		kit.box((1.72, 1.72, 0.6), (0, 0, 0.02), main, 0.12, at)
		# Trụ xếp từ ba khối đá lệch nhẹ (trụ va chạm rộng 1.4)
		z = 0.62
		for height, size in ((2.0, 1.44), (1.75, 1.36), (1.6, 1.42)):
			kit.tone = rng.uniform(0.94, 1.08)
			kit.box((size, size, height - 0.05), (0, 0, z), main, 0.09, at)
			z += height
	kit.tone = 0.8
	kit.box((GATE_HALF_WIDTH * 2 + 0.5, 1.2, 0.8), (0, 0, 6.0), main, 0.0, xf)
	for x, width, tall in ((-2.85, 1.75, 0.95), (-1.38, 1.1, 0.88), (1.38, 1.1, 0.88), (2.85, 1.75, 0.95)):
		kit.tone = rng.uniform(0.95, 1.1)
		kit.box((width - 0.06, 1.62, tall), (x, 0, 5.98), main, 0.1, xf)
	kit.tone = 1.12
	kit.box((1.6, 1.9, 1.3), (0, 0, 5.85), main, 0.14, xf, 1.12)
	CRESTS[element](kit, xf @ Matrix.Translation((0, 0, 7.05)) @ Matrix.Scale(CREST_SCALE, 4), accent)
	kit.finish(f"Gate_{element}", stone, coll, wall_light)

	glyph = Kit()
	keystone = xf @ Matrix.Translation((0, -1.0, 6.5))
	for flip in (0.0, math.pi):
		glyph.spike(4, 0.34, 0.5, GLOW[element], keystone @ Matrix.Rotation(flip, 4, "X"), 0.0, 1.0)
	glyph.finish(f"Gate_{element}_Glyph", glow_material(), coll)

	veil = Kit()
	veil.box((GATE_HALF_WIDTH * 2 - 1.9, 0.12, 5.9), (0, 0, 0.1), GROOVE, 0.0, xf)
	veil.finish(f"Gate_{element}_Veil", bpy.data.materials["TH_Veil"], coll)


def build_bridge(element: str, coll: bpy.types.Collection, stone: bpy.types.Material) -> None:
	"""Cầu từ ngoài cổng ra đảo cung điện (chỉ để nhìn): phiến lát to, bờ đá khối dài ngắn, sườn đỡ thon."""
	angle = SECTORS[element]
	start, end = PLATFORM_RADIUS + 0.6, PALACE_DISTANCE[element] - ISLE_RADIUS - 0.35
	kit = Kit()
	count = max(2, round((end - start) / 3.0))
	seg = (end - start) / count
	for k in range(count):
		kit.tone = rng.uniform(*SLAB_TONE)
		kit.box((GATE_HALF_WIDTH * 2 - 1.1, seg - 0.07, 0.6), (0, 0, -0.64), STONE, 0.06, frame_at(angle, start + seg * (k + 0.5)))
	mid = frame_at(angle, (start + end) * 0.5)
	kit.tone = 1.0
	kit.box((GATE_HALF_WIDTH * 2 + 0.02, end - start, 0.95), (0, 0, -1.6), BAND, 0.0, mid)
	under = mid @ Matrix.Translation((0, 0, -1.6)) @ Matrix.Rotation(math.pi, 4, "X")
	kit.box((GATE_HALF_WIDTH * 1.5, end - start - 1.0, 1.9), (0, 0, 0), FIELD, 0.0, under, 0.55)
	for side in (-1, 1):
		# Lõi tối chạy suốt trong bờ đá: khe giữa hai khối thấy bóng tối, không lọt mây sáng
		kit.tone = 1.0
		kit.box((0.3, end - start - 0.4, 0.76), (side * (GATE_HALF_WIDTH - 0.28), 0, -0.64), GROOVE, 0.0, mid)
		r = start
		while r < end - 0.05:
			length = min(rng.uniform(1.2, 2.3), end - r)
			if end - r - length < 0.7:
				length = end - r
			kit.tone = rng.uniform(0.92, 1.07)
			kit.box((0.62, length - 0.06, 0.85 + rng.uniform(-0.05, 0.08)), (side * (GATE_HALF_WIDTH - 0.28), 0, -0.6), LIGHT, 0.1,
				frame_at(angle, r + length * 0.5))
			r += length
	kit.finish(f"{element.capitalize()}_Bridge", stone, coll, wall_light)


def build_isle(element: str, coll: bpy.types.Collection, stone: bpy.types.Material) -> None:
	c = polar(SECTORS[element], PALACE_DISTANCE[element])
	at = Matrix.Translation(c)
	kit = Kit()
	kit.ngon(32, ISLE_RADIUS - 0.6, -1.6, -0.1, FIELD, 0.0, at)
	block_course(kit, ISLE_RADIUS - 1.1, ISLE_RADIUS + 0.2, -0.95, -0.02, LIGHT, 0.1, 0.12, at, (14.0, 24.0))
	block_course(kit, ISLE_RADIUS - 1.1, ISLE_RADIUS - 0.05, -1.75, -0.98, STONE, 0.1, 0.08, at, (14.0, 24.0))
	kit.finish(f"{element.capitalize()}_Isle", stone, coll, wall_light)
	rock = Kit()
	rock.rock(c + Vector((0, 0, -1.7)), ISLE_RADIUS - 0.5, 17.0, 11, 4)
	rock.finish(f"{element.capitalize()}_IsleRock", stone, coll)


# ---- Ghép, xuất ---------------------------------------------------------------------------------------------------
KEEP_FROM_BLEND: tuple[str, ...] = ("Sector_Wind", "Sector_Fire", "Sector_Ice", "Sector_Thunder", "Collision")
GROUPS: dict[str, tuple[str, ...]] = {
	"platform/temple_platform.gltf": ("Platform", "Stairs", "Conduits", "Collision"),
	"center/temple_center.gltf": ("Center",),
	"palaces/palace_wind.gltf": ("Sector_Wind",),
	"palaces/palace_fire.gltf": ("Sector_Fire",),
	"palaces/palace_ice.gltf": ("Sector_Ice",),
	"palaces/palace_thunder.gltf": ("Sector_Thunder",),
}


def _scene() -> bpy.types.Scene:
	"""Scene riêng, dựng lại từ đầu mỗi lần chạy; không đụng scene khác trong file."""
	old = bpy.data.scenes.get(SCENE_NAME)
	if old is not None:
		for obj in list(old.collection.all_objects):
			bpy.data.objects.remove(obj, do_unlink=True)
		for coll in list(old.collection.children_recursive):
			bpy.data.collections.remove(coll)
		bpy.data.orphans_purge(do_recursive=True)
	scene = old or bpy.data.scenes.new(SCENE_NAME)
	if bpy.context.window is not None:
		bpy.context.window.scene = scene
	return scene


def tame_materials(path: str) -> None:
	"""Chỉnh vật liệu cũ ngay trong .gltf (cả backdrop: chỉ đổi vật liệu, không đụng hình mây)."""
	with open(path, encoding="utf-8") as file:
		data = json.load(file)
	for mat in data.get("materials", []):
		name = mat["name"]
		pbr = mat.setdefault("pbrMetallicRoughness", {})
		level = next((value for key, value in EMISSION_LEVEL if key in name), None)
		if not name.startswith("TH_") or (level is None and name not in MATTE) or mat.get("extras", {}).get("tamed"):
			continue
		base = pbr.get("baseColorFactor", [1.0, 1.0, 1.0, 1.0])
		if level is not None:
			glow = mat.get("emissiveFactor", base[:3])
			peak = max(max(glow), 1e-4)
			mat["emissiveFactor"] = [c / peak * level for c in glow]
			mat.get("extensions", {}).pop("KHR_materials_emissive_strength", None)
			base = [c * EMISSIVE_BASE for c in base[:3]] + [base[3]]
		pbr["baseColorFactor"] = list(MATTE.get(name, base))
		pbr["metallicFactor"] = 0.0
		pbr["roughnessFactor"] = 0.9
		if not mat.get("extensions", True):
			del mat["extensions"]
		mat["extras"] = {"tamed": True}
	# Godot chỉ so file .gltf: đổi màu / đỉnh mà .gltf y nguyên thì nó không nạp lại .bin
	with open(os.path.splitext(path)[0] + ".bin", "rb") as file:
		data["asset"]["extras"] = {"bin_md5": hashlib.md5(file.read()).hexdigest()}
	with open(path, "w", encoding="utf-8", newline="\n") as file:
		json.dump(data, file, ensure_ascii=False, separators=(",", ":"), indent="\t")


def build() -> bpy.types.Scene:
	rng.seed(7)
	scene = _scene()
	with bpy.data.libraries.load(os.path.join(HERE, "temple_hub.blend"), link=False) as (source, target):
		target.collections = [name for name in source.collections if name in KEEP_FROM_BLEND]
	colls = {}
	for coll in target.collections:
		scene.collection.children.link(coll)
		colls[coll.name.split(".")[0]] = coll
	for name in ("Platform", "Stairs", "Conduits", "Center"):
		colls[name] = bpy.data.collections.new(name)
		scene.collection.children.link(colls[name])
	stone = stone_material()
	build_platform(colls["Platform"], stone)
	build_stairs(colls["Stairs"], stone)
	build_conduits(colls["Conduits"], stone)
	build_center(colls["Center"], stone)
	for element in SECTORS:
		coll = colls[f"Sector_{element.capitalize()}"]
		title = element.capitalize()
		replaced = (f"Gate_{element}", f"Gate_{element}_Glyph", f"Gate_{element}_Veil", f"{title}_Bridge", f"{title}_Isle",
			f"{title}_IsleRock")
		for obj in list(coll.objects):
			if obj.name.split(".")[0] in replaced:
				# Xoá cả lưới cũ, nếu không lưới mới bị đặt tên kèm .001
				bpy.data.meshes.remove(obj.data, do_unlink=True)
		build_gate(element, coll, stone)
		build_bridge(element, coll, stone)
		build_isle(element, coll, stone)
	return scene


def export() -> None:
	"""Xuất từng cụm, giữ đúng tên file cũ để scene Godot không phải đổi."""
	scene = bpy.data.scenes[SCENE_NAME]
	for rel_path, names in GROUPS.items():
		# Chép ra list: bật / tắt hiển thị làm Blender dựng lại danh sách giữa vòng lặp
		for coll in scene.collection.children:
			coll.hide_viewport = False
			coll.hide_render = False
		objects = list(scene.collection.all_objects)
		for obj in objects:
			obj.hide_viewport = False
		bpy.context.view_layer.update()
		for obj in objects:
			obj.hide_set(False)
			obj.select_set(False)
		count = 0
		for coll in scene.collection.children:
			if coll.name.split(".")[0] in names:
				for obj in coll.all_objects:
					if obj.type == "MESH":
						obj.select_set(True)
						count += 1
		path = os.path.join(OUT_ROOT, rel_path)
		# Không xuất ảnh: mọi vật liệu có ảnh đều đã thay bằng .tres màu phẳng trong Godot
		bpy.ops.export_scene.gltf(filepath=path, export_format="GLTF_SEPARATE", use_selection=True, use_active_scene=True,
			export_apply=True, export_yup=True, export_lights=False, export_cameras=False, export_image_format="NONE",
			export_vertex_color="ACTIVE", export_all_vertex_colors=False)
		with open(path, encoding="utf-8") as file:
			written = len(json.load(file)["nodes"])
		# Khối bị ẩn thì glTF lặng lẽ bỏ qua: thiếu Col_* là nhân vật rơi xuyên sàn
		if written != count:
			raise RuntimeError(f"{rel_path}: xuất {written} khối, cần {count}")
		tame_materials(path)
		print("EXPORTED", rel_path, count, "mesh")
	tame_materials(os.path.join(OUT_ROOT, "backdrop/temple_backdrop.gltf"))


if __name__ == "__main__":
	build()
	export()
