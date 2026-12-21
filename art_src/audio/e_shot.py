"""적 발사. 좁은 배기구에서 터지는 탁한 압력음과 뒤따르는 밸브 소리."""
from _shot import at, burst, render, sweep
from sound_kit import low


gas = burst(.112, 320, 1150, .019, 701) * .58
chamber = sweep(.130, 710, 285, .009, .026) * .71
lip = sweep(.065, 1220, 635, .006, .013) * .31
valve = burst(.078, 420, 1340, .013, 702) * .34
valve = valve + sweep(.105, 490, 248, .006, .019) * .38
shot = gas + chamber + lip + at(.032, valve)
render("e_shot", 0, low(low(shot, 2350), 2350), .94)
