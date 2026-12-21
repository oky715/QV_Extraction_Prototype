"""실패. 릴레이가 끊긴 뒤 모터의 회전과 진동이 함께 느려지며 꺼진다."""
from math import exp, sin, tau

from _shot import at, burst, render, sweep
from sound_kit import RATE, Sig, fade


relay = burst(.074, 480, 2510, .011, 1211) * .34
motor = Sig()
phase = 0.0
for i, air in enumerate(burst(1.262, 108, 755, .438, 1212)):
    t = i / RATE
    speed = exp(-2.65 * max(0, t - .090))
    phase += tau * (39 + 216 * speed) / RATE
    wobble = .78 + .22 * sin(phase / 13)
    hum = sin(phase) + .48 * sin(2 * phase) + .24 * speed * sin(4 * phase)
    motor.append(wobble * (exp(-1.69 * t) * hum + .17 * air))

cut = burst(.077, 250, 1620, .012, 1213) * .15
cut = cut + sweep(.182, 162, 65, .015, .036) * .30
render("lose", 0, relay + fade(motor, .012, .455) + at(.975, cut), .68)
