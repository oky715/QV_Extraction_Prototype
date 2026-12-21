"""방패차 돌진. 부하가 걸린 엔진 아래 무한궤도가 바닥을 긁고 튄다."""
from math import exp, sin, tau

from _shot import at, burst, render, sweep
from sound_kit import RATE, Sig, fade


sec = .745
gravel = burst(sec, 370, 2300, .72, 931)
road = burst(sec, 75, 380, .82, 932)
motor = Sig()
phase = 0.0
for i, (grit, rumble) in enumerate(zip(gravel, road)):
    t = i / RATE
    hz = 96 + 35 * exp(-t / .051) + 4 * sin(tau * 6.5 * t) - 16 * t
    phase += tau * hz / RATE
    tread = (.5 + .5 * sin(phase / 6)) ** 3
    engine = sin(phase) + .64 * sin(2 * phase) + .39 * sin(3 * phase)
    motor.append(.46 * engine * (.77 + .23 * tread) + .32 * rumble
                 + (.12 + .32 * tread) * grit)

clutch = sweep(.165, 325, 112, .012, .035) * .75
charge = clutch + fade(motor, .001, .180)
for i, t in enumerate((.023, .091, .218, .272, .401, .526)):
    skid = burst(.098, 980, 3900, .019, 933 + i)
    charge = charge + at(t, skid * (.22 - .019 * i), .004)
render("charge", 0, charge, 1.12)
