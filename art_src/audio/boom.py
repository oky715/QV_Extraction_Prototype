"""폭발. 첫 압력파 아래로 낮은 난류가 이어지고 벽에서 반사된 소리가 퍼진다."""
from _shot import at, burst, render, sweep


crack = burst(.097, 960, 5150, .014, 801) * .53
blast = burst(.285, 180, 1760, .047, 802) * .47
wave = sweep(.580, 162, 49, .038, .116) * .96
wave = wave + sweep(.390, 305, 108, .030, .063) * .41
rumble = burst(.852, 37, 129, .173, 803) * .59
wall = burst(.540, 74, 650, .088, 804) * .31
dust = burst(.593, 123, 920, .109, 805) * .13
boom = crack + blast + wave + rumble + at(.063, wall, .008) + at(.154, dust, .024)
render("boom", 0, boom, 1.18)
