"""롱폴 소총. 옆모습의 좌표는 손잡이에서 앞으로 간 거리와 높이(m)다."""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
import bmesh
import bpy
import kit
from kit import GRAPHITE, INK, IVORY, SHELL, SHELL_D, box, export, mat, node


body = node("Body")
stripe = "e07a3f"


def part(name, verts, faces, color, bevel=0):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return kit._finish(body, obj, (0, 0, 0), color, 0, bevel, (0, 0, 0))


def panel(name, width, outline, color, bevel, window=None):
    # 옆판은 반시계 방향. 창을 낼 때는 바깥 꼭짓점과 안쪽 꼭짓점을 짝짓는다.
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


def paint_band(cover):
    # 해머처럼 둥근 모서리 위로도 이어지는 사선 도장.
    bpy.context.view_layer.objects.active = cover
    bpy.ops.object.modifier_apply(modifier="bevel")
    cover.data.materials.append(mat(stripe))
    bm = bmesh.new()
    bm.from_mesh(cover.data)
    normal = kit._b((0, -0.22, -1))
    for edge in (0.052, 0.123):
        bmesh.ops.bisect_plane(bm, geom=[*bm.verts, *bm.edges, *bm.faces],
                              plane_co=(0, edge, 0), plane_no=normal)
    for face in bm.faces:
        if 0.052 < face.calc_center_median().dot(normal) < 0.123:
            face.material_index = 1
    bm.to_mesh(cover.data)
    bm.free()


def barrel():
    # 턱에서 안으로 돌아 들어가게 해 정면에서도 총구 하나가 보인다.
    profile = [
        (0.322, 0.038, GRAPHITE), (0.428, 0.038, INK),
        (0.435, 0.044, INK), (0.501, 0.044, INK),
        (0.508, 0.038, GRAPHITE), (0.831, 0.038, INK),
        (0.845, 0.054, INK), (0.958, 0.054, SHELL),
        (0.970, 0.048, SHELL), (0.970, 0.033, GRAPHITE),
        (0.961, 0.029, INK), (0.850, 0.029, INK),
    ]
    sides = 20
    verts, faces = [], []
    for depth, radius, _ in profile:
        for i in range(sides):
            a = math.tau * i / sides
            verts.append(kit._b((radius * math.cos(a), 0.010 + radius * math.sin(a), -depth)))
    for start in range(0, len(verts) - sides, sides):
        for i in range(sides):
            a, b = start + i, start + (i + 1) % sides
            faces.append((a, a + sides, b + sides, b))
    faces.append(tuple(reversed(range(len(verts) - sides, len(verts)))))
    colors = [GRAPHITE, INK, SHELL]
    obj = part("Barrel", verts, faces, colors[0])
    for color in colors[1:]:
        obj.data.materials.append(mat(color))
    for face in obj.data.polygons:
        face.material_index = colors.index(profile[face.index // sides][2])


# 뒤로 갈수록 아래로 넓어지는 개머리판과 어깨에 닿는 짙은 패드.
panel("Stock", 0.107, [
    (-0.349, -0.177), (-0.309, -0.177), (-0.179, -0.075),
    (-0.179, 0.029), (-0.349, 0.029),
], IVORY, 0.017)
box(body, (0.078, 0.094, 0.129), (0, -0.024, 0.150), GRAPHITE, bevel=0.012)
box(body, (0.109, 0.214, 0.059), (0, -0.075, 0.359), INK, bevel=0.014)

# 손잡이와 앞쪽으로 휘는 탄창 사이에 방아쇠울을 비워 둔다.
panel("Grip", 0.086, [
    (-0.201, -0.324), (-0.075, -0.324), (0.029, 0.011), (-0.099, 0.011),
], GRAPHITE, 0.020)
panel("Magazine", 0.085, [
    (0.081, -0.052), (0.105, -0.168), (0.137, -0.246), (0.191, -0.307),
    (0.322, -0.252), (0.255, -0.176), (0.226, -0.113), (0.215, -0.052),
], SHELL_D, 0.014)
box(body, (0.096, 0.056, 0.158), (0, -0.263, -0.243), INK, bevel=0.011, rot=(23, 0, 0))
box(body, (0.047, 0.035, 0.174), (0, -0.144, -0.041), GRAPHITE, bevel=0.009)

# 하단 프레임 위의 일체형 덮개. 아이콘의 가로 창은 양쪽으로 뚫는다.
box(body, (0.103, 0.070, 0.503), (0, -0.056, -0.111), INK,
    bevel=0.015, taper=(1.05, 1.04))
hood = panel("Cover", 0.120, [
    (-0.147, -0.046), (0.372, -0.046), (0.372, 0.021),
    (0.310, 0.064), (-0.078, 0.064), (-0.147, 0.023),
], IVORY, 0.013, window=[
    (0.162, -0.016), (0.302, -0.016), (0.302, 0.016),
    (0.290, 0.034), (0.174, 0.034), (0.162, 0.016),
])
paint_band(hood)
box(body, (0.073, 0.045, 0.100), (0, 0.067, -0.015), GRAPHITE,
    bevel=0.011, taper=(0.87, 0.93))
barrel()
box(body, (0.065, 0.071, 0.064), (0, 0.046, -0.468), INK,
    bevel=0.010, taper=(0.73, 0.94))

export("guns/longpole")
