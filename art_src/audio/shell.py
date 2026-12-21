"""작은 금속 부품이 안내 홈을 스치고 스프링에 걸린다."""
from _shot import at, burst, render, sweep


guide = burst(.053, 820, 2870, .017, 1131) * .24
guide = guide + sweep(.041, 1260, 1580, .013, .010) * .17
pin = burst(.027, 1330, 4400, .003, 1132) * .44
pin = pin + sweep(.074, 2010, 1920, .002, .014) * .34
pin = pin + sweep(.046, 3225, 3210, .002, .008) * .14
pin = pin + sweep(.049, 870, 735, .004, .009) * .29
render("shell", 0, guide + at(.036, pin), .52)
