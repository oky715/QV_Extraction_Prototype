"""깊은 창턱과 좁은 수평 채광창."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from kit import CONCRETE, CONCRETE_D, GRAPHITE, INK, export
from props._cast import Wall

wall = Wall()
for i in range(4):
    wall.recess(i, [
        (-.83, .83, .79, 1.73, 1),
        (-.74, .74, .96, 1.63, .86),
        (-.69, .69, 1.01, 1.57, .79),
        (-.62, .62, 1.09, 1.45, .79),
        (-.62, .62, 1.09, 1.45, .655),
    ], [CONCRETE_D, CONCRETE_D, GRAPHITE, GRAPHITE, GRAPHITE], INK)
wall.roof([
    ([(-.88, .42), (-.61, .33), (-.43, .37), (-.23, .28), (.16, .23),
      (-.09, .42), (-.48, .58), (-.71, .56)], .055, .54),
    ([(.13, .16), (.53, -.09), (.82, -.12), (.48, .045)], .07, .65),
    ([(.41, -.09), (.31, -.28), (.28, -.63), (.4, -.35), (.5, -.15)], .05, .55)])
wall.finish()
export("props/wall_b")
