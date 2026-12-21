"""피격. 작업복에 닿는 소리와 가슴으로 전해지는 짧은 충격."""
from _shot import at, burst, render, sweep


fabric = burst(.069, 380, 1960, .010, 1161) * .47
impact = sweep(.221, 202, 73, .014, .046)
impact = impact + burst(.148, 78, 390, .030, 1162) * .43
frame = sweep(.118, 468, 273, .012, .024) * .56
frame = frame + burst(.083, 275, 710, .017, 1163) * .25
render("hurt", 0, fabric + impact + at(.012, frame), 1.22)
