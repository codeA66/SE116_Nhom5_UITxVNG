"""Dựng bộ model Lò Rèn Phượng Hoàng từ kích thước va chạm của scene Pyralon."""

from math import cos, pi, sin, tan
from pathlib import Path
from random import Random

import bmesh
import bpy
import numpy as np
from mathutils import Vector


ASSET_DIR = Path(__file__).resolve().parent.parent
FLOOR_Y = 0.32
WALL_RADIUS = 18.4
OCTAGON_ANGLE = pi / 4
FLOOR_RADIUS = 18.85
TILE_SIZE = 4.0
ENTRANCE_SIDE = 6

# Sáu nét từ đầu lông về gốc trên sơ đồ 1280×720, rộng tối đa tính theo mét.
FEATHER_GUIDES = (
    (2.34, (
        ((387, 229), (406, 298), (474, 362), (550, 383)),
        ((550, 383), (560, 386), (552, 397), (555, 417)),
        ((555, 417), (557, 460), (574, 502), (595, 530)),
    )),
    (2.05, (((379, 316), (410, 367), (478, 406), (530, 402)),)),
    (1.90, (((372, 391), (415, 434), (469, 449), (535, 442)),)),
    (1.65, (((373, 460), (411, 493), (491, 488), (539, 481)),)),
    (1.47, (((411, 523), (455, 527), (508, 520), (542, 508)),)),
    (1.32, (((465, 570), (497, 551), (518, 539), (552, 535)),)),
)
GUIDE_CENTER = (640.0, 360.0)
GUIDE_METERS_PER_PIXEL = 44.0 / 720.0


def material(name, color, metallic=0.0, roughness=0.8, image=None, emission=0.0):
    result = bpy.data.materials.new(name)
    result.use_nodes = True
    result.diffuse_color = (*color, 1.0)
    nodes = result.node_tree.nodes
    shader = nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (*color, 1.0)
    shader.inputs["Metallic"].default_value = metallic
    shader.inputs["Roughness"].default_value = roughness
    if image:
        texture = nodes.new("ShaderNodeTexImage")
        texture.image = image
        result.node_tree.links.new(texture.outputs["Color"], shader.inputs["Base Color"])
    if emission:
        shader.inputs["Emission Color"].default_value = (*color, 1.0)
        shader.inputs["Emission Strength"].default_value = emission
        if image:
            result.node_tree.links.new(texture.outputs["Color"], shader.inputs["Emission Color"])
    return result


def load_texture(name):
    return bpy.data.images.load(str(ASSET_DIR / "textures" / (name + ".png")), check_existing=True)


def packed_texture(name, pixels):
    height, width, _ = pixels.shape
    result = bpy.data.images.new(name, width=width, height=height, alpha=False)
    result.pixels.foreach_set(np.ascontiguousarray(pixels, dtype=np.float32).ravel())
    result.pack()
    return result


def toned_stone(name, darkness):
    source = load_texture(name)
    width, height = source.size
    pixels = np.empty((height, width, 4), dtype=np.float32)
    source.pixels.foreach_get(pixels.ravel())
    luminance = pixels[:, :, :3].mean(axis=2) * darkness
    pixels[:, :, :3] = luminance[:, :, None] * (0.92, 0.97, 1.04)
    return packed_texture("Pyralon_" + name, pixels)


def lava_texture(name, vertical=False):
    side = 512
    t = np.arange(side, dtype=np.float32) * (2 * pi / side)
    x, y = t[None, :], t[:, None]
    if vertical:
        flow = abs(np.sin(x * 7 + np.sin(y * 2 + x) * 0.6 + np.sin(x * 3 - y * 4) * 0.4))
        energy = 0.42 + 0.58 * flow ** 5
    else:
        flow = np.sin(x * 3 + np.sin(y * 3) * 1.18) + np.sin(y * 4 - x * 2 + np.sin(x * 5 + y) * 0.66)
        granular = np.sin(x * 31 + y * 17) * np.sin(y * 23 - x * 7)
        energy = 0.11 + 0.89 * np.clip(1 - abs(flow + granular * 0.15) * 3.4, 0, 1) ** 2
    pixels = np.ones((side, side, 4), dtype=np.float32)
    pixels[:, :, 0] = energy * 0.81 + 0.06
    pixels[:, :, 1] = energy ** 2 * 0.42 + 0.023
    pixels[:, :, 2] = energy ** 4 * 0.09 + 0.014
    return packed_texture(name, pixels)


def paint_polygon(layer, polygon, value):
    height, width = layer.shape
    points = [((x / 38 + 0.5) * width, (y / 38 + 0.5) * height) for x, y in polygon]
    for row in range(max(0, int(min(y for _, y in points))), min(height, int(max(y for _, y in points)) + 1)):
        scan_y = row + 0.5
        crossings = []
        for (x1, y1), (x2, y2) in zip(points, points[1:] + points[:1]):
            if (y1 <= scan_y < y2) or (y2 <= scan_y < y1):
                crossings.append(x1 + (x2 - x1) * (scan_y - y1) / (y2 - y1))
        crossings.sort()
        for start, end in zip(crossings[::2], crossings[1::2]):
            span = layer[row, max(0, int(start)):min(width, int(end) + 1)]
            np.maximum(span, value, out=span)


def ash_level(color):
    return float(np.dot(color[:3], (0.2126, 0.7152, 0.0722)))


def read_fire_tile():
    bpy.ops.import_scene.gltf(filepath=str(ASSET_DIR.parent / "floor_4m.glb"))
    tile = bpy.context.selected_objects[0]
    mesh = tile.data
    colors = mesh.color_attributes.active_color or mesh.color_attributes[0]
    bricks = {}
    grout = []
    for face in mesh.polygons:
        points = [tile.matrix_world @ mesh.vertices[index].co for index in face.vertices]
        if max(point.z for point in points) - min(point.z for point in points) > 0.001:
            continue
        color_indices = face.loop_indices if colors.domain == "CORNER" else face.vertices
        shade = sum(ash_level(colors.data[index].color) for index in color_indices) / len(points)
        if all(abs(point.z - FLOOR_Y) < 0.001 for point in points):
            key = (sum(point.x for point in points) > 0.0, sum(point.y for point in points) > 0.0)
            bricks.setdefault(key, []).append((points, shade))
        elif points[0].z > 0.001:
            grout.append(shade)
    bpy.data.objects.remove(tile, do_unlink=True)
    if len(bricks) != 4 or not grout:
        raise ValueError("floor_4m.glb phải có bốn viên gạch và mặt ron thấp hơn sàn")
    result = []
    for faces in bricks.values():
        points = [point for face, _ in faces for point in face]
        bounds = (min(p.x for p in points), min(p.y for p in points),
                  max(p.x for p in points), max(p.y for p in points))
        result.append((bounds, sum(shade for _, shade in faces) / len(faces)))
    return result, sum(grout) / len(grout)


def bake_feather_layout(size):
    layer = np.zeros((size, size), dtype=np.float32)
    t = np.linspace(0.0, 1.0, 65)[:, None]
    u = 1.0 - t
    for max_width, segments in FEATHER_GUIDES:
        points = []
        for i, segment in enumerate(segments):
            a, b, c, d = np.asarray(segment, dtype=np.float32)
            curve = u**3 * a + 3 * u**2 * t * b + 3 * u * t**2 * c + t**3 * d
            points.extend(curve[int(i > 0):])
        path = (np.asarray(GUIDE_CENTER) - points) * GUIDE_METERS_PER_PIXEL
        steps = np.linalg.norm(np.diff(path, axis=0), axis=1)
        distance = np.r_[0.0, np.cumsum(steps)]
        along = distance / distance[-1]
        half_width = np.interp(along, (0.0, 0.15, 0.34, 0.62, 0.85, 1.0),
                               (0.025, 0.73, 1.0, 0.69, 0.33, 0.035)) * max_width / 2
        tangent = np.gradient(path, axis=0)
        normal = np.column_stack((-tangent[:, 1], tangent[:, 0]))
        offset = normal * (half_width / np.linalg.norm(normal, axis=1))[:, None]
        upper = list(path + offset)
        lower = list(path - offset)
        spine = list(path - offset * 0.18)
        # Ghép từng lát để mép trong vẫn kín ở chỗ lông trên gập xuống gốc.
        for i in range(len(path) - 1):
            j = i + 1
            for edge, value in ((lower, 0.61), (spine, 0.76)):
                paint_polygon(layer, [upper[i], upper[j], edge[i]], value)
                paint_polygon(layer, [upper[j], edge[j], edge[i]], value)
    return np.maximum(layer, layer[:, ::-1])


def save_wing_mask(coverage):
    coverage = coverage[::2, ::2]
    height, width = coverage.shape
    pixels = np.ones((height, width, 4), dtype=np.float32)
    pixels[:, :, :3] = coverage[:, :, None]
    image = bpy.data.images.new("PyralonWingMask", width=width, height=height, alpha=False)
    image.pixels.foreach_set(pixels.ravel())
    image.filepath_raw = str(ASSET_DIR / "textures" / "pyralon_wing_mask.png")
    image.file_format = "PNG"
    image.save()


def floor_texture(bricks, grout_shade):
    size = 2048
    # Nướng xám tro và khảm vào cùng UV của gạch để không cần mặt phủ.
    world = (np.arange(size) + 0.5) * 38 / size - 19
    local = (world + TILE_SIZE / 2) % TILE_SIZE - TILE_SIZE / 2
    shade = np.full((size, size), grout_shade, dtype=np.float32)
    for (left, bottom, right, top), value in bricks:
        rows = (local >= bottom) & (local <= top)
        columns = (local >= left) & (local <= right)
        shade[np.ix_(rows, columns)] = value
    wings = bake_feather_layout(size)
    coverage = wings > 0.0
    save_wing_mask(coverage)
    interior = coverage & np.roll(coverage, 2, axis=0) & np.roll(coverage, -2, axis=0)
    interior &= np.roll(coverage, 2, axis=1) & np.roll(coverage, -2, axis=1)
    edge = coverage & ~interior
    image_pixels = np.ones((size, size, 4), dtype=np.float32)
    rgb = image_pixels[:, :, :3]
    rgb[:] = (shade[:, :, None] ** (1.0 / 2.2) * 0.83) * (0.96, 0.99, 1.02)
    rgb[edge] = (0.79 + shade[edge, None]) * (0.46, 0.32, 0.20)
    rgb[interior] = (0.38 + wings[interior, None] * 0.56) * (0.42, 0.285, 0.17)
    return packed_texture("PyralonAshTileInlay", image_pixels)


class MeshBatch:
    def __init__(self, materials):
        self.vertices = []
        self.faces = []
        self.indices = []
        self.materials = materials

    def add(self, vertices, faces, surface):
        offset = len(self.vertices)
        self.vertices.extend(vertices)
        self.faces.extend(tuple(offset + index for index in face) for face in faces)
        self.indices.extend([surface] * len(faces))

    def prism(self, polygon, bottom, top, surface):
        count = len(polygon)
        self.add(
            [(x, y, z) for z in (bottom, top) for x, y in polygon],
            [tuple(reversed(range(count))), tuple(range(count, 2 * count))]
            + [(i, (i + 1) % count, (i + 1) % count + count, i + count) for i in range(count)],
            surface,
        )

    def box(self, center, size, surface, angle=0, corner=0.06):
        x, y, z = center
        a, b, c = (dimension / 2 for dimension in size)
        d = min(corner, a * 0.32, b * 0.32)
        footprint = [(-a, -b), (a, -b), (a, b), (-a, b)]
        if d > 0:
            footprint = [(-a + d, -b), (a - d, -b), (a, -b + d), (a, b - d),
                         (a - d, b), (-a + d, b), (-a, b - d), (-a, -b + d)]
        self.prism([(x + u * cos(angle) - v * sin(angle), y + u * sin(angle) + v * cos(angle))
                    for u, v in footprint], z - c, z + c, surface)

    def lathe(self, x, y, profile, surface, sides=16):
        points = [(x + radius * cos(2 * pi * i / sides), y + radius * sin(2 * pi * i / sides), z)
                  for z, radius in profile for i in range(sides)]
        end = (len(profile) - 1) * sides
        faces = [tuple(reversed(range(sides))), tuple(range(end, end + sides))]
        for offset in range(0, end, sides):
            faces.extend((offset + i, offset + (i + 1) % sides, offset + sides + (i + 1) % sides, offset + sides + i)
                         for i in range(sides))
        self.add(points, faces, surface)

    def pipe(self, centers, radius, surface, sides=8):
        centers = [Vector(point) for point in centers]
        rings = []
        for i, center in enumerate(centers):
            direction = (centers[min(i + 1, len(centers) - 1)] - centers[max(0, i - 1)]).normalized()
            u = direction.cross(Vector((0, 1, 0))).normalized()
            v = direction.cross(u)
            rings.extend(tuple(center + radius * (u * cos(2 * pi * j / sides) + v * sin(2 * pi * j / sides)))
                         for j in range(sides))
        faces = []
        for offset in range(0, (len(centers) - 1) * sides, sides):
            faces.extend((offset + j, offset + (j + 1) % sides, offset + sides + (j + 1) % sides, offset + sides + j)
                         for j in range(sides))
        self.add(rings, faces, surface)

    def object(self, name, collection, floor_uv=False):
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata(self.vertices, [], self.faces)
        for surface in self.materials:
            mesh.materials.append(surface)
        for polygon, index in zip(mesh.polygons, self.indices):
            polygon.material_index = index
        # Đảo lại pháp tuyến theo từng khối kín trước khi chiếu UV.
        edit = bmesh.new()
        edit.from_mesh(mesh)
        bmesh.ops.recalc_face_normals(edit, faces=list(edit.faces))
        edit.to_mesh(mesh)
        edit.free()
        uv = mesh.uv_layers.new(name="UVMap")
        for polygon in mesh.polygons:
            axis = max(range(3), key=lambda index: abs(polygon.normal[index]))
            for index in polygon.loop_indices:
                x, y, z = mesh.vertices[mesh.loops[index].vertex_index].co
                if floor_uv:
                    uv.data[index].uv = (x / 38 + 0.5, y / 38 + 0.5)
                else:
                    u, v = [(y, z), (x, z), (x, y)][axis]
                    uv.data[index].uv = (u / 4.0, v / 4.0)
        obj = bpy.data.objects.new(name, mesh)
        collection.objects.link(obj)
        return obj


STONE, STRATA, IRON, BRONZE, HOT, LAVA, EMBER, CLOTH, LAVA_FALL = range(9)


def octagon(radius):
    return [(radius * cos((i + 0.5) * OCTAGON_ANGLE) / cos(OCTAGON_ANGLE / 2),
             radius * sin((i + 0.5) * OCTAGON_ANGLE) / cos(OCTAGON_ANGLE / 2)) for i in range(8)]


def build_floor(collection):
    bricks, grout_shade = read_fire_tile()
    surface = material("AshTileAndBronzeInlay", (0.12, 0.12, 0.13), roughness=0.88,
                       image=floor_texture(bricks, grout_shade))
    batch = MeshBatch([surface])
    batch.prism(octagon(FLOOR_RADIUS), 0.0, FLOOR_Y, 0)
    batch.object("ForgedArenaFloor", collection, floor_uv=True)


def build_boundary(batch):
    for side in range(8):
        angle = side * OCTAGON_ANGLE
        has_torches = side in (1, 2, 3, 5)
        entrance = side == ENTRANCE_SIDE
        solid = has_torches or side == 4 or entrance
        top = 4.8 if solid else 3.4

        def part(radial, along, z, width, length, height, surface):
            if length > 15.0:
                inner, outer = radial - width / 2, radial + width / 2
                inner_end = inner * tan(pi / 8) - 0.02
                outer_end = outer * tan(pi / 8) - 0.02
                points = [(inner, -inner_end), (outer, -outer_end), (outer, outer_end), (inner, inner_end)]
                polygon = [(r * cos(angle) - t * sin(angle), r * sin(angle) + t * cos(angle))
                           for r, t in points]
                batch.prism(polygon, FLOOR_Y + z - height / 2, FLOOR_Y + z + height / 2, surface)
                return
            x = radial * cos(angle) - along * sin(angle)
            y = radial * sin(angle) + along * cos(angle)
            batch.box((x, y, FLOOR_Y + z), (width, length, height), surface, angle)

        spans = [(-5.5, 6.2), (5.5, 6.2)] if entrance else [(0, 16.0)]
        for mid, length in spans:
            base = top - 0.32 if solid else 1.38
            part(WALL_RADIUS, mid, base / 2, 0.8, length, base, STONE)
            if not solid:
                part(18.70, mid, 2.52, 0.14, length - 0.08, 1.73, IRON)
                for i in range(20):
                    pos = mid + (i - 9.5) * 0.77
                    part(18.48, pos, 2.36, 0.27, 0.10, 1.94, IRON)
                for z in (1.47, 2.25, 3.12):
                    part(18.40, mid, z, 0.58, length - 0.11, 0.15, BRONZE)
            part(18.40, mid, top - 0.16, 0.79, length - 0.15, 0.32, STONE if solid else IRON)
        # Cho trụ nằm về phía ngoài mặt trong của hai vách giao nhau.
        vx, vy = octagon(18.58)[side]
        batch.box((vx, vy, FLOOR_Y + 1.82), (0.78, 0.78, 3.66), STONE, angle + pi / 8)
        batch.box((vx, vy, FLOOR_Y + 3.80), (0.97, 0.97, 0.26), IRON, angle + pi / 8)
        batch.lathe(vx, vy, [(4.24, 0.20), (4.38, 0.29), (4.53, 0.45),
                             (4.63, 0.45), (4.66, 0.38)], BRONZE, 8)
        if has_torches:
            for offset in (-3.2, 3.2):
                part(17.80, offset, 2.90, 0.6, 0.29, 0.21, IRON)
                tx = 17.44 * cos(angle) - offset * sin(angle)
                ty = 17.44 * sin(angle) + offset * cos(angle)
                batch.lathe(tx, ty, [(3.14, 0.13), (3.27, 0.21),
                                    (3.36, 0.24), (3.42, 0.20)], BRONZE, 8)
    batch.box((0, -22.825, 0.13), (5.2, 7.95, 0.38), STONE, corner=0)
    batch.box((0, -22.8, -1.12), (5.17, 7.95, 2.05), STRATA)
    for x in (-2.8, 2.8):
        batch.box((x, -22.8, 1.17), (0.8, 8, 1.70), STONE)
        batch.box((x, -22.8, 2.66), (0.62, 7.96, 1.27), IRON)
        for y in (-24.6, -20.76):
            batch.box((x, y, 3.43), (0.86, 0.62, 0.25), BRONZE)
    batch.box((0, -26.4, 1.92), (6.4, 0.78, 3.2), STONE)
    batch.box((0, -18.4, 4.62), (4.8, 0.8, 1.0), STONE)


def build_forges(batch, heat):
    for x in (-8.2, 8.2):
        y = 24.0
        batch.lathe(x, y, [(-5.5, 3.1), (0.55, 3.1), (0.95, 2.83)], STRATA)
        batch.lathe(x, y, [(0.98, 2.52), (1.23, 2.63), (6.15, 2.36), (6.55, 2.50),
                           (6.82, 2.34), (7.04, 1.93)], IRON, 20)
        for height, radius in [(1.46, 2.68), (2.28, 2.58), (5.65, 2.50), (6.44, 2.62)]:
            batch.lathe(x, y, [(height - 0.19, radius - 0.10), (height - 0.10, radius),
                               (height + 0.08, radius), (height + 0.16, radius - 0.11)], BRONZE, 20)
            for i in range(16):
                angle = i * pi / 8
                batch.box((x + (radius + 0.02) * cos(angle), y + (radius + 0.02) * sin(angle), height),
                          (0.24, 0.18, 0.17), IRON, angle)
        for i in range(12):
            angle = i * pi / 6
            batch.box((x + 2.49 * cos(angle), y + 2.49 * sin(angle), 3.98), (0.16, 0.46, 2.91), BRONZE, angle)
            heat.box((x + 2.62 * cos(angle), y + 2.62 * sin(angle), 3.98), (0.16, 0.27, 2.56), 0, angle)
        sign = 1 if x > 0 else -1
        batch.pipe([(x, y, 6.85), (x, y, 8.30), (x + sign * 0.35, y, 8.92),
                    (x + sign * 1.03, y, 9.18), (x + sign * 2.45, y, 9.18),
                    (x + sign * 3.08, y, 8.81), (x + sign * 3.41, y, 8.24),
                    (x + sign * 3.41, y, 4.75)], 0.43, IRON)
        batch.lathe(x, y, [(7.30, 0.46), (7.30, 0.56), (7.60, 0.56),
                           (7.60, 0.46)], BRONZE)
        batch.box((sign * 13.45, 24.4, 2.3), (3.35, 2.3, 7.6), STONE, sign * 0.21)
        for i in range(5):
            center_x = sign * (12.8 + i * 0.72)
            center_z = 8.05 - i * 0.92
            reach = 7.05 - i * 0.54
            shape = [(0.0, 0.0), (1.65, -0.48), (reach * 0.80, 0.28),
                     (reach, 1.64), (reach * 0.73, 1.04), (1.65, 0.55), (0.14, 0.41)]
            profile = [(center_x + sign * u, center_z + v) for u, v in shape]
            count = len(profile)
            front_y = 23.10 + i * 0.43
            vertices = [(x2, y2, z2) for y2 in (front_y, front_y + 1.04) for x2, z2 in profile]
            faces = [tuple(range(count)), tuple(reversed(range(count, count * 2)))]
            faces.extend((j, (j + 1) % count, (j + 1) % count + count, j + count) for j in range(count))
            batch.add(vertices, faces, STONE)
            for a, b in zip(profile[2:5], profile[3:6]):
                batch.pipe([(a[0], front_y - 0.08, a[1]), (b[0], front_y - 0.08, b[1])], 0.085, BRONZE)


def build_landscape(batch):
    rng = Random(27)
    batch.box((0, 29.2, 0.8), (11.0, 4.8, 14.7), STRATA)
    for x in (-4.25, 4.25):
        batch.box((x, 26.91, 3.35), (1.78, 1.82, 9.35), STONE)
        batch.box((x, 27.0, 8.24), (1.94, 2.06, 0.42), BRONZE)
    batch.box((0, 27.45, 8.0), (6.58, 2.78, 0.68), STONE)
    chunks = [(-3.02, -2.26), (-2.22, -1.17), (-1.13, 0.28),
              (0.32, 1.63), (1.67, 2.96)]
    for i, (left, right) in enumerate(chunks):
        front = 25.64 + i * 0.10
        batch.add([(left, front + 0.20, 8.29), (right, front + 0.20, 8.29),
                   (right, front - 0.39, 6.26), (left, front - 0.39, 6.26),
                   (right + 0.17, front - 0.86, -7.93), (left - 0.12, front - 0.86, -7.93)],
                  [(0, 1, 2, 3), (3, 2, 4, 5)], LAVA_FALL)
    for i in range(36):
        angle = i * 2 * pi / 36 + rng.uniform(-0.08, 0.08)
        radius = rng.uniform(25.3, 32.6)
        x, y = radius * cos(angle), radius * sin(angle)
        if (y < -20.0 and abs(x) < 5.5) or (y > 21 and abs(x) < 18):
            continue
        top = rng.uniform(-3.7, 1.7)
        width = rng.uniform(0.9, 2.55)
        batch.lathe(x, y, [(-11, width * 1.2), (top - 1.1, width), (top, width * 0.66)], STRATA, 6)
    # Các dãy đá xa tạo đường chân trời và giữ dòng dung nham nằm dưới hẻm núi.
    for i in range(37):
        angle = i * 2 * pi / 37
        radius = rng.uniform(37.0, 46.0)
        x, y = radius * cos(angle), radius * sin(angle)
        top = rng.uniform(-9.0, -1.9) if y < 0 else rng.uniform(0.4, 10.4)
        width = rng.uniform(3.0, 6.9)
        batch.lathe(x, y, [(-12, width * 1.35), (top - 2.5, width), (top, width * 0.53)], STRATA, rng.choice((5, 6, 7)))
    batch.prism(octagon(49.0), -10.37, -10.2, LAVA)


def build_gate(collection, materials):
    frame = MeshBatch(materials)
    for sign in (-1, 1):
        x = sign * 2.75
        for i in range(7):
            frame.box((x, 0, 0.49 + 0.945 * i), (1.60, 1.60, 0.92), STONE)
        frame.box((x, 0, 6.65), (1.72, 1.72, 0.29), IRON)
        frame.box((x, -0.88, 2.82), (0.66, 0.18, 2.23), CLOTH)
        frame.box((x, -0.96, 4.13), (0.80, 0.15, 0.16), BRONZE)
        frame.box((x, -0.98, 1.38), (0.49, 0.44, 0.28), BRONZE)
        frame.lathe(x, -1.16, [(1.52, 0.18), (1.67, 0.34), (1.79, 0.35)], IRON, 10)
        frame.lathe(x, -1.16, [(1.72, 0.23), (1.85, 0.26), (2.13, 0.03)], EMBER, 8)
    frame.box((0, 0, 5.70), (4.02, 1.38, 0.94), STONE)
    frame.box((0, 0, 6.26), (3.94, 1.16, 0.16), BRONZE)
    frame.object("WestGateFrame", collection)
    door = MeshBatch(materials)
    door.box((0, 0, 2.30), (3.9, 0.5, 4.6), IRON)
    for x in (-1.67, -1.32, -0.98, -0.65, -0.32, 0.32, 0.65, 0.98, 1.32, 1.67):
        door.box((x, -0.30, 2.30), (0.12, 0.12, 4.13), BRONZE)
        door.box((x, 0.30, 2.30), (0.12, 0.12, 4.13), BRONZE)
    for z in (0.36, 2.20, 4.19):
        door.box((0, -0.39, z), (3.78, 0.14, 0.16), IRON)
        door.box((0, 0.39, z), (3.78, 0.14, 0.16), IRON)
    door.object("Door", collection)


def build():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    architecture = bpy.data.collections.new("ArenaArchitecture")
    gate = bpy.data.collections.new("ArenaWestGate")
    for collection in (architecture, gate):
        bpy.context.scene.collection.children.link(collection)
    materials = [
        material("BurnedMasonry", (0.13, 0.10, 0.09), image=toned_stone("burned_masonry", 0.62)),
        material("BasaltStrata", (0.09, 0.095, 0.12), image=toned_stone("basalt_strata", 0.54)),
        material("WeatheredIron", (0.11, 0.12, 0.13), 0.58, 0.53, load_texture("weathered_iron")),
        material("AgedBronze", (0.31, 0.16, 0.07), 0.58, 0.49),
        material("FurnaceHeat", (0.95, 0.16, 0.015), emission=1.8),
        material("MoltenRock", (0.75, 0.075, 0.009), roughness=0.65, image=lava_texture("PyralonLava"), emission=0.47),
        material("TorchEmber", (1.0, 0.30, 0.025), emission=2.0),
        material("OxideRedBanner", (0.19, 0.035, 0.025)),
        material("LavaCascade", (0.85, 0.14, 0.015), image=lava_texture("PyralonLavaCascade", True), emission=0.68),
    ]
    build_floor(architecture)
    base = MeshBatch(materials)
    base.prism(octagon(18.71), -2.35, 0.0, STRATA)
    base.prism(octagon(18.18), -9.35, -2.35, STRATA)
    build_boundary(base)
    furnace_heat = MeshBatch([materials[HOT]])
    build_forges(base, furnace_heat)
    build_landscape(base)
    base.object("ForgeArchitecture", architecture)
    furnace_heat.object("FurnaceEmbers", architecture)
    build_gate(gate, materials)
    return architecture, gate
