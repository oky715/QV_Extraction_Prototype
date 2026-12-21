"""고물상. 수선한 기밀복과 접어 잠그는 등짐, 오른손에 총을 받치는 자세."""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
import bpy
from mathutils import Vector
import kit
from kit import GRAPHITE, INK, IVORY, MUSTARD, OLIVE, SAND, box, cyl, export, mat, node

body = node("Body")
glass = mat(INK, rough=0.24, metal=0.32)


def outline(n, power=1):
    """타원부터 모서리가 둥근 사각형까지 같은 순서로 단면을 만든다."""
    def curve(v):
        return math.copysign(abs(v) ** power, v)

    for i in range(n):
        angle = math.tau * i / n
        yield curve(math.cos(angle)), curve(math.sin(angle))


def loft(parent, name, rings, colors):
    # 단면의 법선은 진행 방향의 반대. 각 단면의 색을 다음 단면까지 쓴다.
    n = len(rings[0])
    verts = [kit._b(p) for ring in rings for p in ring]
    faces = [tuple(range(n))]
    paint = [colors[0]]
    for row in range(len(rings) - 1):
        for j in range(n):
            a = row * n + j
            b = row * n + (j + 1) % n
            faces.append((a, a + n, b + n, b))
            paint.append(colors[row])
    faces.append(tuple(reversed(range(len(verts) - n, len(verts)))))
    paint.append(colors[-1])
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    palette = list(dict.fromkeys(paint))
    kit._finish(parent, obj, (0, 0, 0), palette[0], 0, 0, (0, 0, 0))
    for color in palette[1:]:
        mesh.materials.append(mat(color) if isinstance(color, str) else color)
    for poly, color in zip(mesh.polygons, paint):
        poly.material_index = palette.index(color)


def garment(parent, name, rows, sides=12, power=0.8):
    # 높이, 단면 중심 x와 z, 좌우·앞뒤 반지름, 천 색.
    rings = [[(x + w * u, y, z + d * v) for u, v in outline(sides, power)]
             for y, x, z, w, d, _ in rows]
    loft(parent, name, rings, [row[-1] for row in rows])


def leg(index, s):
    leg_node = node("Leg_" + str(index), (s * 0.17, 0.7, 0))
    # 한쪽 발을 반 보 뒤로 빼고 무릎은 앞으로 굽힌다.
    foot = s * 0.162
    step = 0.046 + s * 0.086
    knee = s * 0.141
    k = -0.062 + s * 0.05
    garment(leg_node, "Boot", [
        (0,     foot, step - 0.057, 0.085, 0.158, INK),
        (0.045, foot, step - 0.057, 0.089, 0.162, GRAPHITE),
        (0.105, foot, step - 0.057, 0.086, 0.156, GRAPHITE),
        (0.14,  foot, step - 0.021, 0.079, 0.115, GRAPHITE),
        (0.195, foot, step,         0.078, 0.094, INK),
        (0.246, foot, step - 0.01,  0.09,  0.101, INK),
    ], power=0.57)
    garment(leg_node, "Coveralls", [
        (0.216, foot, step - 0.01,   0.077, 0.087, SAND),
        (0.267, foot, step - 0.018,  0.096, 0.106, SAND),
        (0.35,  knee, (step+k)*0.5,  0.101, 0.11,  SAND),
        (0.42,  knee, k + 0.032,     0.095, 0.1,   SAND),
        (0.48,  knee, k,             0.103, 0.117, SAND),
        (0.54,  knee, k + 0.01,      0.098, 0.112, SAND),
        (0.67,  s * 0.125, k * 0.44, 0.112, 0.132, SAND),
        (0.806, s * 0.112, 0.02,     0.116, 0.14,  SAND),
        (0.884, s * 0.105, 0.02,     0.1,   0.11,  SAND),
    ])
    box(leg_node, (0.153, 0.162, 0.081), (knee, 0.48, k - 0.084),
        OLIVE, bevel=0.024, taper=(1.09, 1.0))


leg(0, -1)
leg(1, 1)
garment(body, "Suit", [
    (0.773, 0,  0.018, 0.155, 0.12,  SAND),
    (0.853, 0,  0.023, 0.224, 0.155, SAND),
    (0.936, 0,  0.021, 0.209, 0.145, GRAPHITE),
    (1.014, 0,  0.011, 0.195, 0.138, SAND),
    (1.045, 0,  0.004, 0.213, 0.149, SAND),
    (1.13,  0, -0.013, 0.189, 0.139, SAND),
    (1.32,  0, -0.048, 0.226, 0.161, SAND),
    (1.423, 0, -0.061, 0.247, 0.145, SAND),
    (1.478, 0, -0.073, 0.209, 0.121, SAND),
    (1.52,  0, -0.086, 0.123, 0.102, SAND),
], sides=16)
box(body, (0.146, 0.142, 0.095), (-0.134, 0.956, -0.123), OLIVE, bevel=0.022)

# 어깨 위에서 허리로 내려오는 배낭 끈.
for s in (-1, 1):
    garment(body, "Webbing", [
        (0.996, 0.156*s, -0.075, 0.034, 0.029, OLIVE),
        (1.21,  0.122*s, -0.159, 0.034, 0.027, OLIVE),
        (1.325, 0.133*s, -0.182, 0.037, 0.025, OLIVE),
        (1.438, 0.155*s, -0.166, 0.04,  0.028, OLIVE),
        (1.493, 0.159*s, -0.067, 0.04,  0.109, OLIVE),
        (1.51,  0.159*s,  0.015, 0.035, 0.138, OLIVE),
    ], sides=8, power=0.48)
box(body, (0.284, 0.058, 0.04), (0, 1.311, -0.199), OLIVE, bevel=0.008)
box(body, (0.088, 0.077, 0.046), (0.034, 1.311, -0.214), GRAPHITE, bevel=0.01)

# 등짐 아래의 보강천과 위로 갈수록 넓게 벌어지는 자루.
garment(body, "Rucksack", [
    (0.858, 0, 0.297, 0.169, 0.139, GRAPHITE),
    (0.895, 0, 0.297, 0.215, 0.177, GRAPHITE),
    (0.981, 0, 0.283, 0.226, 0.194, OLIVE),
    (1.168, 0, 0.271, 0.234, 0.206, OLIVE),
    (1.328, 0, 0.256, 0.248, 0.214, GRAPHITE),
    (1.47,  0, 0.246, 0.224, 0.202, GRAPHITE),
], sides=16, power=0.5)

# 덮개를 가로질러 감은 한 줄. 윗면과 뒤판에 같은 띠가 보인다.
flap = [(-0.28, 0.51), (-0.262, 0.86), (-0.212, 1),
        (0.068, 1), (0.181, 1), (0.212, 1), (0.262, 0.86), (0.28, 0.51)]
loft(body, "Flap", [
    [(x, 1.492 + r * (0.153 * u + 0.012 * v), 0.27 - r * 0.235 * v)
     for u, v in outline(16, 0.65)] for x, r in flap
], [OLIVE, OLIVE, OLIVE, MUSTARD, OLIVE, OLIVE, OLIVE, OLIVE])
box(body, (0.141, 0.294, 0.245), (0.238, 1.152, 0.307), OLIVE,
    bevel=0.033, rot=(-8, 0, 0), taper=(0.94, 0.93))
box(body, (0.336, 0.229, 0.104), (0, 1.126, 0.473), OLIVE,
    bevel=0.03, taper=(1.12, 0.95))
box(body, (0.071, 0.161, 0.058), (-0.114, 1.287, 0.48), GRAPHITE,
    bevel=0.012, rot=(-13, 0, 0))

# 목둘레의 기밀 고리와 뒤통수에서 안면창으로 연속해서 이어지는 투구.
garment(body, "Neck seal", [
    (1.463, 0, -0.09,  0.132, 0.13,  SAND),
    (1.511, 0, -0.102, 0.148, 0.145, SAND),
    (1.545, 0, -0.11,  0.143, 0.141, GRAPHITE),
    (1.586, 0, -0.125, 0.121, 0.126, GRAPHITE),
], sides=16)
helmet = [
    # z, 가로·세로 반지름, 중심 높이, 둥근 정도, 다음 단면 재질
    ( 0.014, 0.055, 0.057, 1.691, 1,    IVORY),
    (-0.014, 0.104, 0.105, 1.693, 1,    IVORY),
    (-0.07,  0.134, 0.133, 1.695, 0.94, IVORY),
    (-0.125, 0.143, 0.142, 1.696, 0.91, IVORY),
    (-0.177, 0.14,  0.136, 1.696, 0.83, IVORY),
    (-0.223, 0.133, 0.11,  1.703, 0.72, IVORY),
    (-0.234, 0.128, 0.096, 1.704, 0.65, GRAPHITE),
    (-0.239, 0.119, 0.082, 1.704, 0.66, glass),
    (-0.268, 0.105, 0.073, 1.701, 0.7,  glass),
    (-0.289, 0.067, 0.051, 1.696, 0.85, glass),
    (-0.296, 0.031, 0.026, 1.696, 1,    glass),
]
loft(body, "Helmet", [
    [(w * u, y + h * v - 0.018, z + 0.01 * v - 0.014) for u, v in outline(20, p)]
    for z, w, h, y, p, _ in helmet
], [row[-1] for row in helmet])
for s in (-1, 1):
    cyl(body, 0.056, 0.036, (s * 0.137, 1.66, -0.14), GRAPHITE,
        axis="x", sides=16, bevel=0)


def sleeve(start, end, rows):
    # 팔의 축에 직각인 단면으로 팔꿈치와 손목의 접힌 천을 만든다.
    axis = Vector(end) - Vector(start)
    u = axis.cross(Vector((0, 0, 1))).normalized()
    v = u.cross(axis.normalized())
    loft(body, "Sleeve", [
        [Vector(start) + t * axis + r * (a * u + b * v) for a, b in outline(12)]
        for t, r, _ in rows
    ], [row[-1] for row in rows])


# 개머리판이 지나는 높이를 비워 두고 두 손목은 그 아래에서 합친다.
for s, elbow, wrist in [
    (-1, (-0.209, 1.053, -0.219), (0.117, 0.947, -0.314)),
    ( 1, ( 0.264, 1.036, -0.015), (0.269, 0.934, -0.265)),
]:
    sleeve((s * 0.218, 1.403, -0.065), elbow, [
        (-0.184, 0.052, SAND), (-0.095, 0.099, SAND), (0.064, 0.116, SAND),
        (0.345, 0.107, OLIVE if s == -1 else SAND), (0.61, 0.09, SAND), (0.79, 0.097, SAND),
        (1.024, 0.086, SAND), (1.14, 0.054, SAND),
    ])
    sleeve(elbow, wrist, [
        (-0.128, 0.062, SAND), (0.1, 0.093, SAND), (0.47, 0.087, SAND),
        (0.77, 0.073, GRAPHITE), (0.964, 0.071, GRAPHITE), (1.02, 0.059, GRAPHITE),
    ])
box(body, (0.149, 0.112, 0.115), (0.165, 0.953, -0.319), GRAPHITE,
    bevel=0.032, rot=(0, 5, 9))
box(body, (0.126, 0.134, 0.129), (0.262, 0.973, -0.309), INK,
    bevel=0.035, rot=(12, 0, 0))

export("player/scavenger")
