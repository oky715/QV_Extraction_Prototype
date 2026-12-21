"""소총. 날카로운 파열, 총열 울림, 가까운 벽에서 한 번 돌아오는 반사음."""
from _shot import at, burst, render, sweep


for i, (pitch, echo) in enumerate(((1.0, .038), (1.03, .042), (.964, .035))):
    seed = 400 + 10 * i
    crack = burst(.054, 1250, 6550, .009, seed) * .68
    barrel = sweep(.137, 370 * pitch, 109 * pitch, .006, .028) * .78
    barrel = barrel + burst(.152, 170, 1390, .026, seed + 1) * .54
    wall = burst(.128, 205, 2050, .024, seed + 2) * .22
    wall = wall + sweep(.105, 264 * pitch, 162, .009, .021) * .18
    render("longpole", i, crack + barrel + at(echo, wall, .002), 1.31)
