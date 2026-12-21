"""장갑 파괴. 체결부가 차례로 뜯기고 휜 판이 떨어지면서 잔조각이 튄다."""
from _shot import at, burst, render, sweep
from sound_kit import tone


snap = burst(.070, 900, 5200, .011, 761) * .66
sheet = sweep(.225, 675, 293, .078, .055) * .53
sheet = sheet + sweep(.187, 1275, 618, .065, .040) * .31
tear = snap + sheet + burst(.260, 170, 930, .056, 762) * .38

# 리벳 사이가 좁아지며 뜯기는 간격이 짧아진다.
for i, t in enumerate((.024, .067, .099, .128, .146, .159, .167)):
    pitch = 1890 - 162 * i
    rip = burst(.063, pitch * .58, pitch * 2.8, .009, 770 + i) * .40
    rip = rip + sweep(.078, pitch, pitch * .52, .018, .014) * .35
    tear = tear + at(t, rip, .0005)

drop = burst(.170, 125, 1170, .029, 780) * .44
for hz, amp in ((194, .63), (491, .38), (828, .26)):
    drop = drop + tone(.312, hz, hz * .97, decay=17) * amp
tear = tear + at(.203, drop)
for i, (t, hz, amp) in enumerate(((.252, 2350, .19), (.318, 1620, .14), (.406, 1820, .08))):
    chip = burst(.029, 1480, 5800, .004, 790 + i) + tone(.148, hz, decay=34)
    tear = tear + at(t, chip * amp)
render("break", 0, tear, .92)
