"""탈출구 바닥. 외곽선을 위에서 보아 반시계 방향으로 잇는다."""
from math import cos, sin, tau

import bpy
import kit
from kit import GRAPHITE, INK, SHELL_D


def square(r):
    a = r * .84
    return [(-r, -a), (-r, a), (-a, r), (a, r),
            (r, a), (r, -a), (a, -r), (-a, -r)]


def circle(r):
    return [(r*cos(i*tau/24), -r*sin(i*tau/24)) for i in range(24)]


def surface(body, points, faces, color, glow=0):
    mesh = bpy.data.meshes.new("Deck")
    mesh.from_pydata([kit._b(p) for p in points], [], faces)
    obj = bpy.data.objects.new("Deck", mesh)
    bpy.context.collection.objects.link(obj)
    kit._finish(body, obj, (0, 0, 0), color, glow, 0, (0, 0, 0))


def plate(body, outline, bottom, top, color):
    n = len(outline)
    points = [(x, y, z) for y in (bottom, top) for x, z in outline]
    faces = [list(reversed(range(n))), list(range(n, 2*n))]
    for i in range(n):
        j = (i+1) % n
        faces.append((i, j, n+j, n+i))
    surface(body, points, faces, color)


def rim(body, outline, radius, light):
    # 빛띠는 바깥 경사면과 안쪽 턱 사이의 홈에 끼운다.
    profile = [(0, .04), (0, .065), (.055, .12), (.115, .12),
               (.115, .105), (.265, .105), (.265, .12), (.34, .12), (.39, .07), (.39, .025)]
    colors = [GRAPHITE, SHELL_D, GRAPHITE, INK, light, INK, GRAPHITE, SHELL_D, INK]
    for (d0, y0), (d1, y1), color in zip(profile, profile[1:], colors):
        outer, inner = outline(radius-d0), outline(radius-d1)
        n = len(outer)
        points = [(x, y0, z) for x, z in outer] + [(x, y1, z) for x, z in inner]
        faces = [((i-1)%n, i, n+i, n+(i-1)%n) for i in range(n)]
        surface(body, points, faces, color, .65 if color == light else 0)
