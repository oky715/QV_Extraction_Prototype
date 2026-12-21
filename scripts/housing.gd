class_name Housing
extends RefCounted
## 거점 격자. 칸 계산, 배치 검사, 붙여 놓았을 때의 효과만 맡는다. 그리기는 home.gd가 한다.
## 배치 하나는 {"id", "x", "y", "r"}이다. x, y는 차지한 칸 묶음의 왼쪽 위, r은 90도씩 돌린 횟수(0~3)다.
## 물건은 직사각형(size) 말고도 ㅡ, ㄱ, ㅗ 같은 모양(cells)을 가질 수 있다.
## 같은 무리(family)의 물건은 모양이 달라도 효과가 같고, 어디에 어떻게 놓느냐로 효율이 갈린다.

const SIDES: Array[Vector2i] = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]


static func item(id: String) -> Dictionary:
	return Game.house.items[id]


static func is_facility(id: String) -> bool:
	return item(id).get("facility", false)


static func family(id: String) -> String:
	return item(id).get("family", "")


static func fam(id: String) -> Dictionary:
	return Game.house.families.get(family(id), {})


# ---------- 모양 ----------

## 돌리지 않은 모양. (0,0)이 왼쪽 위다.
static func shape(id: String) -> Array[Vector2i]:
	var d := item(id)
	var out: Array[Vector2i] = []
	if d.has("cells"):
		for c in d.cells:
			out.append(Vector2i(int(c[0]), int(c[1])))
	else:
		for i in int(d.size[0]):
			for j in int(d.size[1]):
				out.append(Vector2i(i, j))
	return out


## r번 돌린 모양. 위에서 볼 때 반시계로 90도씩 돌리고(모델의 rotation.y와 같은 방향), 왼쪽 위를 (0,0)에 맞춘다.
static func turned(id: String, r: int) -> Array[Vector2i]:
	var out := shape(id)
	for _k in posmod(r, 4):
		for i in out.size():
			out[i] = Vector2i(out[i].y, -out[i].x)
	var lo := Vector2i(999, 999)
	for c in out:
		lo = Vector2i(mini(lo.x, c.x), mini(lo.y, c.y))
	for i in out.size():
		out[i] -= lo
	return out


static func cells(p: Dictionary) -> Array[Vector2i]:
	var out := turned(p.id, int(p.get("r", 0)))
	var at := Vector2i(int(p.x), int(p.y))
	for i in out.size():
		out[i] += at
	return out


## 차지한 칸을 감싸는 상자의 크기.
static func size_of(p: Dictionary) -> Vector2i:
	var s := Vector2i.ZERO
	for c in turned(p.id, int(p.get("r", 0))):
		s = Vector2i(maxi(s.x, c.x + 1), maxi(s.y, c.y + 1))
	return s


static func blocked() -> Dictionary:
	var out := {}
	for f in Game.house.fixed:
		for i in int(f.w):
			for j in int(f.h):
				out[Vector2i(int(f.x) + i, int(f.y) + j)] = true
	return out


static func taken(layout: Array) -> Dictionary:
	var bad := blocked()
	for q in layout:
		for c in cells(q):
			bad[c] = true
	return bad


## 격자 안이고, 고정물이나 다른 배치와 겹치지 않으면 놓을 수 있다.
static func fits(p: Dictionary, layout: Array, bad := {}) -> bool:
	var g: Array = Game.house.grid
	if bad.is_empty():
		bad = taken(layout)
	for c in cells(p):
		if c.x < 0 or c.y < 0 or c.x >= int(g[0]) or c.y >= int(g[1]) or bad.has(c):
			return false
	return true


static func at(c: Vector2i, layout: Array) -> int:
	for i in layout.size():
		if c in cells(layout[i]):
			return i
	return -1


## 변을 맞대고 있으면 붙은 것으로 본다. 모서리만 닿는 것은 치지 않는다.
static func touching(a: Dictionary, b: Dictionary) -> bool:
	var mine := {}
	for c in cells(a):
		mine[c] = true
	for c in cells(b):
		for d in SIDES:
			if mine.has(c + d):
				return true
	return false


# ---------- 시즌 ----------

static func season() -> Dictionary:
	var ss: Array = Game.house.seasons
	return ss[posmod(int(Game.save.get("season", 0)), ss.size())]


static func rule() -> String:
	return season().get("rule", "")


## 이번 시즌에 새로 만들 수 있는가. 장식은 언제나 만들 수 있다. 이미 가진 물건은 시즌과 상관없이 놓을 수 있다.
static func in_season(id: String) -> bool:
	if is_facility(id):
		return false
	if not fam(id).has("bonus") and family(id) != "pipe":
		return true
	return id in season().get("make", [])


# ---------- 효과 ----------

## p에 이어진 배관 묶음. 배관 시즌에만 쓴다.
static func pipe_net(p: Dictionary, layout: Array) -> Array:
	var net := []
	var todo := []
	for q in layout:
		if family(q.id) == "pipe" and q != p and touching(p, q):
			todo.append(q)
	while not todo.is_empty():
		var a: Dictionary = todo.pop_back()
		if a in net:
			continue
		net.append(a)
		for q in layout:
			if family(q.id) == "pipe" and not q in net and touching(a, q):
				todo.append(q)
	return net


## p가 닿는 시설. 배관 시즌에는 배관 줄을 거쳐 닿아도 된다.
static func reach(p: Dictionary, layout: Array) -> Array:
	var out := []
	var via := [p]
	if rule() == "pipe" and family(p.id) != "pipe":
		via.append_array(pipe_net(p, layout))
	for q in layout:
		if q == p or not is_facility(q.id) or q in out:
			continue
		for v in via:
			if touching(v, q):
				out.append(q)
				break
	return out


## 이 배치가 효과를 주는 시설. 없으면 빈 배열.
static func partners(p: Dictionary, layout: Array) -> Array:
	var want: String = fam(p.id).get("near", "")
	if want == "":
		return []
	return reach(p, layout).filter(func(q): return want == "*" or q.id == want)


## 시즌 규칙이 키우는 배율.
static func mult(p: Dictionary, layout: Array) -> float:
	match rule():
		"overload":
			for q in layout:
				if family(q.id) == "dynamo" and touching(p, q):
					return 2.0
		"cluster":
			for q in layout:
				if q != p and family(q.id) == family(p.id) and touching(p, q):
					return 1.5
	return 1.0


## 배치 효과 합계. 무리마다 cap 개까지, 배율이 큰 것부터 센다.
static func bonus(layout: Array) -> Dictionary:
	var out := {"bag": 0.0, "hp": 0.0, "heal": 0.0}
	var got := {}
	for p in layout:
		var f := fam(p.id)
		if not f.has("bonus") or f.bonus.has("discount") or partners(p, layout).is_empty():
			continue
		if not got.has(family(p.id)):
			got[family(p.id)] = []
		got[family(p.id)].append(mult(p, layout))
	for k in got:
		var m: Array = got[k]
		m.sort()
		m.reverse()
		var f: Dictionary = Game.house.families[k]
		for i in mini(m.size(), int(f.get("cap", 99))):
			for b in f.bonus:
				out[b] += float(f.bonus[b]) * float(m[i])
	return out


static func discount(fac: String, layout: Array) -> float:
	var best := 0.0
	for p in layout:
		var f := fam(p.id)
		if f.has("bonus") and f.bonus.has("discount"):
			for q in partners(p, layout):
				if q.id == fac:
					best = maxf(best, float(f.bonus.discount))
	return best


## p를 놓으면 무엇이 달라지는지. 놓기 전에 보여 준다.
static func gain(p: Dictionary, layout: Array) -> String:
	var a := bonus(layout)
	var with := layout.duplicate()
	with.append(p)
	var b := bonus(with)
	var out := []
	for k in [["bag", "가방"], ["hp", "최대 체력"], ["heal", "구급낭 회복"]]:
		var d := roundi(b[k[0]] - a[k[0]])
		if d != 0:
			out.append("%s %+d" % [k[1], d])
	for fac in ["bench", "armory", "garden", "store"]:
		var d := roundi((discount(fac, with) - discount(fac, layout)) * 100.0)
		if d != 0:
			out.append("%s 올리기 고철 %+d%%" % [item(fac).name, -d])
	return " · ".join(out)


# ---------- 재료 ----------

## 만들 재료(고철, 회로, 코어와 기계 부품)가 다 있고, 이번 시즌에 나오는 물건인가.
static func can_make(id: String) -> bool:
	if not in_season(id):
		return false
	var d := item(id)
	var c: Array = d.get("cost", [0, 0, 0])
	var s: Dictionary = Game.save
	if s.scrap < c[0] or s.chip < c[1] or s.core < c[2]:
		return false
	var parts: Dictionary = d.get("parts", {})
	for k in parts:
		if int(s.parts.get(k, 0)) < int(parts[k]):
			return false
	return true


static func spend(id: String) -> void:
	var d := item(id)
	var c: Array = d.get("cost", [0, 0, 0])
	var s: Dictionary = Game.save
	s.scrap -= int(c[0])
	s.chip -= int(c[1])
	s.core -= int(c[2])
	var parts: Dictionary = d.get("parts", {})
	for k in parts:
		s.parts[k] = int(s.parts.get(k, 0)) - int(parts[k])


static func placed(id: String, layout: Array) -> int:
	return layout.filter(func(q): return q.id == id).size()


static func effect_text(b: Dictionary) -> String:
	var out := []
	if roundi(b.bag) > 0:
		out.append("가방 +%d" % roundi(b.bag))
	if roundi(b.hp) > 0:
		out.append("최대 체력 +%d" % roundi(b.hp))
	if roundi(b.heal) > 0:
		out.append("구급낭 회복 +%d" % roundi(b.heal))
	return " · ".join(out)


## 예전 저장이나 깨진 배치는 시작 배치로 되돌리고, 빠진 시설은 빈자리에 채운다.
static func repair(layout: Array) -> Array:
	var out := []
	for p in layout:
		if p is Dictionary and p.has("id") and Game.house.items.has(p.id):
			var q := {"id": p.id, "x": int(p.x), "y": int(p.y), "r": posmod(int(p.get("r", 0)), 4)}
			if fits(q, out):
				out.append(q)
	for s in Game.house.start:
		if placed(s.id, out) == 0:
			var p: Dictionary = s.duplicate()
			if not fits(p, out):
				p = free_spot(p.id, out)
			if not p.is_empty():
				out.append(p)
	return out


## 가운데에서 가장 가까운 빈자리. 돌리지 않은 방향을 먼저 본다.
static func free_spot(id: String, layout: Array) -> Dictionary:
	var g: Array = Game.house.grid
	var mid := Vector2(float(g[0]), float(g[1])) * 0.5
	var bad := taken(layout)
	var best := {}
	var best_d := INF
	for r in 4:
		for y in int(g[1]):
			for x in int(g[0]):
				var p := {"id": id, "x": x, "y": y, "r": r}
				var d := (Vector2(x, y) + Vector2(size_of(p)) * 0.5).distance_to(mid) + r * 0.5
				if d < best_d and fits(p, layout, bad):
					best = p
					best_d = d
	return best
