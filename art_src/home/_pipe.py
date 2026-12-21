"""배관의 공통 단면과 받침. 모든 단부는 칸 경계에서 같은 위상으로 끝난다."""
from math import cos, sin, tau
from kit import CONCRETE_D, GRAPHITE, INK, MUSTARD, SHELL, SHELL_D, box
from home._facility import section

HEIGHT = .45
RADIUS = .205
LENGTH = 1.8  # 분기 칸 중심에서 이웃 칸의 바깥 변까지


def ring(x, z, dx, dz, radius=RADIUS):
    """진행 방향에 수직인 단면. 위쪽 꼭짓점을 기준으로 90도 회전해도 맞물린다."""
    return [(x+dz*radius*cos(tau*i/16), HEIGHT-radius*sin(tau*i/16),
             z-dx*radius*cos(tau*i/16)) for i in range(16)]


def arm(body, center, direction, start):
    x, z = center
    dx, dz = direction
    # 입구 안쪽으로 돌아 들어가므로 맞댄 관의 마개가 한 면에 겹치지 않는다.
    profile = [(start, RADIUS, SHELL), (.904, RADIUS, GRAPHITE),
               (.939, .261, GRAPHITE), (1.015, .261, MUSTARD), (1.112, .261, GRAPHITE),
               (1.189, .261, SHELL_D), (1.222, RADIUS, SHELL),
               (LENGTH-.055, RADIUS, SHELL_D), (LENGTH, RADIUS, GRAPHITE),
               (LENGTH, .149, INK), (LENGTH-.174, .149, None)]
    rows = [ring(x+dx*t, z+dz*t, dx, dz, r) for t, r, _ in profile]
    colors = [c for _, _, c in profile[:-1]]
    px, pz = x+dx*1.064, z+dz*1.064
    box(body, (.483, .123, .782) if dx else (.782, .123, .483), (px, .0615, pz),
        CONCRETE_D, bevel=.032)
    box(body, (.289, .26, .561) if dx else (.561, .26, .289), (px, .224, pz),
        GRAPHITE, bevel=.028, taper=(.86, .86))
    return rows, colors


def run(body, center, bend=0):
    """두 입구 사이를 한 메시로 잇는다. 곡관은 직선부와 접선을 공유한다."""
    x, z = center
    left, colors = arm(body, center, (0, -1) if bend else (-1, 0), bend)
    right, paint = arm(body, center, (1, 0), bend)
    # 돌아오는 단면은 바깥쪽에서 안쪽으로 읽고 진행 방향만 뒤집는다.
    rows = [[row[(8-i) % 16] for i in range(16)] for row in reversed(left)]
    colors.reverse()
    if bend:
        for i in range(1, 7):
            a = tau*i/24
            rows.append(ring(x+bend*(1-cos(a)), z-bend*(1-sin(a)), sin(a), cos(a)))
            colors.append(SHELL_D)
    section(body, rows+right[1:], colors+paint)
