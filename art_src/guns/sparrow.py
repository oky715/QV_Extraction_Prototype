"""소음 권총. 손잡이가 원점이고 앞쪽 거리는 -Z 방향으로 잰다."""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
import bpy
import kit
from kit import GRAPHITE, INK, IVORY, SHELL, SHELL_D, box, export, mat, node


body = node("Body")
stripe = "d8e2dc"


def part(name, verts, faces, color, bevel=0):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return kit._finish(body, obj, (0, 0, 0), color, 0, bevel, (0, 0, 0))


def panel(name, width, outline, color, bevel, window=None):
    # 옆모습의 (앞쪽 거리, 높이)를 반시계 방향으로 잇는다.
    # 창과 외곽은 같은 순서로 짝을 맞춰 양쪽이 뚫린 한 덩어리로 만든다.
    n = len(outline)
    verts, faces = [], []
    for loop in (outline, window):
        if not loop:
            continue
        start = len(verts)
        verts.extend(kit._b((x, y, -d)) for x in (-width / 2, width / 2) for d, y in loop)
        for i in range(n):
            a, b = start + i, start + (i + 1) % n
            face = (a, b, b + n, a + n)
            faces.append(face[::-1] if start else face)
    if window:
        for i in range(n):
            j = (i + 1) % n
            rim = (i, j, j + 2*n, i + 2*n)
            faces.extend([rim[::-1], tuple(k + n for k in rim)])
    else:
        faces.extend([tuple(reversed(range(n))), tuple(range(n, 2*n))])
    return part(name, verts, faces, color, bevel)


def suppressor():
    # 가느다란 연결부부터 소음기 외피, 총구의 턱과 안쪽까지 이어진 단면.
    # 해머의 사선 띠를 원통에 감아 표면을 겹치지 않고 도색한다.
    # (앞쪽 거리, 반지름, 다음 구간의 색, 띠의 기울기)
    profile = [
        (0.195, 0.023, INK, 0),
        (0.265, 0.023, GRAPHITE, 0),
        (0.265, 0.044, SHELL_D, 0),
        (0.281, 0.060, SHELL_D, 0),
        (0.317, 0.060, stripe, 0.22),
        (0.368, 0.060, SHELL_D, 0.22),
        (0.522, 0.060, INK, 0),
        (0.529, 0.056, GRAPHITE, 0),
        (0.534, 0.059, GRAPHITE, 0),
        (0.578, 0.059, SHELL, 0),
        (0.590, 0.047, SHELL, 0),
        (0.590, 0.027, GRAPHITE, 0),
        (0.582, 0.021, INK, 0),
        (0.514, 0.021, INK, 0),
    ]
    sides = 24
    verts, faces = [], []
    for depth, radius, _, slope in profile:
        for i in range(sides):
            angle = math.tau * i / sides
            x, y = radius * math.cos(angle), radius * math.sin(angle)
            verts.append(kit._b((x, 0.020 + y, -depth - slope * y)))
    for start in range(0, len(verts) - sides, sides):
        for i in range(sides):
            a, b = start + i, start + (i + 1) % sides
            faces.append((a, a + sides, b + sides, b))
    # 총구 안쪽 바닥과 외피에 묻히는 연결부 뒤쪽도 닫는다.
    faces.append(tuple(reversed(range(len(verts) - sides, len(verts)))))
    faces.append(tuple(range(sides)))
    colors = [INK, GRAPHITE, SHELL_D, stripe, SHELL]
    obj = part("Suppressor", verts, faces, colors[0])
    for color in colors[1:]:
        obj.data.materials.append(mat(color))
    for face in obj.data.polygons:
        face.material_index = colors.index(profile[face.index // sides][2])


# 아이콘처럼 뒤로 기운 손잡이와 그 앞에 빈 사다리꼴 방아쇠울을 둔다.
panel("Grip", 0.067, [
    (-0.064, -0.221), (0.031, -0.221), (0.096, -0.012), (-0.011, -0.012),
], SHELL, 0.013)
panel("Heel", 0.073, [
    (-0.070, -0.238), (0.031, -0.238), (0.047, -0.186), (-0.057, -0.186),
], GRAPHITE, 0.009)
panel("Guard", 0.042, [
    (0.041, -0.109), (0.167, -0.109), (0.190, -0.011), (0.067, -0.011),
], GRAPHITE, 0.006, window=[
    (0.073, -0.079), (0.142, -0.079), (0.156, -0.024), (0.088, -0.024),
])
box(body, (0.066, 0.027, 0.266), (0, -0.016, -0.065), INK, bevel=0.007)

# 상단 외피의 뒤 모서리를 깎고 가늠자 아래에 기울어진 창을 낸다.
panel("Cover", 0.072, [
    (-0.069, -0.018), (0.211, -0.018), (0.211, 0.058),
    (-0.041, 0.058), (-0.069, 0.030),
], IVORY, 0.009, window=[
    (-0.006, 0.002), (0.035, 0.002), (0.046, 0.038),
    (0.009, 0.038), (0.003, 0.032),
])
box(body, (0.052, 0.032, 0.058), (0, 0.063, -0.028), GRAPHITE,
    bevel=0.007, taper=(0.80, 0.86))
suppressor()

export("guns/sparrow")
