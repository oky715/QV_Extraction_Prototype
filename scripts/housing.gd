class_name Housing
extends RefCounted
## 거점 격자. 칸 계산, 배치 검사, 붙여 놓았을 때의 효과만 맡는다. 그리기는 home.gd가 한다.
## 배치 하나는 {"id", "x", "y", "r"}이다. x, y는 왼쪽 위 칸, r은 90도 회전 여부다.


static func item(id: String) -> Dictionary:
	return Game.house.items[id]


static func is_facility(id: String) -> bool:
	return item(id).get("facility", false)


static func size_of(p: Dictionary) -> Vector2i:
	var s: Array = item(p.id).size
	return Vector2i(int(s[1]), int(s[0])) if int(p.get("r", 0)) % 2 == 1 else Vector2i(int(s[0]), int(s[1]))


static func cells(p: Dictionary) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var s := size_of(p)
	for i in s.x:
		for j in s.y:
			out.append(Vector2i(int(p.x) + i, int(p.y) + j))
	return out


static func blocked() -> Dictionary:
	var out := {}
	for f in Game.house.fixed:
		for i in int(f.w):
			for j in int(f.h):
				out[Vector2i(int(f.x) + i, int(f.y) + j)] = true
	return out


## 격자 안이고, 고정물이나 다른 배치와 겹치지 않으면 놓을 수 있다.
static func fits(p: Dictionary, layout: Array) -> bool:
	var g: Array = Game.house.grid
	var bad := blocked()
	for q in layout:
		for c in cells(q):
			bad[c] = true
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
		for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			if mine.has(c + d):
				return true
	return false


## 이 배치가 효과를 주는 시설. 없으면 빈 배열.
static func partners(p: Dictionary, layout: Array) -> Array:
	var want: String = item(p.id).get("near", "")
	var out := []
	if want == "":
		return out
	for q in layout:
		if q != p and is_facility(q.id) and (want == "*" or q.id == want) and touching(p, q):
			out.append(q)
	return out


## 배치 효과 합계. 같은 물건은 cap 개까지만 센다.
static func bonus(layout: Array) -> Dictionary:
	var out := {"bag": 0.0, "hp": 0.0, "heal": 0.0}
	var used := {}
	for p in layout:
		var d := item(p.id)
		if not d.has("bonus") or d.bonus.has("discount") or partners(p, layout).is_empty():
			continue
		if int(used.get(p.id, 0)) >= int(d.get("cap", 99)):
			continue
		used[p.id] = int(used.get(p.id, 0)) + 1
		for k in d.bonus:
			out[k] += float(d.bonus[k])
	return out


static func discount(fac: String, layout: Array) -> float:
	var best := 0.0
	for p in layout:
		var d := item(p.id)
		if d.has("bonus") and d.bonus.has("discount"):
			for q in partners(p, layout):
				if q.id == fac:
					best = maxf(best, float(d.bonus.discount))
	return best


## 만들 재료(고철, 회로, 코어와 기계 부품)가 다 있는가.
static func can_make(id: String) -> bool:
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
	if b.bag > 0:
		out.append("가방 +%d" % b.bag)
	if b.hp > 0:
		out.append("최대 체력 +%d" % b.hp)
	if b.heal > 0:
		out.append("구급낭 회복 +%d" % b.heal)
	return " · ".join(out)


## 예전 저장이나 깨진 배치는 시작 배치로 되돌리고, 빠진 시설은 빈자리에 채운다.
static func repair(layout: Array) -> Array:
	var out := []
	for p in layout:
		if p is Dictionary and p.has("id") and Game.house.items.has(p.id) and fits(p, out):
			out.append({"id": p.id, "x": int(p.x), "y": int(p.y), "r": int(p.get("r", 0)) % 2})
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
	var best := {}
	var best_d := INF
	for r in 2:
		for y in int(g[1]):
			for x in int(g[0]):
				var p := {"id": id, "x": x, "y": y, "r": r}
				var d := (Vector2(x, y) + Vector2(size_of(p)) * 0.5).distance_to(mid) + r * 0.5
				if d < best_d and fits(p, layout):
					best = p
					best_d = d
	return best
