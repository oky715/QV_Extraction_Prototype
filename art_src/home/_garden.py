"""약초밭. 가운데 급수관을 따라 두 화단씩 연결한다."""
from math import cos, radians, sin

from kit import (CONCRETE, CONCRETE_D, CONCRETE_L, GRAPHITE, INK, MUSTARD,
                 OLIVE, SHELL, SHELL_D, box, cyl, node)
from home._facility import finish, lathe, section
from props._platform import surface


def trough(body, x, z):
    # 주물 받침에서 시작해 돌출된 테두리를 넘어 안쪽 흙까지 잇는다.
    rings = []
    profile = [
        (.11, .349, .544, GRAPHITE), (.21, .349, .544, CONCRETE_D),
        (.28, .403, .615, CONCRETE), (.48, .426, .63, CONCRETE_D),
        (.51, .455, .66, CONCRETE), (.612, .455, .66, CONCRETE_L),
        (.652, .415, .62, CONCRETE_L), (.652, .343, .548, CONCRETE_D),
        (.571, .32, .525, INK), (.562, .315, .52, None)]
    for y, w, d, _ in profile:
        c = .082
        rings.append([(x+a, y, z+b) for a, b in (
            (-w+c, -d), (w-c, -d), (w, -d+c), (w, d-c),
            (w-c, d), (-w+c, d), (-w, d-c), (-w, -d+c))])
    section(body, rings, [row[3] for row in profile[:-1]])
    # 밑동의 배수 홈은 바깥쪽 짧은 면에만 남긴다.
    box(body, (.36, .086, .075), (x, .373, z + (.61 if z > 0 else -.61)),
        GRAPHITE, bevel=0)


def leaf(body, x, z, angle, length, height, width, twist):
    # 중앙 잎맥을 볼록하게 접고 어깨에서 끝까지 한쪽으로 휜다.
    u, v = cos(radians(angle)), sin(radians(angle))

    def p(t, h, side):
        lateral = width * (side + twist*t*t)
        return (x + u*length*t - v*lateral, .538 + height*h,
                z + v*length*t + u*lateral)

    tip = .76 if length > height else .94
    points = [p(0, 0, 0), p(.32, .69, 1), p(.71, .92, .69), p(1.12, tip, 0),
              p(.73, .86, -.64), p(.36, .59, -.91), p(.54, 1.04, 0), p(.55, .69, 0)]
    faces = []
    for i in range(6):
        j = (i+1) % 6
        faces.extend(((i, j, 6), (j, i, 7)))
    surface(body, points, faces, OLIVE)


def herbs(body, x, z, phase, level):
    # 원래 잎을 유지하고 안쪽에서 키가 큰 새 잎을 두 장씩 올린다.
    blades = [(0, .32, .27, .115), (94, .36, .35, .125),
              (181, .31, .31, .12), (267, .35, .24, .123),
              (36, .18, .49, .103), (219, .35, .57, .139),
              (133, .403, .49, .15), (318, .393, .62, .16),
              (63, .302, .73, .146)]
    for i, (a, length, h, width) in enumerate(blades[:5+2*level]):
        leaf(body, x, z, phase+a, length, h, width, .46 if i % 2 else -.37)


def irrigation(body):
    # 수평관은 중앙 통로에 두고, 끝의 감압기만 잎 위로 내민다.
    cyl(body, .084, 2.85, (-.015, .287, 0), GRAPHITE, axis="x", sides=8, bevel=0)
    for x in (-1, 0, 1):
        cyl(body, .072, .56, (x, .285, 0), SHELL_D, axis="z", sides=8, bevel=0)
        box(body, (.172, .227, .21), (x, .222, 0), SHELL, bevel=0)
    lathe(body, (-1.428, 0, 0), [
        (.11, .172, GRAPHITE), (.386, .172, SHELL_D), (.46, .125, SHELL),
        (.905, .125, GRAPHITE), (.957, .173, MUSTARD), (1.103, .173, SHELL),
        (1.156, .118, GRAPHITE), (1.187, .092, None)], sides=16)
    cyl(body, .115, .172, (1.36, .287, 0), MUSTARD, axis="x", sides=8, bevel=0)


def build(level):
    body = node("Body")
    irrigation(body)
    for row, x in enumerate((0, -1, 1)[:level+1]):
        for side in (-1, 1):
            z = side*.855
            trough(body, x, z)
            for k in (-1, 1):
                phase = row*103 + side*51 + k*27
                herbs(body, x+.043*k*side, z+.257*k, phase, level)
    finish(body, f"garden_{level}", 0)
