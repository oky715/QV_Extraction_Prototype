"""탄창 고정. 레일의 짧은 마찰 뒤 본체에 부딪히고 걸쇠가 되튄다."""
from _shot import at, burst, render, sweep


rail = burst(.047, 390, 1890, .026, 1121) * .24
seat = burst(.057, 420, 3550, .008, 1122) * .56
seat = seat + sweep(.111, 487, 205, .005, .023) * .95
seat = seat + sweep(.072, 938, 879, .002, .012) * .47
lock = burst(.036, 1280, 4900, .005, 1123) * .37
lock = lock + sweep(.054, 1790, 1760, .002, .010) * .26
render("loaded", 0, rail + at(.026, seat) + at(.046, lock), 1.05)
