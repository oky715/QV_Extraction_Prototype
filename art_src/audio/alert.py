"""발견. 짧게 찍고 위의 완전5도를 한 번 더 강하게 울린다."""
from _shot import at, burst, render, sweep
from sound_kit import fade


def call(sec, hz, fall, seed):
    reed = sweep(sec, hz * .95, hz, .003, fall)
    edge = sweep(sec, hz * 1.90, hz * 2, .003, fall * .63)
    key = burst(.019, 720, 3100, .003, seed)
    return fade(reed + edge * .32 + key * .16, a=.0004, r=.023)


first = call(.076, 660, .072, 901)
lock = call(.134, 990, .088, 902)
render("alert", 0, first * .78 + at(.091, lock, .002), .72)
