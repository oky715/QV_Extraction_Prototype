"""방전총. 축전기에서 튄 첫 아크가 불규칙하게 다시 붙으며 소멸한다."""
from _shot import at, burst, render, sweep


for i, (pitch, gaps) in enumerate(((1.0, (.009, .025, .041)),
                                   (1.045, (.012, .022, .046)),
                                   (.953, (.008, .028, .038)))):
    seed = 200 + 10 * i
    arc = burst(.039, 1530, 4200, .0035, seed) * .65
    arc = arc + sweep(.067, 3350 * pitch, 590, .006, .009) * .36
    arc = arc + sweep(.095, 620 * pitch, 192, .003, .015) * .24
    for j, t in enumerate(gaps):
        snap = burst(.014, 1250, 3950, .002, seed + j + 1)
        snap = snap + sweep(.025, 1340 * pitch, 2700 - j * 430, .002, .004) * .58
        arc = arc + at(t, snap * (.29, .19, .10)[j], .00012)
    render("spark", i, arc, (.44, .65, .48)[i])
