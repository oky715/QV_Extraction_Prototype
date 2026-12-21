"""코어 관통. 충격 직후 한 옥타브 가까이 치솟고 위 배음이 뒤늦게 열린다."""
import math

from _shot import burst, render, sweep
from sound_kit import RATE, Sig


def shimmer(start, end, rise):
    # 한 번의 상승음에서 배음을 열어 변형마다 위상 간섭으로 세기가 달라지지 않게 한다.
    octave = sweep(.154, start * 2, end * 2, rise, .036)
    third = sweep(.154, start * 3, end * 3, rise, .027)
    out = Sig()
    for i, (a, b) in enumerate(zip(octave, third)):
        t = i / RATE
        swell = math.exp(-((t - .043) / .019) ** 2)
        out.append(a * (.29 + .67 * swell) + b * (.08 + .54 * swell))
    return out


for i, (start, end, rise) in enumerate(((530, 1060, .023), (493, 1000, .020), (564, 1110, .026))):
    strike = burst(.032, 900, 4250, .0036, 740 + i) * .29
    punch = sweep(.048, 430, 215, .004, .009) * .43
    lift = sweep(.172, start, end, rise, .036) * .76
    render("hit_core", i, strike + punch + lift + shimmer(start, end, rise), .70)
