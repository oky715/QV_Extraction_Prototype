"""산탄총. 두 총열의 어긋난 폭압 아래 낮고 넓게 퍼지는 잔향."""
from _shot import at, burst, render, sweep


for i, (pitch, gap) in enumerate(((1.0, .005), (.964, .0065), (1.038, .0042))):
    seed = 500 + 10 * i
    blast = burst(.117, 560, 4480, .017, seed) * .60
    blast = blast + at(gap, burst(.155, 325, 2600, .032, seed + 1) * .57)
    chest = sweep(.346, 197 * pitch, 64 * pitch, .012, .070) * .95
    chest = chest + burst(.385, 60, 350, .065, seed + 2) * .58
    roll = burst(.290, 110, 920, .056, seed + 3) * .31
    render("hammer", i, blast + chest + at(.052, roll, .009), 1.56)
