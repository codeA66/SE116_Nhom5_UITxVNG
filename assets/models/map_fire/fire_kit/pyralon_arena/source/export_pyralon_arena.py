"""Dùng Blender background để xuất hai GLB trực tiếp từ bộ dựng Pyralon."""

from pathlib import Path
import sys

import bpy


SOURCE = Path(__file__).resolve().parent
sys.path.insert(0, str(SOURCE))

from build_pyralon_arena import build


def export():
    architecture, gate = build()
    for collection, filename in (
        (architecture, "pyralon_arena_concept.glb"),
        (gate, "pyralon_arena_gate.glb"),
    ):
        bpy.ops.object.select_all(action="DESELECT")
        for obj in collection.objects:
            obj.select_set(True)
        bpy.ops.export_scene.gltf(
            filepath=str(SOURCE.parent / filename),
            export_format="GLB",
            use_selection=True,
            export_yup=True,
            export_cameras=False,
            export_lights=False,
        )


if __name__ == "__main__":
    export()
