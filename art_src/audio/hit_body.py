"""몸체 명중. 두꺼운 외피와 안쪽의 헐거운 고정부가 짧게 울린다."""
from _shot import at, burst, render, sweep
from sound_kit import tone


for i, (base, rim, gap) in enumerate(((282, 752, .011), (254, 716, .015), (308, 801, .009))):
    seed = 720 + 2 * i
    dent = sweep(.089, base * 1.54, base, .0026, .016) * .78
    shell = tone(.078, rim, rim * .96, decay=77) * .43
    shell = shell + tone(.052, rim * 1.58, decay=123) * .23
    strike = burst(.041, 670, 3140, .0044, seed) * .38
    bolt = burst(.026, 390, 1950, .004, seed + 1) * .18
    bolt = bolt + tone(.046, base * 1.69, decay=106) * .24
    render("hit_body", i, strike + dent + shell + at(gap, bolt), .75)
