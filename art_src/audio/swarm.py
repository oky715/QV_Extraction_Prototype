"""기관단총. 탄피가 부딪히는 짧은 금속음까지 다음 발 전에 끝낸다."""
from _shot import at, burst, render, sweep


for i, (pitch, eject) in enumerate(((1.0, .019), (.95, .017), (1.04, .022))):
    seed = 300 + 10 * i
    crack = burst(.038, 1080, 5400, .0075, seed) * .79
    gas = burst(.066, 220, 1480, .012, seed + 1) * .43
    gas = gas + sweep(.060, 450 * pitch, 151 * pitch, .005, .013) * .57
    bolt = burst(.018, 1450, 4100, .003, seed + 2) * .21
    bolt = bolt + sweep(.023, 980 * pitch, 730, .001, .005) * .18
    render("swarm", i, crack + gas + at(eject, bolt), 1.04)
