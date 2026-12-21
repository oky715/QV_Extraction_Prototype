"""운송 케이스. 걸쇠가 풀리면 뚜껑이 들리고 힌지가 멈춘다."""
from _shot import at, burst, render, sweep
from sound_kit import fade


clasp = burst(.055, 810, 3600, .007, 1181) * .41
clasp = clasp + sweep(.081, 1450, 1230, .003, .014) * .48
release = burst(.071, 310, 2070, .011, 1182) * .34
release = release + sweep(.115, 420, 246, .006, .024) * .65
hinge = burst(.229, 195, 980, .168, 1183) * .19
hinge = hinge + sweep(.219, 307, 573, .099, .161) * .17
stop = burst(.053, 185, 1340, .008, 1184) * .26
stop = stop + sweep(.090, 247, 137, .008, .020) * .43
render("crate", 0, clasp + at(.042, release)
       + at(.077, fade(hinge, .053, .075)) + at(.293, stop), .82)
