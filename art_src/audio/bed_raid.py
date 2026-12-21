"""레이드와 사격장. 콘크리트 바닥을 타는 회전기와 멀리서 숨 쉬는 배기 덕트."""
from math import sin, tau

from _bed import N, SECONDS, SR, band, save_loop, swell


floor = band(201, 59, 46)
duct = band(202, 138, 37)
housing = band(203, 273, 32)
air = band(204, 490, 460)
load = swell(205, 11, .65, 1.13)
draft = swell(206, 17, .18, 1.0)

room = []
for i in range(N):
    t = tau * i / N
    # 전동기 부하가 바뀌어도 각 회전축은 60초에 정수 바퀴를 돈다.
    shaft = 48 * SECONDS * t + 1.3 * sin(7 * t) + .6 * sin(11 * t)
    motor = .43 * sin(shaft) + .32 * sin(2 * shaft + .9) + .16 * sin(4 * shaft)
    fan = 5701 * t + 2.4 * sin(4 * t + 1.1)
    blades = (.75 + .25 * sin(483 * t + sin(5 * t))) * sin(fan)
    base = .49 * floor[i] + load[i] * (motor + .20 * blades + .42 * duct[i])
    room.append(base + .21 * housing[i] + .17 * draft[i] * air[i])

# 배관 안에서 압력이 천천히 빠지는 소리. 날카로운 타격이나 박자를 피한다.
steam = band(207, 774, 510)
for start, duration in ((6.7, 4.6), (23.1, 6.2), (44.8, 3.9), (56.4, 5.8)):
    length = round(duration * SR)
    for j in range(length):
        i = (round(start * SR) + j) % N
        room[i] += sin(j * tau / (2 * length)) ** 2 * (.12 * steam[i] + .10 * duct[i])

save_loop("bed_raid", room)
