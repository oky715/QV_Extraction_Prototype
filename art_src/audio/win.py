"""성공. 계기판의 세 음이 장3화음을 이루고 마지막 음은 길게 남는다."""
from _shot import at, burst, render, sweep
from sound_kit import fade


def bell(hz, length, fall, seed):
    body = sweep(length, hz * 1.008, hz, .008, fall)
    body = body + sweep(length, hz * 2, hz * 2, .01, fall * .61) * .36
    body = body + sweep(.183, hz * 3.07, hz * 3.07, .01, .035) * .13
    key = burst(.036, 750, 2190, .006, seed) * .12
    return key + fade(body, .009, .145)


first = bell(293.66, .495, .145, 1201)
second = bell(369.99, .510, .158, 1202)
last = bell(440, .736, .241, 1203)
render("win", 0, first * .78 + at(.158, second * .87) + at(.331, last), .56)
