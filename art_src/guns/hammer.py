"""해머 산탄총. 손잡이에서 -Z 방향으로 나란히 뻗은 두 총열."""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
import bmesh
import bpy
import kit
from kit import GRAPHITE, INK, IVORY, SHELL, SHELL_D, box, cyl, export, mat, node


body = node("Body")
stripe = "c8553d"


def barrel(x):
    # 바깥에서 총구 턱을 돌아 안쪽까지 한 겹으로 잇는다.
    # (앞으로 나온 길이, 반지름, 다음 단면까지의 색)
    profile = [
        (0.220, 0.048, SHELL_D),
        (0.716, 0.048, INK),
        (0.728, 0.055, GRAPHITE),
        (0.809, 0.055, SHELL),
        (0.820, 0.049, SHELL),
        (0.820, 0.039, GRAPHITE),
        (0.811, 0.035, INK),
        (0.704, 0.035, INK),
    ]
    sides = 20
    verts, faces = [], []
    for depth, radius, _ in profile:
        for i in range(sides):
            a = math.tau * i / sides
            verts.append(kit._b((x + radius * math.cos(a),
                                 0.027 + radius * math.sin(a), -depth)))
    for start in range(0, len(verts) - sides, sides):
        for i in range(sides):
            a, b = start + i, start + (i + 1) % sides
            faces.append((a, a + sides, b + sides, b))
    faces.append(tuple(range(len(verts) - 1, len(verts) - sides - 1, -1)))
    mesh = bpy.data.meshes.new("Muzzle")
    mesh.from_pydata(verts, [], faces)
    obj = bpy.data.objects.new("Muzzle", mesh)
    bpy.context.collection.objects.link(obj)
    colors = [GRAPHITE, SHELL_D, SHELL, INK]
    kit._finish(body, obj, (0, 0, 0), colors[0], 0, 0, (0, 0, 0))
    for color in colors[1:]:
        mesh.materials.append(mat(color))
    for face in mesh.polygons:
        face.material_index = colors.index(profile[face.index // sides][2])


def paint_band(cover):
    # 모서리를 깎은 뒤 외피를 두 평면으로 나누어 띠가 옆면까지 이어지게 한다.
    bpy.context.view_layer.objects.active = cover
    bpy.ops.object.modifier_apply(modifier="bevel")
    cover.data.materials.append(mat(stripe))
    bm = bmesh.new()
    bm.from_mesh(cover.data)
    normal = kit._b((0, -0.22, -1))
    for edge in (0.018, 0.080):
        bmesh.ops.bisect_plane(bm, geom=[*bm.verts, *bm.edges, *bm.faces],
                              plane_co=(0, edge, 0), plane_no=normal)
    for face in bm.faces:
        if 0.018 < face.calc_center_median().dot(normal) < 0.080:
            face.material_index = 1
    bm.to_mesh(cover.data)
    bm.free()


for side in (-1, 1):
    barrel(side * 0.064)

# 손잡이와 아래로 꺾인 짧은 견착부. 뒤로 갈수록 높이가 커진다.
box(body, (0.102, 0.112, 0.235), (0, -0.023, 0.032), GRAPHITE,
    bevel=0.026, rot=(23, 0, 0))
stock = box(body, (0.119, 0.153, 0.173), (0, -0.043, 0.17), IVORY,
            bevel=0.026, taper=(0.88, 0.94))
for v in stock.data.vertices:
    if v.co.y > 0 and v.co.z < 0:
        v.co.z += 0.060
box(body, (0.124, 0.166, 0.057), (0, -0.051, 0.257), INK,
    bevel=0.015, rot=(3, 0, 0))

# 둥근 덮개와 그 아래 드러나는 힌지.
box(body, (0.176, 0.114, 0.274), (0, -0.022, -0.132), INK,
    bevel=0.025, taper=(1.1, 1.05))
cover = box(body, (0.236, 0.121, 0.274), (0, 0.026, -0.131), IVORY,
            bevel=0.029, taper=(0.96, 0.91))
paint_band(cover)
box(body, (0.072, 0.045, 0.130), (0, 0.067, -0.074), GRAPHITE,
    bevel=0.013, taper=(0.83, 0.88))
cyl(body, 0.042, 0.217, (0, -0.037, -0.092), SHELL_D,
    axis="x", sides=16, bevel=0.005)
# 방아쇠울의 뒤쪽은 기울어진 손잡이에, 앞쪽은 아래 프레임에 묻힌다.
box(body, (0.052, 0.020, 0.245), (0, -0.110, -0.016), GRAPHITE,
    bevel=0.005, rot=(-6, 0, 0))
box(body, (0.052, 0.078, 0.027), (0, -0.091, -0.141), GRAPHITE,
    bevel=0.007, rot=(-24, 0, 0))

# 앞손잡이가 총열 사이의 틈을 끝까지 가리지 않도록 짧게 둔다.
box(body, (0.186, 0.079, 0.370), (0, -0.037, -0.403), GRAPHITE,
    bevel=0.021, taper=(1.07, 1.1))
box(body, (0.198, 0.104, 0.235), (0, -0.051, -0.439), IVORY,
    bevel=0.024, taper=(1.17, 1.23))

export("guns/hammer")
