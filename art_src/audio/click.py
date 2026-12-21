"""메뉴의 고무 버튼. 짧고 둥근 접점과 약한 복귀음."""
from math import exp

from _shot import at, burst, render
from sound_kit import RATE, Sig, low


# 접점이 눌렸다 돌아오는 한 주기만 남겨 반복할 때 잔향이 쌓이지 않게 한다.
cap = Sig()
for i in range(int(.006 * RATE)):
    x = (i / RATE - .0024) / .00024
    cap.append(x * exp(-.5 * x * x))

touch = burst(.013, 350, 1160, .0018, 1191) * .18
back = burst(.017, 310, 850, .002, 1192) * .033
render("click", 0, low(touch + cap + at(.011, back), 1250), .22)
