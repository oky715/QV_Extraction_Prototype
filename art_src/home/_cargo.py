"""고철 선반의 운송 케이스. 긴 축은 x, 꺾이는 선반에서는 z로 돌린다."""
from kit import GRAPHITE, INK, MUSTARD, SAND, box
from home._facility import section
from home._salvage import casting, rounded


def cargo(body, x, y, z, length, color, turn=False, mark=True):
    def at(u, h, v):
        return (x-v, y+h, z+u) if turn else (x+u, y+h, z+v)

    def size(w, h, d):
        return (d, h, w) if turn else (w, h, d)

    profile = [(0, length-.08, .69, .06, color), (.05, length, .77, .08, color),
               (.28, length, .77, .08, INK), (.33, length-.02, .76, .08, color),
               (.36, length+.018, .79, .08, color), (.43, length+.018, .79, .08, color),
               (.47, length-.066, .71, .06, None)]
    casting(body, [(y+h, d if turn else w, w if turn else d, r, paint)
                   for h, w, d, r, paint in profile], x, z)
    for s in (-1, 1):
        section(body, [[at(s*length*.31+du, .235-v, -u)
                        for u, v in rounded(.827, .51, .06, 1)]
                       for du in (-.053, .053)], [GRAPHITE])
        box(body, size(.23, .122, .063), at(0, .28, s*.387), INK, bevel=0)
    if mark and color == SAND:
        box(body, size(.114, .052, .63), at(-.1, .45, 0), MUSTARD, bevel=0)
