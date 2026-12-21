"""방전총. 절연 고리 세 개를 지나 끝의 구슬로 이어지는 전극."""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
import bmesh
import bpy
import kit
from kit import GRAPHITE, INK, IVORY, SHELL, SHELL_D, box, cyl, export, mat, node


body = node("Body")
accent = "7fd8ff"
axis_y = 0.020


def insulator(depth, radius, width, bore):
    # 앞뒤 모서리를 깎은 고리의 단면을 축 둘레로 돌린다.
    # 각 점의 색은 다음 점까지 이어지는 면의 재질이다.
    half = width / 2
    lip = width * 0.21
    profile = [
        (-half, bore, SHELL_D),
        (-half, radius - lip, SHELL),
        (-half + lip, radius, IVORY),
        (half - lip, radius, IVORY),
        (half, radius - lip, SHELL),
        (half, bore, GRAPHITE),
    ]
    sides = 16
    verts, faces = [], []
    for offset, r, _ in profile:
        for i in range(sides):
            a = math.tau * i / sides
            verts.append(kit._b((r * math.cos(a), axis_y + r * math.sin(a), -depth - offset)))
    for row in range(len(profile)):
        start = row * sides
        end = (start + sides) % len(verts)
        for i in range(sides):
            j = (i + 1) % sides
            faces.append((start + i, end + i, end + j, start + j))
    mesh = bpy.data.meshes.new("Insulator")
    mesh.from_pydata(verts, [], faces)
    obj = bpy.data.objects.new("Insulator", mesh)
    bpy.context.collection.objects.link(obj)
    colors = [IVORY, SHELL, SHELL_D, GRAPHITE]
    kit._finish(body, obj, (0, 0, 0), colors[0], 0, 0, (0, 0, 0))
    for color in colors[1:]:
        mesh.materials.append(mat(color))
    for face in mesh.polygons:
        face.material_index = colors.index(profile[face.index // sides][2])
    # 양쪽으로 뻗은 지지대가 고리 안쪽에 물리고 위아래는 비워 둔다.
    box(body, (2 * bore + 0.014, 0.036, width * 0.52),
        (0, axis_y, -depth), GRAPHITE, bevel=0)


def paint_band(cover):
    # 해머의 경사와 같은 각도로 외피를 잘라 윗면과 양옆을 한 번에 칠한다.
    bpy.context.view_layer.objects.active = cover
    bpy.ops.object.modifier_apply(modifier="bevel")
    cover.data.materials.append(mat(accent))
    bm = bmesh.new()
    bm.from_mesh(cover.data)
    normal = kit._b((0, -0.22, -1))
    edges = (0.102, 0.159)
    for edge in edges:
        bmesh.ops.bisect_plane(bm, geom=[*bm.verts, *bm.edges, *bm.faces],
                              plane_co=(0, edge, 0), plane_no=normal)
    for face in bm.faces:
        if edges[0] < face.calc_center_median().dot(normal) < edges[1]:
            face.material_index = 1
    bm.to_mesh(cover.data)
    bm.free()


# 손이 감기는 자리와 그 앞의 열린 방아쇠울.
grip = box(body, (0.094, 0.138, 0.122), (0, -0.051, -0.002), GRAPHITE,
           bevel=0.015)
for v in grip.data.vertices:
    v.co.y += v.co.z * 0.48
box(body, (0.055, 0.023, 0.134), (0, -0.091, -0.095), INK, bevel=0.006)
box(body, (0.055, 0.104, 0.036), (0, -0.053, -0.176), INK,
    bevel=0.008, rot=(-32, 0, 0))

# 축전기 외피, 옆창과 위쪽의 경사진 덮개.
cover = box(body, (0.190, 0.127, 0.392), (0, 0.034, -0.086), IVORY,
            bevel=0.025, taper=(0.94, 1.0))
for v in cover.data.vertices:
    if v.co.y < 0 and v.co.z > 0:
        v.co.y += 0.044
paint_band(cover)
box(body, (0.198, 0.052, 0.182), (0, 0.029, -0.072), INK, bevel=0.012)
cap = box(body, (0.119, 0.054, 0.196), (0, 0.107, -0.119), GRAPHITE,
          bevel=0.011, taper=(0.81, 1.0))
for v in cap.data.vertices:
    if v.co.y > 0 and v.co.z > 0:
        v.co.y -= 0.046

cyl(body, 0.033, 0.510, (0, axis_y, -0.511), GRAPHITE, axis="z", sides=12, bevel=0)
insulator(0.372, 0.140, 0.084, 0.092)
insulator(0.504, 0.108, 0.073, 0.069)
insulator(0.624, 0.077, 0.063, 0.047)
# 끝 구슬은 정면과 옆에서 같은 원형이 되도록 경위선으로 나눈다.
bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=8, radius=0.070)
kit._finish(body, bpy.context.object, (0, axis_y, -0.780), accent, 1.1, 0, (0, 0, 0))

export("guns/spark")
