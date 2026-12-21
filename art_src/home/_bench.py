"""무기 작업대. 뒤쪽 공구판 위로 짧은 캔틸레버 처마를 얹는다."""
from kit import (CONCRETE, CONCRETE_D, CONCRETE_L, SHELL, SHELL_D, SAND,
                 GRAPHITE, INK, MUSTARD, IVORY, box, cyl, node)
from home._facility import finish, lathe
from props._platform import surface


def table(b):
    # 한쪽은 서랍장, 반대쪽은 속이 열린 주물 다리.
    for x in (-1.14, .47):
        box(b, (.43, .15, .92), (x, .18, .19), GRAPHITE, bevel=.04)
        box(b, (.34, .78, .81), (x, .58, .19), SHELL_D, taper=(.84, .77), bevel=.055)
    box(b, (.225, .45, .064), (-1.14, .549, .546), GRAPHITE,
        rot=(-7, 0, 0), bevel=.019)
    box(b, (1.67, .17, .15), (-.34, .38, -.078), GRAPHITE, bevel=0)
    box(b, (.66, .74, .85), (.344, .588, .188), GRAPHITE, bevel=.05)
    for y in (.43, .76):
        box(b, (.556, .295, .08), (.344, y, .615), SHELL, bevel=.02)
        box(b, (.345, .079, .08), (.344, y+.055, .661), INK, bevel=0)
    box(b, (2.26, .145, .91), (-.33, .925, .19), INK, bevel=.04)
    box(b, (2.34, .15, 1.055), (-.33, 1.021, .19), SAND, bevel=.042)
    # 교체식 작업 매트와 상판 끝을 감싸는 식별 띠.
    box(b, (1.45, .053, .72), (-.315, 1.079, .217), SHELL_D, bevel=.015)
    box(b, (.203, .165, 1.068), (-1.276, 1.023, .19), MUSTARD, bevel=.033)


def hammer(b):
    # 거점 크기에 맞춰 해머의 쌍열·흰 덮개·꺾인 개머리판만 남긴다.
    for z in (-.224, -.09):
        cyl(b, .056, .68, (-.733, 1.593, z), SHELL_D, axis="x", sides=8, bevel=0)
        cyl(b, .068, .117, (-1.06, 1.593, z), SHELL, axis="x", sides=8, bevel=0)
    box(b, (.4, .132, .246), (-.419, 1.545, -.157), GRAPHITE, bevel=.026)
    box(b, (.244, .099, .252), (-.654, 1.514, -.157), IVORY, bevel=.024)
    box(b, (.36, .158, .268), (-.232, 1.596, -.157), IVORY, bevel=.03)
    box(b, (.08, .171, .278), (-.284, 1.598, -.157), MUSTARD, bevel=0)
    box(b, (.36, .137, .151), (.041, 1.506, -.157), SHELL,
        rot=(0, 0, -21), bevel=.018)
    box(b, (.205, .183, .147), (.224, 1.457, -.157), IVORY, bevel=.028)
    box(b, (.066, .206, .159), (.332, 1.454, -.157), INK, bevel=0)
    for x, y in ((-.75, 1.444), (.22, 1.346)):
        box(b, (.083, .071, .35), (x, y, -.19), SHELL, bevel=0)


def tool_wall(b):
    box(b, (2.29, 1.02, .156), (-.335, 1.477, -.404), SHELL, bevel=.045)
    box(b, (2.13, .779, .068), (-.335, 1.536, -.335), INK, bevel=.02)
    for x in (-1.345, .675):
        box(b, (.113, 1.747, .145), (x, .986, -.52), SHELL_D, bevel=0)
    hammer(b)
    # 공구판 오른쪽에는 길이가 다른 스패너 두 자루를 건다.
    for x, y in ((.446, 1.63), (.62, 1.52)):
        box(b, (.062, .355, .074), (x, y-.103, -.274), SAND, bevel=0)
        for sign in (-1, 1):
            box(b, (.058, .122, .081), (x+.043*sign, y+.091, -.271),
                SHELL, rot=(0, 0, -22*sign), bevel=0)


def tank(b):
    # 하나의 회전체로 밑굽에서 둥근 어깨, 감압기까지 잇는다.
    lathe(b, (1.194, 0, .04), [
        (.113, .378, GRAPHITE), (.25, .378, INK), (.304, .314, SHELL_D),
        (.395, .354, SHELL), (1.157, .354, MUSTARD), (1.362, .354, SHELL),
        (1.49, .354, SHELL), (1.613, .301, SHELL), (1.692, .185, GRAPHITE),
        (1.701, .116, INK), (1.844, .116, SHELL_D), (1.861, .07, None)], 20)
    # 배관은 공구를 가로지르지 않게 뒤로 꺾어 벽 측면에 체결한다.
    cyl(b, .067, .482, (1.194, 1.788, -.17), GRAPHITE, axis="z", sides=8, bevel=0)
    cyl(b, .067, .484, (.98, 1.788, -.395), GRAPHITE, axis="x", sides=8, bevel=0)
    cyl(b, .101, .148, (.908, 1.788, -.395), MUSTARD, axis="x", sides=8, bevel=0)
    cyl(b, .138, .158, (1.194, 1.845, .123), GRAPHITE, axis="z", bevel=0)
    cyl(b, .1, .052, (1.194, 1.845, .187), IVORY, axis="z", bevel=0)


def canopy(b):
    # 양쪽 부벽에 걸친 처마는 앞쪽 아래를 45도로 깎는다.
    def cast(a, end, outline, color):
        n = len(outline)
        points = [(x, y, z) for x in (a, end) for z, y in outline]
        faces = [list(range(n)), list(reversed(range(n, 2*n)))]
        faces += [(i, i+n, (i+1)%n+n, (i+1)%n) for i in range(n)]
        surface(b, points, faces, color)

    for x in (-1.159, .503):
        cast(x-.167, x+.167, [(-1.096, .115), (-.544, .115), (-.544, .41),
                              (-.689, .6), (-.689, 1.75), (-.36, 2.079),
                              (-.36, 2.198), (-1.096, 2.198)], CONCRETE)
    cast(-1.405, .796, [(-1.177, 2.055), (-.116, 2.055), (.034, 2.205),
                        (.034, 2.264), (-1.177, 2.264)], CONCRETE_D)
    for a, end in ((-1.425, -.813), (-.764, .823)):
        cast(a, end, [(-1.222, 2.228), (.066, 2.228), (.066, 2.342),
                      (.01, 2.379), (-1.154, 2.379), (-1.222, 2.33)], CONCRETE_L)
    for x in (.27, .46, .65):
        box(b, (.09, .055, .634), (x, 2.369, -.625), CONCRETE_D, bevel=0)


def build(level):
    body = node("Body")
    for add in (table, tool_wall, tank, canopy)[:level+1]:
        add(body)
    finish(body, f"bench_{level}", 13, (0, 0, .43))
