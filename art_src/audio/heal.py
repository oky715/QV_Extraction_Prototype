"""치료 완료. 밸브의 숨소리 위로 부드럽게 올라가 한 음에 안착한다."""
from _shot import burst, render
from math import cos, exp, pi, sin, tau
from sound_kit import RATE, Sig, fade


chime = Sig()
phase = 0.0
for i in range(int(.474 * RATE)):
    t = i / RATE
    rise = .5 - .5 * cos(pi * min(t / .255, 1))
    phase += tau * (349 + 349 * rise) / RATE
    chime.append((sin(phase) + .15 * sin(2 * phase)) * exp(-5.8 * t))

valve = burst(.171, 470, 2060, .040, 1151) * .12
render("heal", 0, valve + fade(chime, .048, .196), .48)
