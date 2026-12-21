"""내려찍기. 충격 직후 바닥과 철골이 공명하고 잔돌이 뒤늦게 떨어진다."""
from _shot import at, burst, render, sweep


strike = burst(.084, 350, 2900, .010, 941) * .48
ground = sweep(.619, 164, 54, .019, .129) * 1.25
frame = sweep(.341, 363, 222, .011, .079) * .78
# 작은 스피커에서도 철골이 울린 뒤 바닥이 가라앉는 순서를 남긴다.
frame = frame + sweep(.218, 645, 417, .008, .044) * .42
concrete = burst(.523, 49, 226, .111, 942) * .40
rebound = sweep(.302, 142, 73, .009, .064) * .41
impact = strike + ground + frame + concrete + at(.074, rebound, .003)
for i, t in enumerate((.104, .157, .235, .273)):
    grit = burst(.089, 470, 2500, .013, 943 + i)
    impact = impact + at(t, grit * (.13 - .027 * i))
render("slam", 0, impact, 1.05)
