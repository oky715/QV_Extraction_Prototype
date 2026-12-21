"""약점 개방. 빗장이 젖혀지고 증기 사이로 열린 관 두 개가 함께 울린다."""
import math

from _shot import at, burst, render, sweep
from sound_kit import RATE, Sig


latch = burst(.049, 630, 3500, .007, 911) * .35
latch = latch + sweep(.072, 750, 345, .006, .013) * .65
stop = burst(.042, 1200, 4400, .006, 912) * .23
stop = stop + sweep(.085, 1670, 1530, .004, .019) * .38

# 고압 분출 뒤 고역이 먼저 빠지고 낮은 기류가 남는다.
jet = burst(.510, 2550, 5400, .083, 913) * .24
air = burst(.811, 820, 3100, .251, 914) * .22
steam = Sig(v * (1 + .09 * math.sin(math.tau * 13 * i / RATE))
            for i, v in enumerate(jet + air))

# 두 음은 같은 순간에 열어 탐지 신호의 두 박자와 구분한다.
pipes = sweep(.605, 830, 748, .057, .209) * .32
pipes = pipes + sweep(.605, 1245, 1122, .057, .187) * .22
vent = latch + at(.036, stop) + at(.009, steam, .016) + at(.052, pipes, .058)
render("vent", 0, vent, .98)
