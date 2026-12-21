"""정비소. 인양대에 건 기밀복과, 뒤 레일을 따라 한 대씩 늘어나는 장비함."""
from math import cos, sin, tau, copysign
from kit import (CONCRETE_L, GRAPHITE, INK, IVORY, MUSTARD, OLIVE, SAND, SHELL,
                 SHELL_D, box, cyl, node)
from home._facility import finish, lathe, move, section


def fabric(b, rows, sides=10, power=.74):
    """부드러운 모서리를 가진 옷감 단면. 높이, 중심, 반폭, 두께, 색."""
    def curve(k):
        return copysign(abs(k)**power, k)
    outline = [(curve(cos(tau*i/sides)), curve(sin(tau*i/sides))) for i in range(sides)]
    rings = [[(x+w*u, y, z+d*v) for u, v in outline] for y, x, z, w, d, _ in rows]
    section(b, rings, [row[-1] for row in rows[:-1]])


def stand(b):
    lathe(b, (-.27, 0, .46), [
        (.11, .704, GRAPHITE), (.193, .704, SHELL_D), (.27, .608, GRAPHITE),
        (.27, .36, SHELL), (.358, .291, SHELL), (.36, .22, None)], 20)
    box(b, (.203, 1.509, .19), (-.28, 1.078, .338), GRAPHITE, bevel=.028)
    box(b, (1.546, .149, .179), (-.223, 1.77, .345), SHELL, bevel=.04)
    for x in (-.919, .452):
        box(b, (.133, .183, .205), (x, 1.77, .345), MUSTARD, bevel=0)
    box(b, (.157, .12, .236), (-.444, 1.681, .439), GRAPHITE, bevel=.022)
    # 헬멧은 옷과 분리해서 오른쪽 받침에 따로 건다.
    box(b, (.131, .118, .47), (.411, 1.712, .546), GRAPHITE, bevel=0)
    fabric(b, [
        (1.693, .411, .719, .155, .161, GRAPHITE),
        (1.758, .411, .719, .201, .204, IVORY),
        (1.938, .411, .719, .213, .212, IVORY),
        (2.053, .411, .705, .166, .177, IVORY),
        (2.096, .411, .7, .089, .095, None)], 16)
    fabric(b, [
        (1.789, .411, .85, .127, .089, INK),
        (1.829, .411, .85, .196, .116, INK),
        (1.969, .411, .84, .188, .12, INK),
        (2.006, .411, .822, .119, .111, None)], 12, .59)


def suit(b):
    # 퍼진 어깨에서 허리띠 쪽으로 모은다. 빈 목둘레 안으로 단면을 접는다.
    x = -.444
    fabric(b, [
        (.683, x, .58, .308, .18, OLIVE),
        (.775, x, .581, .312, .184, SAND),
        (1.008, x, .587, .248, .16, GRAPHITE),
        (1.112, x, .59, .249, .165, SAND),
        (1.452, x, .587, .302, .198, SAND),
        (1.627, x, .569, .341, .186, OLIVE),
        (1.732, x, .566, .234, .153, OLIVE),
        (1.799, x, .566, .155, .144, SAND),
        (1.813, x, .566, .116, .099, INK),
        (1.739, x, .566, .108, .092, None)], 12)
    box(b, (.134, .083, .072), (x, 1.065, .751), SHELL, bevel=0)
    for s in (-1, 1):
        fabric(b, [
            (.911, x+s*.443, .721, .087, .089, GRAPHITE),
            (1.022, x+s*.443, .704, .102, .097, SAND),
            (1.241, x+s*.43, .615, .118, .125, SAND),
            (1.425, x+s*.397, .579, .126, .141, MUSTARD),
            (1.519, x+s*.37, .576, .133, .146, SAND),
            (1.629, x+s*.33, .575, .134, .143, SAND),
            (1.694, x+s*.284, .573, .081, .103, None)], 8)
        box(b, (.091, .472, .083), (x+s*.143, 1.432, .745), OLIVE,
            rot=(0, 0, -s*9), bevel=0)
    box(b, (.35, .067, .078), (x, 1.377, .792), GRAPHITE, bevel=0)


def locker(b, x):
    z = -.967
    box(b, (.824, .199, .758), (x, .203, z), GRAPHITE, bevel=0)
    box(b, (.914, 2.017, .819), (x, 1.238, z), SHELL_D, bevel=.114)
    box(b, (.808, 1.808, .144), (x, 1.23, -.567), INK, bevel=.041)
    box(b, (.747, 1.737, .151), (x, 1.233, -.522), SHELL, bevel=.045)
    # 둥근 창 테두리 안쪽을 뒤로 물리고 짙은 유리를 끼운다.
    lathe(b, (x, 1.674, 0), [
        (-.466, .289, GRAPHITE), (-.385, .283, CONCRETE_L),
        (-.356, .246, CONCRETE_L), (-.356, .207, INK),
        (-.399, .181, None)], 20, forward=True)
    box(b, (.384, .093, .089), (x, .97, -.428), GRAPHITE, bevel=0)
    for y in (.635, .745):
        box(b, (.458, .055, .052), (x, y, -.461), SHELL_D, bevel=0)
    box(b, (.153, .066, .646), (x-.172, 2.227, z), MUSTARD, bevel=0)


def build(level):
    body = node("Body")
    stand(body)
    suit(body)
    move(body, (.62, 0, .36))
    for x in (-.955, 0, .955)[:level]:
        locker(body, x)
    finish(body, f"armory_{level}", 12)
