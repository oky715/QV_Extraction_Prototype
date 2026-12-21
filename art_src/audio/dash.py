"""구르기. 소매가 스친 뒤 바람이 부풀고 등판의 천이 다시 쓸린다."""
from _shot import at, burst, render
from sound_kit import fade, low


cuff = burst(.081, 580, 2650, .019, 1101) * .34
air = low(burst(.234, 110, 680, .112, 1102), 670)
fold = burst(.119, 350, 1770, .033, 1103) * .33
strap = burst(.064, 770, 2180, .014, 1104) * .14
render("dash", 0, cuff + fade(air, .056, .090)
       + at(.089, fold, .021) + at(.138, strap, .005), .54)
