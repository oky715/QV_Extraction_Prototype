"""기계 정지. 동력이 끊겨 회전과 접촉음이 함께 느려지고 브레이크가 물린다."""
from math import exp, sin, tau

from _shot import at, burst, render, sweep
from sound_kit import RATE, Sig, fade


rotor = Sig()
phase = 0.0
for i, grit in enumerate(burst(.639, 230, 1700, .34, 951)):
    t = i / RATE
    hz = 47 + 357 * exp(-4.8 * t) + 3 * sin(tau * 11 * t)
    phase += tau * hz / RATE
    bearing = .72 + .28 * sin(phase / 12)
    whine = sin(phase) + .49 * sin(2 * phase) + .18 * sin(3 * phase)
    rotor.append(bearing * (.74 * exp(-3.4 * t) * whine + .21 * grit))

trip = burst(.062, 735, 3700, .010, 952) * .28
brake = burst(.082, 170, 1100, .014, 953) * .21
brake = brake + sweep(.150, 237, 114, .012, .032) * .34
render("die", 0, trip + fade(rotor, .002, .148) + at(.493, brake), .87)
