"""거점 시설의 발판과 단면 도구. 모든 치수는 게임 좌표계의 m."""
from math import cos, sin, tau, radians
import os
import bpy
from mathutils import Matrix
import kit
from kit import CONCRETE, CONCRETE_D, GRAPHITE, MUSTARD, SHELL_D, box, mat
from props._platform import plate, square


def pad(body):
    # 배치 표시판(y=.14) 아래에 단을 낮게 깐다. 네 모서리는 인양 틈을 남긴다.
    plate(body, square(1.65), 0, .065, GRAPHITE)
    plate(body, square(1.70), .052, .114, CONCRETE)
    plate(body, square(1.61), .105, .12, CONCRETE_D)
    for x in (-1.25, 1.25):
        for z in (-1.48, 1.48):
            box(body, (.34, .05, .12), (x, .099, z), GRAPHITE, bevel=0)
    for x in (-1.49, 1.49):
        box(body, (.105, .05, .61), (x, .101, .81), SHELL_D, bevel=0)
        box(body, (.11, .05, .19), (x, .102, 1.19), MUSTARD, bevel=0)


def move(body, offset=(0, 0, 0), angle=0):
    transform = Matrix.Rotation(radians(angle), 4, 'Z') @ Matrix.Translation(kit._b(offset))
    bpy.context.view_layer.update()
    for part in kit._nodes[body][1]:
        part.matrix_world = transform @ part.matrix_world


def section(body, rings, colors, caps=True):
    """단면 순서를 따라 외피를 잇고 각 구간에 재질을 입힌다."""
    n = len(rings[0])
    points = [kit._b(p) for ring in rings for p in ring]
    faces, paint = [], []
    for i, color in enumerate(colors):
        for j in range(n):
            a = i*n+j
            b = i*n+(j+1)%n
            faces.append((a, a+n, b+n, b))
            paint.append(color)
    if caps:
        faces.extend((tuple(range(n)), tuple(reversed(range(len(points)-n, len(points))))))
        paint.extend((colors[0], colors[-1]))
    mesh = bpy.data.meshes.new("Profile")
    mesh.from_pydata(points, [], faces)
    obj = bpy.data.objects.new("Profile", mesh)
    bpy.context.collection.objects.link(obj)
    palette = list(dict.fromkeys(paint))
    kit._finish(body, obj, (0, 0, 0), palette[0], 0, 0, (0, 0, 0))
    for color in palette[1:]:
        mesh.materials.append(mat(color))
    for face, color in zip(mesh.polygons, paint):
        face.material_index = palette.index(color)
    return obj


def lathe(body, center, profile, sides=16, forward=False):
    """(거리, 반지름, 다음 구간의 색) 순. 축은 위 또는 마당 쪽(+z)."""
    x, y, z = center
    rings = []
    for h, r, _ in profile:
        ring = []
        for i in range(sides):
            u, v = r*cos(tau*i/sides), r*sin(tau*i/sides)
            ring.append((x+u, y-v, z+h) if forward else (x+u, y+h, z+v))
        rings.append(ring)
    return section(body, rings, [row[2] for row in profile[:-1]])


def finish(body, name, angle, offset=(0, 0, 0)):
    move(body, offset, angle)
    pad(body)
    kit.export("home/" + name)
    if os.getenv("HOME_VIEWS"):
        from home._views import render
        render(name)
