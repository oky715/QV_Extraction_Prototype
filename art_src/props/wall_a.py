"""세로 리브를 모아 친 내력벽."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from kit import CONCRETE, CONCRETE_D, export
from props._cast import Wall, side, socket

wall = Wall()
for i in range(4):
    # 리브 사이 골은 사다리꼴이다. 기단 위와 보 아래에도 닫힌 턱을 남긴다.
    shift = -.16 if i % 2 else .12
    start = -1
    centers = (-.35, .15) if i % 2 else (-.5, 0, .5)
    for center in centers:
        x = center + shift
        path = [(start, 1), (x-.155, 1), (x-.085, .815), (x+.085, .815), (x+.155, 1)]
        for (u, d), (v, e) in zip(path, path[1:]):
            wall.face([side(i, u, .27, d), side(i, u, 1.84, d),
                       side(i, v, 1.84, e), side(i, v, .27, e)],
                      CONCRETE if u != -1 and d == e == 1 else CONCRETE_D)
        for y, order in ((.27, 1), (1.84, -1)):
            wall.face([side(i, u, y, d) for u, d in path[1:][::order]], CONCRETE_D)
        start = x + .155
    wall.face([side(i, start, .27, 1), side(i, start, 1.84, 1),
               side(i, 1, 1.84, 1), side(i, 1, .27, 1)], CONCRETE_D)
wall.roof([(socket(-.58, z, .087), .09, .69) for z in (-.61, .42)] + [
    ([(.03, -.19), (.39, -.33), (.86, -.2), (.47, -.12), (.41, -.055),
      (.20, -.075), (-.23, .045)], .07, .53),
    ([(.34, -.45), (.55, -.42), (.67, -.32), (.45, -.36)], .04, .65)])
wall.finish()
export("props/wall_a")
