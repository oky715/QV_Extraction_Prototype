"""레일건. 앞을 향한 두 전극과 그 사이에서 짧게 끝나는 빛줄기."""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
import bmesh
import bpy
import kit
from kit import GRAPHITE, INK, IVORY, SHELL, SHELL_D, VIOLET, box, export, mat, node


body = node("Body")
axis_y = 0.023


def part(name, verts, faces, colors, bevel=0):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    kit._finish(body, obj, (0, 0, 0), colors[0], 0, bevel, (0, 0, 0))
    for color in colors[1:]:
        mesh.materials.append(mat(color))
    return obj


def cover():
    # 옆판의 경사진 관통창. 각 점은 손잡이에서 앞으로 나온 거리와 높이다.
    outer = [(-0.055, -0.014), (0.411, -0.014), (0.411, 0.059),
             (0.377, 0.083), (-0.005, 0.083), (-0.055, 0.059)]
    inner = [(0.072, 0.012), (0.275, 0.012), (0.287, 0.046),
             (0.282, 0.053), (0.089, 0.053), (0.080, 0.046)]
    n = len(outer)
    verts = [kit._b((x, y, -d)) for loop in (outer, inner)
             for x in (-0.078, 0.078) for d, y in loop]
    faces = []
    for i in range(n):
        j = (i + 1) % n
        edge = (i, j, j + n, i + n)
        rim = (i, j, j + 2*n, i + 2*n)
        faces.extend([edge, tuple(k + 2*n for k in reversed(edge)),
                      rim[::-1], tuple(k + n for k in rim)])
    hood = part("Cover", verts, faces, [IVORY, VIOLET], 0.011)
    # 해머와 같은 기울기로 모서리까지 한 번에 칠한다.
    bpy.context.view_layer.objects.active = hood
    bpy.ops.object.modifier_apply(modifier="bevel")
    bm = bmesh.new()
    bm.from_mesh(hood.data)
    normal = kit._b((0, -0.22, -1))
    for edge in (0.298, 0.360):
        bmesh.ops.bisect_plane(bm, geom=[*bm.verts, *bm.edges, *bm.faces],
                              plane_co=(0, edge, 0), plane_no=normal)
    for face in bm.faces:
        if 0.298 < face.calc_center_median().dot(normal) < 0.360:
            face.material_index = 1
    bm.to_mesh(hood.data)
    bm.free()


def scope():
    # 접안부에서 대물렌즈 안쪽까지 이어지는 단면. 앞뒤 유리는 테두리보다 깊다.
    profile = [
        (-0.032, 0.030, GRAPHITE), (-0.047, 0.032, INK),
        (-0.047, 0.042, INK), (-0.038, 0.048, INK),
        (0.041, 0.048, SHELL_D), (0.053, 0.029, GRAPHITE),
        (0.232, 0.029, SHELL_D), (0.306, 0.055, IVORY),
        (0.393, 0.055, INK), (0.409, 0.055, SHELL),
        (0.419, 0.048, GRAPHITE), (0.419, 0.039, INK), (0.400, 0.034, VIOLET),
    ]
    sides = 16
    verts, faces = [], []
    for d, radius, _ in profile:
        for i in range(sides):
            a = math.tau * i / sides
            verts.append(kit._b((radius * math.cos(a), 0.165 + radius * math.sin(a), -d)))
    for start in range(0, len(verts) - sides, sides):
        for i in range(sides):
            a, b = start + i, start + (i + 1) % sides
            faces.append((a, a + sides, b + sides, b))
    faces.extend([tuple(range(sides)), tuple(reversed(range(len(verts) - sides, len(verts))))])
    colors = [GRAPHITE, INK, SHELL_D, IVORY, SHELL, VIOLET]
    tube = part("Scope", verts, faces, colors)
    for face in tube.data.polygons:
        face.material_index = colors.index(profile[face.index // sides][2])
    tube.data.polygons[-2].material_index = colors.index(INK)
    box(body, (0.072, 0.080, 0.106), (0, 0.112, -0.180), GRAPHITE,
        bevel=0.010, taper=(0.83, 0.76))


def rail(side):
    # 위 레일은 왼쪽, 아래 레일은 오른쪽. 위와 옆 양쪽에서 중앙이 트인다.
    x, y = -side * 0.053, axis_y + side * 0.069
    section = [(-0.026, -0.018), (-0.018, -0.026), (0.018, -0.026), (0.026, -0.018),
               (0.026, 0.018), (0.018, 0.026), (-0.018, 0.026), (-0.026, 0.018)]
    rows = [(0.457, 1.0), (1.227, 1.0), (1.236, 0.90),
            (1.249, 1.0), (1.319, 1.0), (1.330, 0.76)]
    verts = [kit._b((x + u * scale, y + v * scale, -d))
             for d, scale in rows for u, v in section]
    n = len(section)
    faces, paint = [], []
    for row in range(len(rows) - 1):
        for i in range(n):
            a, b = row * n + i, row * n + (i + 1) % n
            faces.append((a, a + n, b + n, b))
            # 두 레일의 윗면을 모두 밝게 두고 서로 마주 보는 안쪽 벽에만 음영을 준다.
            inward = i in ((1, 2, 3) if side > 0 else (6, 7))
            paint.append([SHELL_D if inward else IVORY, GRAPHITE, INK, SHELL, IVORY][row])
    faces.extend([tuple(range(n)), tuple(reversed(range(len(verts) - n, len(verts))))])
    colors = [IVORY, SHELL_D, GRAPHITE, INK, SHELL]
    beam = part("Rail", verts, faces, colors)
    for face, color in zip(beam.data.polygons, paint + [INK, GRAPHITE]):
        face.material_index = colors.index(color)


# 뒤꿈치가 낮은 견착부와 뒤로 기운 손잡이.
stock = box(body, (0.103, 0.116, 0.218), (0, 0.010, 0.105), IVORY,
            bevel=0.016, taper=(0.92, 1.0))
for v in stock.data.vertices:
    if v.co.y > 0 and v.co.z < 0:
        v.co.z += 0.063
box(body, (0.112, 0.133, 0.060), (0, 0.002, 0.220), INK, bevel=0.014)
grip = box(body, (0.092, 0.117, 0.132), (0, -0.031, 0.017), GRAPHITE, bevel=0.016)
for v in grip.data.vertices:
    v.co.y += v.co.z * 0.44
box(body, (0.052, 0.021, 0.198), (0, -0.063, -0.109), GRAPHITE, bevel=0.005)
box(body, (0.052, 0.079, 0.042), (0, -0.037, -0.211), GRAPHITE,
    bevel=0.006, rot=(-33, 0, 0))
box(body, (0.123, 0.034, 0.470), (0, -0.013, -0.184), INK, bevel=0.010)
cover()
scope()

# 전극을 받치는 목은 아래로 넓어져 하단 레일 뿌리를 감싼다.
socket = box(body, (0.160, 0.155, 0.122), (0, 0.008, -0.418), GRAPHITE, bevel=0.011)
for v in socket.data.vertices:
    if v.co.y < 0 and v.co.z < 0:
        v.co.z += 0.062
for side in (-1, 1):
    rail(side)
box(body, (0.037, 0.032, 0.755), (0, axis_y, -0.843), VIOLET, glow=0.9, bevel=0.008)

export("guns/awl")
