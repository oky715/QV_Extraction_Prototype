"""탄창 분리. 걸쇠가 풀리고 레일을 따라 빠지는 두 번째 소리는 가볍게."""
from _shot import at, burst, render, sweep


catch = burst(.040, 950, 4600, .005, 1111) * .43
catch = catch + sweep(.058, 1580, 1310, .003, .011) * .48
slide = burst(.123, 490, 1950, .048, 1112) * .18
lip = burst(.042, 540, 3100, .006, 1113) * .31
lip = lip + sweep(.088, 710, 427, .005, .018) * .45
render("reload", 0, catch + at(.016, slide, .024) + at(.088, lip), .75)
