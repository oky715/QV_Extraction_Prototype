"""탄이 없는 공이. 얇은 스프링과 마른 타격만 남긴다."""
from _shot import at, burst, render, sweep


spring = burst(.019, 1480, 3750, .004, 1141) * .30
stop = burst(.028, 780, 5350, .003, 1142) * .61
stop = stop + sweep(.046, 1140, 960, .002, .006) * .67
stop = stop + sweep(.032, 2470, 2150, .003, .004) * .29
render("empty", 0, spring + at(.009, stop), .82)
