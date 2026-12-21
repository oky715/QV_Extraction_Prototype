"""시설 경보. 혼 스피커의 거친 배음이 한 번 크게 휘어 올랐다가 멎는다."""
from math import cos, sin, tau

from _shot import burst, render
from sound_kit import RATE, Sig, fade


sec = .919
horn = Sig()
phase = 0.0
for i, air in enumerate(burst(sec, 550, 2300, .59, 961)):
    t = i / RATE
    lift = .5 - .5 * cos(tau * t / sec)
    hz = 486 + 418 * lift + 3 * sin(tau * 14 * t)
    phase += tau * hz / RATE
    bell = sin(phase) + .36 * sin(2 * phase) + .21 * sin(3 * phase + .4)
    horn.append((.19 + .51 * lift ** 2) * (bell + .13 * air))

switch = burst(.048, 520, 2100, .007, 962) * .38
render("siren", 0, switch + fade(horn, .037, .177), .82)
