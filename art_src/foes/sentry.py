"""파수병. 전방은 -Z, 어깨 포신과 눈은 몸체에 고정되고 가슴판만 벗겨진다."""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
import bmesh
import bpy
import kit
from kit import (GRAPHITE, INK, IVORY, SHELL, SHELL_D, TEAL, VERMILION,
                 box, cyl, export, mat, node)


def skin(parent, name, center, rings, colors, rot=0, glow=0, caps=True):
    """뒤에서 앞 순으로 단면을 연결한다. 각 띠와 양 끝면에 별도 도색이 가능하다."""
    count = len(rings[0])
    verts = [kit._b(v) for ring in rings for v in ring]
    faces, paint = [], []
    if caps:
        faces.append(tuple(range(count)))
        paint.append(colors[0])
    for i in range(len(rings) - 1):
        for j in range(count):
            a = i * count + j
            b = i * count + (j + 1) % count
            faces.append((a, a + count, b + count, b))
            paint.append(colors[i])
    faces.append(tuple(range(len(verts) - 1, len(verts) - count - 1, -1)))
    paint.append(colors[-1])
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    palette = list(dict.fromkeys(paint))
    kit._finish(parent, obj, center, palette[0], glow, 0, (rot, 0, 0))
    for color in palette[1:]:
        mesh.materials.append(mat(color, glow))
    for face, color in zip(mesh.polygons, paint):
        face.material_index = palette.index(color)
    return obj


def panel(w, h, radius, z, rake=0, taper=0):
    # 정면의 둥근 사각 단면. 위로 갈수록 뒤로 물리고 폭이 달라진다.
    ring = []
    for corner, (sx, sy) in enumerate(((1, 1), (-1, 1), (-1, -1), (1, -1))):
        for j in range(4):
            a = (corner + j / 3) * math.pi / 2
            x = sx * (w / 2 - radius) + radius * math.cos(a)
            y = sy * (h / 2 - radius) + radius * math.sin(a)
            ring.append((x * (1 + taper * y), y, z + rake * y))
    return ring


def stripe(plate):
    # 장갑판의 윗면과 둥근 턱까지 끊김 없이 한 줄로 도색한다.
    plate.data.materials.append(mat(VERMILION))
    bm = bmesh.new()
    bm.from_mesh(plate.data)
    normal = kit._b((1, -0.19, 0))
    for x in (-0.193, -0.066):
        bmesh.ops.bisect_plane(bm, geom=[*bm.verts, *bm.edges, *bm.faces],
                               plane_co=(x, 0, 0), plane_no=normal)
    for f in bm.faces:
        if -0.193 < normal.dot(f.calc_center_median()) < -0.066:
            f.material_index = 1
    bm.to_mesh(plate.data)
    bm.free()


body = node("Body")
# 장갑을 잃어도 남는 밀폐된 차체와 하부 구동축.
box(body, (0.58, 0.25, 0.42), (-0.015, 0.935, 0), INK,
    bevel=0.065, taper=(1.08, 1.08))
housing = box(body, (0.643, 0.555, 0.51), (-0.038, 1.19, 0.0), SHELL,
              bevel=0.104, taper=(1.074, 1.04))
housing.modifiers["bevel"].segments = 3
box(body, (0.54, 0.34, 0.10), (-0.04, 1.19, -0.24), GRAPHITE, bevel=0.03)
for y in (1.12, 1.235):
    box(body, (0.405, 0.058, 0.07), (-0.04, y, -0.27), SHELL_D, bevel=0.012)

plate = node("Plates")
stripe(skin(plate, "Breastplate", (-0.038, 1.188, 0), [
    panel(0.71, 0.533, 0.11, -0.145, 0.12, 0.28),
    panel(0.75, 0.596, 0.122, -0.208, 0.16, 0.28),
    panel(0.736, 0.576, 0.112, -0.305, 0.29, 0.28),
    panel(0.675, 0.503, 0.097, -0.368, 0.34, 0.28),
    panel(0.575, 0.395, 0.075, -0.393, 0.34, 0.28),
], [IVORY] * 5))

# 줄무늬 반대편에 모아 둔 두 개의 잠금 홈. 앞판과 같은 각도로 눕힌다.
for y in (0.043, 0.113):
    box(plate, (0.138, 0.05, 0.023), (0.141, 1.188 + y, -0.39 + 0.34 * y),
        GRAPHITE, bevel=0.006, rot=(18.78, 0, 0))

# 회전 받침 위에 얹힌 낮은 광학 헤드. 검은 고무 테두리와 렌즈를 위로 기울인다.
cyl(body, 0.17, 0.14, (-0.045, 1.495, -0.035), INK, sides=20, bevel=0)
head = (-0.045, 1.657, -0.055)
skin(body, "Scanner", head, [
    panel(0.38, 0.161, 0.056, 0.202),
    panel(0.488, 0.235, 0.081, 0.158),
    panel(0.508, 0.243, 0.081, 0.1),
    panel(0.513, 0.249, 0.081, 0.045),
    panel(0.549, 0.266, 0.087, 0.024),
    panel(0.55, 0.266, 0.087, -0.083, 0.32),
    panel(0.527, 0.235, 0.083, -0.118, 0.45),
    panel(0.506, 0.213, 0.079, -0.146, 0.48),
    panel(0.459, 0.171, 0.063, -0.218, 0.48),
], [SHELL_D, SHELL_D, INK, SHELL, SHELL, SHELL, GRAPHITE, INK, INK])
eye = node("Eye", (-0.045, 1.657, -0.28))
skin(eye, "Lens", head, [
    panel(0.39, 0.089, 0.033, -0.209, 0.48),
    panel(0.379, 0.078, 0.029, -0.236, 0.48),
], [SHELL, SHELL])

# 등판의 방열구는 위를 향하고, 세 슬롯이 한 중심에서 함께 맥동한다.
box(body, (0.538, 0.462, 0.27), (-0.04, 1.232, 0.185), SHELL_D,
    bevel=0.071, rot=(-20, 0, 0))
box(body, (0.467, 0.407, 0.13), (-0.04, 1.265, 0.26), INK,
    bevel=0.039, rot=(-20, 0, 0))
vents = node("Vents", (-0.04, 1.29, 0.321))
for i in (-1, 0, 1):
    box(vents, (0.325, 0.063, 0.057), (-0.04, 1.29 + i * 0.093, 0.321 - i * 0.034),
        TEAL, glow=1.6, bevel=0.014, rot=(-20, 0, 0))

# 오른쪽 어깨에 달린 포. 원통 축과 짙은 간격으로 차체와 분리한다.
cyl(body, 0.132, 0.208, (0.348, 1.22, 0.032), INK, axis="x", bevel=0)
box(body, (0.188, 0.272, 0.477), (0.48, 1.22, -0.049), GRAPHITE, bevel=0.054)
receiver = box(body, (0.216, 0.203, 0.384), (0.48, 1.307, -0.002), SHELL,
               bevel=0.057, taper=(0.9, 0.82))
receiver.modifiers["bevel"].segments = 2
cyl(body, 0.116, 0.077, (0.541, 1.21, 0.038), INK, axis="x", bevel=0.012)
cyl(body, 0.078, 0.034, (0.573, 1.21, 0.038), SHELL_D, axis="x", bevel=0)
box(body, (0.144, 0.128, 0.23), (0.48, 1.075, 0.034), SHELL_D,
    bevel=0.026, rot=(-16, 0, 0))

# 포신에서 총구 안쪽까지 이어지는 단면. 마지막은 움푹 들어간 막음면이다.
profile = [
    (-0.244, 0.097, SHELL_D), (-0.36, 0.097, GRAPHITE),
    (-0.382, 0.071, INK), (-0.583, 0.071, GRAPHITE),
    (-0.605, 0.099, SHELL), (-0.679, 0.099, GRAPHITE),
    (-0.772, 0.099, SHELL_D), (-0.8, 0.085, SHELL_D),
    (-0.8, 0.06, INK), (-0.716, 0.06, INK),
]
angles = [i * math.tau / 16 for i in range(16)]
skin(body, "Barrel", (0.48, 1.22, 0),
     [[(r * math.cos(a), r * math.sin(a), z) for a in angles] for z, r, _ in profile],
     [color for _, _, color in profile], caps=False)


def leg(index, side):
    # 뒤로 접힌 무릎과 경사진 정강이를 지나 발바닥 중앙으로 하중을 받는다.
    x = side * 0.24
    link = node("Leg_" + str(index), (x, 0.9, 0))
    cyl(link, 0.115, 0.21, (x, 0.871, 0), GRAPHITE, axis="x", bevel=0)
    box(link, (0.166, 0.382, 0.197), (x, 0.693, 0.069), SHELL_D,
        bevel=0.042, rot=(-21, 0, 0), taper=(1.15, 1.19))
    cyl(link, 0.111, 0.23, (x, 0.514, 0.132), INK, axis="x", bevel=0)
    cyl(link, 0.077, 0.061, (side * 0.343, 0.514, 0.132), SHELL,
        axis="x", sides=16, bevel=0)
    # 약간 벌린 발과 반 보 어긋난 착지로 포신 양옆에 발끝이 보인다.
    tilt = (22 - 7 * side, 0, 8 * side)
    box(link, (0.148, 0.424, 0.139), (0.267 * side, 0.317, 0.056 + side * 0.026),
        INK, bevel=0.022, rot=tilt)
    box(link, (0.194, 0.281, 0.201), (0.27 * side, 0.305, 0.012 + side * 0.026),
        SHELL, bevel=0.043, rot=tilt, taper=(1.16, 1.13))
    foot = 0.291 * side
    z = -0.074 + 0.055 * side
    box(link, (0.261, 0.097, 0.427), (foot, 0.0485, z), INK, bevel=0.024)
    box(link, (0.253, 0.125, 0.389), (foot, 0.115, z - 0.006), SHELL_D,
        bevel=0.028, taper=(0.79, 0.61))


leg(0, -1)
leg(1, 1)
export("foes/sentry")
