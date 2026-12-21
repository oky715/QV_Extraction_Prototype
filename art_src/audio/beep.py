"""조준 고정. 짧은 단음에 접점 소리만 남기고 반복 시 거친 배음을 줄인다."""
from _shot import burst, render, sweep
from sound_kit import fade


key = burst(.019, 670, 2150, .003, 905) * .22
pilot = sweep(.088, 1370, 1320, .003, .027)
overtone = sweep(.061, 2740, 2640, .003, .013) * .12
render("beep", 0, key + fade(pilot + overtone, .003, .024), .48)
