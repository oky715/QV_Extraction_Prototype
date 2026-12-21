"""거점. 옹벽 너머의 바람, 난로 안에서 부서지는 숯과 느리게 겹치는 화음."""
import random
from math import exp, sin, tanh, tau

from _bed import N, SECONDS, SR, band, save_loop, swell


wind = band(301, 122, 138)
eaves = band(302, 383, 193)
gust = swell(303, 14, .42, 1.14)
fire = band(304, 253, 255)
flame = swell(305, 191, .43, 1.0)
room = [gust[i] * (.43 * wind[i] + .14 * gust[i] * eaves[i])
        + .29 * flame[i] * fire[i] for i in range(N)]

# 공통음 D와 A를 두고 15초마다 나머지 성부를 교차시킨다.
chords = ((185, 277.18), (164.81, 246.94), (196, 246.94), (164.81, 277.18))
for i in range(N):
    t = tau * i / N
    room[i] += (.27 + .05 * sin(3 * t)) * sin(round(146.83 * SECONDS) * t + .32 * sin(5 * t))
    room[i] += (.19 + .04 * sin(4 * t)) * sin(220 * SECONDS * t + .51 * sin(7 * t))

for k, notes in enumerate(chords):
    for j in range(N // 2):
        i = (k * N // 4 + j - N // 8) % N
        t = j * tau / SR
        gain = sin(t / SECONDS) ** 2
        for hz in notes:
            phase = hz * t + .38 * sin(.19 * t + k)
            room[i] += gain * (.18 * sin(phase) + .028 * sin(2 * phase + .4))

# 짧은 숯불 소리는 불규칙한 무리로 생기고, 일부만 낮게 울린다.
rng = random.Random(306)
embers = band(307, 1070, 670)
for _ in range(82):
    start = rng.randrange(N)
    for _ in range(rng.randint(1, 5)):
        start += round(SR * rng.uniform(.025, .24))
        fall = rng.uniform(.008, .044)
        power = rng.uniform(.12, .56)
        hz = rng.uniform(330, 740)
        for j in range(round(9 * fall * SR)):
            i = (start + j) % N
            t = j / SR
            env = (1 - exp(-t / .0015)) * exp(-t / fall)
            room[i] += power * env * (.78 * embers[i] + .46 * sin(tau * hz * t))

# 큰 돌풍과 숯불이 겹치는 순간만 완만하게 눌러 준 뒤 대역을 제한한다.
save_loop("bed_home", [tanh(v / 2.5) for v in room])
