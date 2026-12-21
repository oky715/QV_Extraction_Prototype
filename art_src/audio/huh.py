"""의심. 같은 탐지기의 낮은 응답. 한 박자 머뭇거리고 아래로 풀린다."""
from _shot import at, burst, render, sweep
from sound_kit import fade


def probe(sec, hz, fall, seed):
    hum = sweep(sec, hz * 1.055, hz, .012, fall)
    shell = sweep(sec, hz * 2.11, hz * 2, .012, fall * .58)
    key = burst(.023, 330, 1550, .004, seed)
    return fade(hum + shell * .20 + key * .10, a=.0004, r=.029)


first = probe(.094, 440, .083, 903)
reply = probe(.116, 293.3, .067, 904)
render("huh", 0, first + at(.116, reply * .81, .005), .58)
