"""쿼터뷰 익스트랙션 프로토타입 모델 제작 도구. Blender 4.5 안에서 돈다.

좌표는 전부 게임 기준으로 적는다: x 오른쪽, y 위, -z 앞, 단위 m.
Blender 좌표와 glTF 좌표로 바꾸는 일은 이 파일이 맡는다.

    from kit import *
    body = node("Body")
    box(body, (0.7, 0.6, 0.5), (0, 1.2, 0), STEEL)
    export("foes/sentry")

node(이름, 기준점)으로 만든 노드는 내보낼 때 메시 하나로 합쳐지고,
게임은 그 이름으로 노드를 찾아 움직인다. 부품의 at은 항상 모델 원점 기준이다.
"""
import math
import os
import sys

import bpy
from mathutils import Euler, Vector

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

# 공용 색. 뜻은 CODEX_RESOURCES.md 4장에 있다. 새 색을 더하지 않고 이 안에서 고른다.
CONCRETE, CONCRETE_D, CONCRETE_L = "8f8b81", "66645e", "aaa598"
IVORY, SHELL, SHELL_D = "ddd6c4", "7f8784", "59615f"
GRAPHITE, INK = "34393b", "202427"
OLIVE, SAND = "6b7058", "b09a74"
VERMILION, MUSTARD, PETROL = "d4552f", "d39a35", "2f5d66"
TEAL, AMBER, HEAL, VIOLET = "5fe3d0", "ffc53d", "7be08a", "b79cff"

bpy.ops.wm.read_factory_settings(use_empty=True)
_nodes = {}
_mats = {}


def _b(v):
    """게임 좌표 -> Blender 좌표"""
    return Vector((v[0], -v[2], v[1]))


def _lin(c):
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def mat(hex_, glow=0.0, rough=0.82, metal=0.05):
    key = (hex_, glow, rough, metal)
    if key not in _mats:
        m = bpy.data.materials.new(hex_ + ("_glow" if glow else ""))
        m.use_nodes = True
        p = m.node_tree.nodes["Principled BSDF"]
        c = [_lin(int(hex_[i:i + 2], 16) / 255) for i in (0, 2, 4)] + [1.0]
        p.inputs["Base Color"].default_value = c
        p.inputs["Roughness"].default_value = rough
        p.inputs["Metallic"].default_value = metal
        if glow:
            p.inputs["Emission Color"].default_value = c
            p.inputs["Emission Strength"].default_value = glow
        _mats[key] = m
    return _mats[key]


def node(name, at=(0, 0, 0)):
    """게임이 이름으로 찾는 노드. at은 회전과 확대의 기준점이다."""
    o = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(o)
    o.location = _b(at)
    _nodes[name] = (o, [])
    return name


def _finish(parent, o, at, color, glow, bevel, rot, segs=1):
    o.location = _b(at)
    # 게임 축 기준 각도(도). x, y, z 순서로 돈다.
    if any(rot):
        rx, ry, rz = (math.radians(a) for a in rot)
        o.rotation_mode = "QUATERNION"
        o.rotation_quaternion = (Euler((0, 0, ry)).to_quaternion() @ Euler((rx, 0, 0)).to_quaternion()
                                 @ Euler((0, -rz, 0)).to_quaternion())
    o.data.materials.append(mat(color, glow))
    if bevel > 0:
        b = o.modifiers.new("bevel", "BEVEL")
        b.width, b.segments, b.limit_method, b.angle_limit = bevel, segs, "ANGLE", math.radians(40)
    _nodes[parent][1].append(o)
    return o


def box(parent, size, at, color, glow=0.0, bevel=0.025, rot=(0, 0, 0), taper=(1.0, 1.0)):
    """상자. size는 (x, y, z), taper는 윗면의 x, z 비율."""
    sx, sy, sz = size
    bpy.ops.mesh.primitive_cube_add(size=1)
    o = bpy.context.object
    for v in o.data.vertices:
        up = v.co.z > 0
        v.co = Vector((v.co.x * sx * (taper[0] if up else 1), v.co.y * sz * (taper[1] if up else 1), v.co.z * sy))
    return _finish(parent, o, at, color, glow, min(bevel, min(size) * 0.3), rot)


def cyl(parent, r, h, at, color, glow=0.0, r2=None, axis="y", sides=16, bevel=0.015, rot=(0, 0, 0)):
    """원기둥. r은 아래(축의 - 쪽), r2는 위 반지름. axis는 x, y, z."""
    bpy.ops.mesh.primitive_cone_add(vertices=sides, radius1=r, radius2=r if r2 is None else r2, depth=h)
    o = bpy.context.object
    if axis != "y":
        e = Euler((math.radians(90), 0, 0)) if axis == "z" else Euler((0, math.radians(90), 0))
        o.data.transform(e.to_matrix().to_4x4())
    return _finish(parent, o, at, color, glow, bevel, rot)


def ball(parent, r, at, color, glow=0.0, scale=(1, 1, 1), detail=2):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=detail, radius=r)
    o = bpy.context.object
    for v in o.data.vertices:
        v.co = Vector((v.co.x * scale[0], v.co.y * scale[2], v.co.z * scale[1]))
    return _finish(parent, o, at, color, glow, 0, (0, 0, 0))


def export(path):
    """노드마다 메시를 합치고 assets/models/<path>.glb로 저장한다."""
    for name, (empty, parts) in _nodes.items():
        if not parts:
            continue
        bpy.ops.object.select_all(action="DESELECT")
        for o in parts:
            o.select_set(True)
        bpy.context.view_layer.objects.active = parts[0]
        bpy.ops.object.convert(target="MESH")
        bpy.ops.object.join()
        o = bpy.context.object
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
        o.data.transform(__import__("mathutils").Matrix.Translation(-empty.location))
        o.location = empty.location
        # 평평한 면은 평평하게, 깎은 모서리만 매끈하게 보이도록 법선을 정리한다.
        bpy.ops.object.shade_smooth_by_angle(angle=math.radians(50))
        w = o.modifiers.new("normals", "WEIGHTED_NORMAL")
        w.keep_sharp = True
        bpy.data.objects.remove(empty)
        o.name = name
        o.data.name = name
    out = os.path.join(ROOT, "assets", "models", *path.split("/")) + ".glb"
    os.makedirs(os.path.dirname(out), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_yup=True, export_apply=True,
                              export_animations=False, export_cameras=False, export_lights=False,
                              export_texcoords=False)
    print("저장:", out)


sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
