"""공격 예고. 회전수와 기어의 맥동이 함께 빨라지고 발사 전 끊긴다."""
from math import sin, tau

from _shot import burst, render
from sound_kit import RATE, Sig, fade


# 가장 빠른 보스 탄막(0.7초)보다 느린 피치 재생에서도 먼저 끝난다.
sec = .644
brush = burst(sec, 290, 1550, 1.8, 921)
motor = Sig()
phase = 0.0
for i, grain in enumerate(brush):
    t = i / RATE
    u = t / sec
    hz = 102 + 238 * u ** 1.53 + 1.9 * sin(tau * 8 * t)
    phase += tau * hz / RATE
    teeth = .76 + .24 * sin(phase / 15)
    coil = sin(phase) + .53 * sin(phase * 2) + (.08 + .24 * u) * sin(phase * 3)
    motor.append((.23 + .57 * u) * teeth * (coil + .14 * grain))

relay = burst(.062, 400, 2100, .010, 922) * .16
render("rev", 0, relay + fade(motor, .005, .061), .87)
