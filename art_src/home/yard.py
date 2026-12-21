"""폐관제소 중정. 가구를 놓는 바닥은 y=0, 옹벽과 배수구는 격자 밖에 둔다."""
import os
import sys
from math import cos, sin, sqrt, tau

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from kit import (CONCRETE, CONCRETE_D, GRAPHITE, INK, MUSTARD, SHELL, SHELL_D,
                 box, cyl, export, node)
from props._platform import circle, plate, square, surface

body = node("Body")
edge = 7.8
grid = 7.2


def floor():
    # 방수층 위에 세 칸 폭씩 타설한다. 줄눈은 꾸미기 선 아래로 숨는다.
    box(body, (15.43, .3, 15.43), (0, -.59, 0), CONCRETE_D, bevel=.07)
    box(body, (15.52, .4, 15.52), (0, -.31, 0), GRAPHITE, bevel=.045)
    box(body, (14.41, .21, 14.41), (0, -.124, 0), CONCRETE_D, bevel=0)
    # 맞닿는 네 경사면만 남겨 검은 틈 대신 얕은 V자 줄눈을 낸다.
    points, faces = [], []
    corners = [(-1, -1), (-1, 1), (1, 1), (1, -1)]
    for i in range(4):
        for j in range(4):
            x, z = ((k - 1.5) * 3.6 for k in (i, j))
            top = [(x+a*1.77, 0, z+b*1.77) for a, b in corners]
            rim = [(x+a*1.8, -.009, z+b*1.8) for a, b in corners]
            faces.append(tuple(range(len(points), len(points)+4)))
            points.extend(top)
            for k in range(4):
                faces.append(tuple(range(len(points), len(points)+4)))
                points.extend((rim[k-1], rim[k], top[k], top[k-1]))
    surface(body, points, faces, CONCRETE_D)

    for side in (0, 1):
        def strip(start, end, a, b, bottom, top, color, bevel=0):
            size = (end-start, top-bottom, b-a)
            at = ((start+end)/2, (bottom+top)/2, (a+b)/2)
            box(body, size[::-1] if side else size, at[::-1] if side else at,
                color, bevel=bevel)

        strip(-grid if side else -edge, edge, -edge, -grid,
              -.42, -.006, CONCRETE_D, .04)
        # 전면은 매립 배수로와 수리용 덮개. 격자 경계보다 낮게 끊는다.
        strip(-grid, grid, 7.24, 7.77, -.33, -.072, INK, .035)
        for i in range(4):
            u = -grid + i * 3.6
            strip(u+.01, u+3.59, 7.53, edge, -.425, -.01, CONCRETE_D, .045)
            if i == side or i == 2+side:
                for j in range(10):
                    p = u + 1.04 + .16*j
                    strip(p, p+.085, 7.265, 7.56, -.12, -.027, SHELL_D)
                ends = [(0, 1.02), (2.6, 3.6)]
            else:
                ends = [(0, 3.6)]
            for a, b in ends:
                strip(u+a+.018, u+b-.018, 7.205, 7.55, -.2, -.019, CONCRETE_D, .027)
    box(body, (.6, .42, .6), (7.5, -.22, 7.5), CONCRETE_D, bevel=.045)


class RetainingWall:
    """한쪽 벽을 따라 u, 바깥 모서리에서 마당 안으로 d. 최대 깊이는 54 cm."""
    def __init__(self, side):
        self.side = side

    def xyz(self, u, y, d):
        return (d-edge, y, u) if self.side else (u, y, d-edge)

    def block(self, u, y, d, w, h, depth, color, bevel=0):
        size = (w, h, depth)
        box(body, size[::-1] if self.side else size, self.xyz(u, y, d), color,
            bevel=bevel)

    def cast(self, a, b, profile, color):
        # 단면을 따라 보와 창턱의 물끊기, 사선 헌치를 한 번에 타설한다.
        points = [self.xyz(u, y, d) for u in (a, b) for d, y in profile]
        n = len(profile)
        faces = [list(range(n)), list(reversed(range(n, 2*n)))]
        faces.extend([(i, i+n, (i+1)%n+n, (i+1)%n) for i in range(n)])
        if self.side:
            faces = [f[::-1] for f in faces]
        surface(body, points, faces, color)

    def bay(self, start, end, height, kind):
        a, b, h = start+.013, end-.013, height
        u, w = (a+b)/2, b-a
        if kind == "broken":
            self.fracture(a, b, h)
            return
        self.block(u, (h-.24)/2, .108, w, h-.18, .215, CONCRETE_D)
        self.cast(a, b, [(0, h-.29), (.34, h-.29), (.51, h-.12),
                         (.51, h+.09), (.45, h+.15), (.055, h+.15), (0, h+.095)],
                  CONCRETE_D)
        self.block(u, h-.33, .26, w, .115, .19, GRAPHITE)
        if kind == "window":
            self.cast(a, b, [(.15, .1), (.41, .1), (.41, h-1.08),
                             (.25, h-.92), (.15, h-.92)], CONCRETE_D)
            self.block(u, h-.65, .215, w-.16, .61, .055, INK)
            for t in (-.19, .19):
                self.block(u+w*t, h-.67, .27, .105, .74, .14, GRAPHITE)
            self.block(u, h-1.36, .41, w-.47, .075, .05, GRAPHITE)
        elif kind == "pipes":
            self.block(u, h/2, .22, w-.35, h-.41, .06, GRAPHITE)
            for offset, y in ((-.29, .77), (.04, 1.21)):
                at = u + offset
                cyl(body, .117, h-.24, self.xyz(at, h/2-.11, .358),
                    SHELL_D, sides=8, bevel=0)
                cyl(body, .143, .16, self.xyz(at, y, .358), SHELL, sides=8, bevel=0)
        else:
            for i in range(1, 5):
                self.block(a+w*i/5, h/2-.07, .296, w*.125, h-.23, .36,
                           CONCRETE_D, .055)
        for p in (a+.147, b-.147):
            self.cast(p-.14, p+.14, [(.1, .07), (.49, .07), (.49, .42),
                                     (.415, .66), (.415, h-.47), (.5, h-.29),
                                     (.5, h-.1), (.1, h-.1)], CONCRETE)

    def fracture(self, a, b, h):
        # 끊긴 보의 앞뒤 파단선을 어긋나게 해서 윗면에도 골재의 각이 보인다.
        outline = [(a, .22), (b, .22), (b, h-.21), (b-.3, h-.1),
                   (b-.47, h-.13), (b-.69, h+.02), (b-1.04, h+.08),
                   (b-.97, h+.24), (b-1.24, h+.29), (b-1.39, h+.51), (a, h+.51)]
        n = len(outline)
        back = [self.xyz(x, y, 0) for x, y in outline]
        front = [self.xyz(x, y, .4) for x, y in outline]
        for i in range(3, n-2):
            x, y = outline[i]
            front[i] = self.xyz(x-.12, y-.07*(i%3), .41)
        faces = [list(reversed(range(n))), list(range(n, 2*n))]
        for i in range(n):
            j = (i+1)%n
            faces.append((i, j, j+n, i+n))
        if self.side:
            faces = [f[::-1] for f in faces]
        surface(body, back+front, faces, CONCRETE_D)
        self.cast(a, a+.71, [(.02, h+.17), (.41, h+.17), (.51, h+.27),
                             (.51, h+.5), (.44, h+.57), (.02, h+.57)], CONCRETE_D)
        for i, top in enumerate((h+.27, h+.12, h-.22, h-.43)):
            self.block(a+.21+i*.59, top/2, .395, .28, top, .22, CONCRETE, .05)
        for d, y, angle in [(.13, h+.39, 9), (.31, h+.31, -12)]:
            cyl(body, .042, 1.01, self.xyz(a+1.09, y, d), GRAPHITE,
                axis="z" if self.side else "x", sides=8, bevel=0,
                rot=(angle, 0, 0) if self.side else (0, 0, -angle))

    def build(self):
        self.cast(-7.25, 7.76, [(0, -.08), (.54, -.08), (.54, .22), (.46, .3),
                                (0, .3)], CONCRETE_D)
        bays = [(-7.25, 2.34, "ribs"), (-4.35, 2.34, "window"),
                (-.55, 1.91, "pipes"), (1.45, 2.15, "window"),
                (5.38, 1.41, "broken")] if self.side else [
                    (-7.25, 2.34, "window"), (-3.1, 2.04, "ribs"),
                    (-.42, 2.04, "window"), (3.42, 2.28, "pipes"),
                    (5.44, 2.28, "ribs")]
        for i, (a, height, kind) in enumerate(bays):
            b = bays[i+1][0] if i+1 < len(bays) else 7.75
            self.bay(a, b, height, kind)


def stove():
    # home.gd의 반경 .8 m 몸통과 .5 m 발열판은 그대로 끼워 쓴다.
    plate(body, square(1.03), -.015, .055, GRAPHITE)
    plate(body, circle(.955), .045, .109, INK)
    profile = [(.88, .082), (.86, .16), (.825, .19), (.825, .367),
               (.875, .408), (.875, .482), (.823, .534), (.635, .534),
               (.574, .59), (.49, .59), (.45, .49), (.45, .34)]
    colors = [GRAPHITE, SHELL_D, SHELL_D, GRAPHITE, INK, SHELL,
              SHELL_D, GRAPHITE, GRAPHITE, INK, INK]
    for (r, y), (s, h), color in zip(profile, profile[1:], colors):
        points = [(x, y, z) for x, z in circle(r)] + [(x, h, z) for x, z in circle(s)]
        surface(body, points, [((i-1)%24, i, i+24, (i-1)%24+24) for i in range(24)], color)
    for x in (-.24, 0, .24):
        box(body, (.065, .065, 2*sqrt(.515**2-x**2)), (x, .54, 0), GRAPHITE,
            bevel=.01)
    for i in range(8):
        angle = tau*i/8
        box(body, (.155, .3, .118), (.817*sin(angle), .298, .817*cos(angle)),
            GRAPHITE, rot=(0, i*45, 0), bevel=.023)
    # 회수한 열교환기 한쪽의 짧은 연통과 단열 띠.
    x, z = -.805, -.16
    for r, y, h, color in [(.213, .36, .59, GRAPHITE), (.15, .854, .51, INK),
                           (.16, .845, .132, MUSTARD), (.19, 1.08, .09, SHELL_D),
                           (.115, 1.164, .12, INK), (.212, 1.241, .07, GRAPHITE)]:
        cyl(body, r, h, (x, y, z), color, sides=12, bevel=0)


floor()
box(body, (.535, 2.55, .535), (-7.53, 1.24, -7.53), CONCRETE_D, bevel=.055)
for side in (0, 1):
    RetainingWall(side).build()
stove()
export("home/yard")
