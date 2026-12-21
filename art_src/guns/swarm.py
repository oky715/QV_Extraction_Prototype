"""스웜 기관단총. 옆모습은 손잡이에서 앞으로 간 거리(-Z)와 높이로 그린다."""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
import bmesh
import bpy
import kit
from kit import GRAPHITE, INK, IVORY, SHELL, SHELL_D, box, export, mat, node


body = node("Body")
stripe = "f2c14e"


def part(name, verts, faces, color, bevel=0):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return kit._finish(body, obj, (0, 0, 0), color, 0, bevel, (0, 0, 0))


def panel(name, width, outline, color, bevel, window=None):
    # 반시계 방향의 옆 윤곽을 좌우로 펼치고, 창 둘레는 같은 순서로 잇는다.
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
    # 해머와 같은 경사로 도장한다. 띠가 둥근 모서리를 따라 윗면까지 감싼다.
    bpy.context.view_layer.objects.active = cover
    bpy.ops.object.modifier_apply(modifier="bevel")
    cover.data.materials.append(mat(stripe))
    bm = bmesh.new()
    bm.from_mesh(cover.data)
    normal = kit._b((0, -0.22, -1))
    edges = (0.099, 0.159)
    for edge in edges:
        bmesh.ops.bisect_plane(bm, geom=[*bm.verts, *bm.edges, *bm.faces],
                              plane_co=(0, edge, 0), plane_no=normal)
    for face in bm.faces:
        if edges[0] < face.calc_center_median().dot(normal) < edges[1]:
            face.material_index = 1
    bm.to_mesh(cover.data)
    bm.free()


def muzzle():
    # 짧은 목에서 굵은 끝단을 돌아 총구 안쪽까지 한 면으로 잇는다.
    profile = [
        (0.399, 0.032, INK), (0.463, 0.032, GRAPHITE),
        (0.463, 0.047, GRAPHITE), (0.471, 0.055, SHELL_D),
        (0.530, 0.055, SHELL), (0.540, 0.046, SHELL),
        (0.540, 0.032, GRAPHITE), (0.532, 0.027, INK),
        (0.474, 0.027, INK),
    ]
    sides = 20
    verts, faces = [], []
    for depth, radius, _ in profile:
        for i in range(sides):
            a = math.tau * i / sides
            verts.append(kit._b((radius * math.cos(a), 0.005 + radius * math.sin(a), -depth)))
    for start in range(0, len(verts) - sides, sides):
        for i in range(sides):
            a, b = start + i, start + (i + 1) % sides
            faces.append((a, a + sides, b + sides, b))
    faces.append(tuple(reversed(range(len(verts) - sides, len(verts)))))
    faces.append(tuple(range(sides)))
    colors = [INK, GRAPHITE, SHELL_D, SHELL]
    obj = part("Muzzle", verts, faces, colors[0])
    for color in colors[1:]:
        obj.data.materials.append(mat(color))
    for face in obj.data.polygons:
        face.material_index = colors.index(profile[face.index // sides][2])


# 접힌 ㄱ자 받침과 뒤로 기운 손잡이 사이로 빈틈을 남긴다.
panel("Rest", 0.065, [
    (-0.100, -0.112), (-0.062, -0.112), (-0.062, -0.033),
    (0.058, -0.033), (0.058, 0.017), (-0.100, 0.017),
], GRAPHITE, 0.009)
panel("Grip", 0.082, [
    (-0.064, -0.239), (0.039, -0.239), (0.101, 0.007), (-0.012, 0.007),
], GRAPHITE, 0.016)
panel("Guard", 0.048, [
    (0.044, -0.169), (0.164, -0.169), (0.192, -0.052), (0.077, -0.052),
], INK, 0.007, window=[
    (0.085, -0.136), (0.136, -0.136), (0.151, -0.080), (0.103, -0.080),
])

# 손잡이와 반대 방향으로 살짝 기운 긴 탄창. 굽까지 같은 기울기로 잇는다.
panel("Magazine", 0.093, [
    (0.251, -0.398), (0.360, -0.398), (0.326, -0.068), (0.217, -0.068),
], SHELL, 0.016)
panel("Base", 0.105, [
    (0.247, -0.420), (0.369, -0.420), (0.363, -0.365), (0.241, -0.365),
], GRAPHITE, 0.010)

panel("Frame", 0.103, [
    (0.021, -0.076), (0.165, -0.076), (0.186, -0.103),
    (0.379, -0.103), (0.414, -0.068), (0.414, -0.037), (0.021, -0.037),
], INK, 0.008)
hood = panel("Cover", 0.120, [
    (0.016, -0.054), (0.415, -0.054), (0.415, 0.055),
    (0.054, 0.055), (0.016, 0.017),
], IVORY, 0.013, window=[
    (0.196, -0.023), (0.324, -0.023), (0.324, 0.023),
    (0.209, 0.023), (0.196, 0.010),
])
paint_band(hood)
for depth, length in [(0.081, 0.057), (0.348, 0.050)]:
    box(body, (0.062, 0.046, length), (0, 0.067, -depth), GRAPHITE,
        bevel=0.009, taper=(0.76, 0.94))
muzzle()

export("guns/swarm")
