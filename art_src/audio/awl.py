"""레일건. 두 레일의 고음이 벌어진 뒤 충격파와 긴 장비 진동이 남는다."""
from _shot import at, burst, render, sweep


for i, (pitch, impact) in enumerate(((1.0, .028), (1.032, .025), (.966, .031))):
    seed = 600 + 10 * i
    rail = burst(.106, 1750, 6900, .021, seed) * .46
    rail = rail + sweep(.117, 4680 * pitch, 805, .017, .026) * .39
    rail = rail + sweep(.094, 3840 * pitch, 455, .010, .018) * .30
    wave = sweep(.505, 246 * pitch, 108 * pitch, .016, .107) * .97
    wave = wave + burst(.515, 90, 460, .097, seed + 1) * .68
    wave = wave + burst(.215, 440, 2580, .042, seed + 2) * .44
    hum = sweep(.420, 450 * pitch, 155, .032, .086) * .23
    hum = hum + burst(.434, 110, 1150, .079, seed + 3) * .26
    render("awl", i, rail + at(impact, wave, .003) + at(.092, hum, .011), 1.82)
