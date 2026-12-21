"""창고. 바닥의 두 적재 레일 위에 결속한 운송 케이스를 쌓는다."""
from kit import GRAPHITE, INK, MUSTARD, OLIVE, SAND, SHELL_D, box, node
from home._facility import finish, section


# 각 단계에서 추가하는 (열, 줄, 단, 외피색). 카메라에서 먼 뒤쪽부터 높이 쌓는다.
CARGO = (
    ((-1, 0, 0, SAND), (1, 0, 0, OLIVE)),
    ((-1, -1, 0, OLIVE), (1, -1, 0, SAND), (-1, 0, 1, OLIVE)),
    ((-1, -1, 1, SAND), (1, -1, 1, OLIVE), (-1, 1, 0, SAND)),
    ((1, 1, 0, OLIVE), (-1, -1, 2, OLIVE), (1, 0, 1, SAND)),
)


def runners(body):
    for side in (-1, 1):
        for dx in (-.46, .46):
            x = side*.75 + dx
            box(body, (.184, .112, 2.96), (x, .16, 0), GRAPHITE, bevel=0)
            box(body, (.192, .119, .168), (x, .165, 1.405), SHELL_D, bevel=0)


def case(body, col, row, tier, color):
    x = col*.75
    z = row*1.005 - col*.05
    # 낮은 앞줄 너머로 뒤쪽 손잡이가 보이게 한다. 뚜껑과 띠의 두께는 공통이다.
    pitch = {(-1, 1): .455, (1, 1): .558, (1, 0): .554, (1, -1): .738}.get((col, row), .68)
    y = .211 + tier*pitch
    lid = y + pitch - .68
    # 밑굽에서 뚜껑까지 하나의 외피로 잇고, 잠금선은 안으로 넣는다.
    rings = []
    profile = [
        (0, .617, .366, GRAPHITE), (.069, .678, .43, color),
        (.458, .667, .422, color), (.49, .64, .403, INK),
        (.529, .64, .403, color), (.554, .683, .434, color),
        (.616, .683, .434, color), (.661, .638, .389, None)]
    for h, w, d, _ in profile:
        c = .064
        base = y if h < .1 else lid
        rings.append([(x+a, base+h, z+b) for a, b in (
            (-w+c, -d), (w-c, -d), (w, -d+c), (w, d-c),
            (w-c, d), (-w+c, d), (-w, d-c), (-w, -d+c))])
    section(body, rings, [row[3] for row in profile[:-1]])

    for side in (-1, 1):
        # 띠를 두껍게 감아 윗단 케이스의 받침으로 쓴다.
        cross = [(.002, -.39), (.074, -.46), (.62, -.46), (.687, -.393),
                 (.687, .393), (.62, .46), (.074, .46), (.002, .39)]
        strap = [[(x+side*.46+dx, (y if h < .1 else lid)+h, z+d) for h, d in cross]
                 for dx in (-.063, .063)]
        section(body, strap, [GRAPHITE])
        box(body, (.071, .139, .372), (x+side*.661, lid+.391, z), GRAPHITE, bevel=0)
        box(body, (.304, .181, .075), (x, lid+.466, z+side*.422), INK, bevel=0)
        if color == OLIVE:
            box(body, (.18, .134, .054), (x+side*.46, lid+.426, z+.463), SHELL_D, bevel=0)
    if color == SAND:
        box(body, (.14, .051, .697), (x+col*.251, lid+.647, z), MUSTARD, bevel=0)


def build(level):
    body = node("Body")
    runners(body)
    for batch in CARGO[:level+1]:
        for cargo in batch:
            case(body, *cargo)
    finish(body, f"store_{level}", 0)
