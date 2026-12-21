"""소음 권총. 짧게 막힌 공기음 앞에 노리쇠가 튀고 뒤에서 걸린다."""
from _shot import at, burst, render, sweep


for i, (pitch, catch) in enumerate(((1.0, .024), (.961, .027), (1.036, .022))):
    seed = 100 + 10 * i
    puff = burst(.080, 240, 790, .008, seed) * .13
    puff = puff + sweep(.065, 590 * pitch, 285, .003, .007) * .23
    slide = burst(.022, 1460, 4750, .0025, seed + 1)
    slide = slide + sweep(.024, 2140 * pitch, 1850 * pitch, .001, .003) * .54
    lock = burst(.018, 860, 3250, .002, seed + 2) * .20
    lock = lock + sweep(.030, 1280 * pitch, 970, .001, .004) * .13
    render("sparrow", i, puff + slide + at(catch, lock), .40)
