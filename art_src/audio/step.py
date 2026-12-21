"""콘크리트 위의 작업화. 뒤꿈치와 발끝 사이의 시간, 밑창의 울림을 바꾼다."""
from _shot import at, burst, render, sweep
from sound_kit import low


for i, (hz, gap, grit, seed) in enumerate((
    (134, .031, 970, 1170), (119, .025, 850, 1185), (146, .036, 1090, 1176)
)):
    heel = burst(.049, 110, 490, .006, seed)
    sole = sweep(.085, hz * 1.55, hz, .005, .015) * .41
    dust = burst(.060, 420, grit, .014, seed + 1) * .11
    toe = burst(.052, 145, 590, .009, seed + 2) * .19
    render("step", i, low(heel + sole + dust + at(gap, toe, .003), 820), .28)
