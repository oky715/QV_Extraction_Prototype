class_name Inv
extends RefCounted
## 실물 아이템 규칙: 총의 등급과 특성, 가방 항목의 무게와 칸.
## 총 한 자루는 {"id": 종류, "g": 등급, "tr": [특성]}이다. 창고에 있으면 "u"(번호)가,
## 작업대로 해금한 기본 지급품이면 "free"가 붙는다.
## 가방 항목은 {"t": "mat"|"med"|"part"|"gun", "k": 종류, "n": 개수} 또는 {"t": "gun", "item": 총}이다.


static func grade(item: Dictionary) -> Dictionary:
	return Game.rules.grades[clampi(int(item.get("g", 0)), 0, Game.rules.grades.size() - 1)]


static func grade_color(item: Dictionary) -> Color:
	return Color(grade(item).color)


static func basic(id: String) -> Dictionary:
	return {"id": id, "g": 0, "tr": [], "free": true}


static func gun_name(item: Dictionary) -> String:
	return "%s %s" % [grade(item).name, Game.guns[item.id].name]


## 등급과 특성을 반영한 총 수치. 원래 표는 건드리지 않는다.
static func stats(item: Dictionary) -> Dictionary:
	var d: Dictionary = Game.guns[item.id].duplicate(true)
	d.dmg = float(d.dmg) * float(grade(item).dmg)
	for t in item.get("tr", []):
		match t:
			"mag":
				if d.has("heat"):
					d.heat = float(d.heat) * 0.67
				else:
					d.mag = int(ceilf(float(d.mag) * 1.5))
				d.w = float(d.w) + 1.0
			"light":
				d.move = float(d.move) + 0.05
				d.w = maxf(0.5, float(d.w) - 1.0)
			"barrel":
				d.range = float(d.range) * 1.15
				d.move = float(d.move) - 0.03
			"quick":
				d.reload = float(d.reload) * 0.7
				if d.has("cool"):
					d.cool = float(d.cool) * 1.3
			"grip":
				d.spread_min = float(d.spread_min) * 0.75
				d.spread_max = float(d.spread_max) * 0.75
	return d


static func gun_weight(item: Dictionary) -> float:
	return float(stats(item).w)


## 가중치 표에서 하나를 뽑는다. 상자 내용물은 따로 둔 난수로 굴려 다른 무작위 흐름을 흔들지 않는다.
static func pick(rng: RandomNumberGenerator, table) -> Variant:
	var keys: Array = table.keys() if table is Dictionary else range(table.size())
	var total := 0.0
	for k in keys:
		total += float(table[k])
	var r := rng.randf() * total
	for k in keys:
		r -= float(table[k])
		if r <= 0.0:
			return k
	return keys[-1]


static func roll_gun(rng: RandomNumberGenerator, grades: Array, id := "") -> Dictionary:
	if id == "":
		id = pick(rng, Game.rules.drops.gun_kind)
	var g: int = pick(rng, grades)
	var pool: Array = Game.rules.traits.keys()
	var tr := []
	for i in int(Game.rules.grades[g].traits):
		var t: String = pool.pop_at(rng.randi() % pool.size())
		tr.append(t)
	return {"id": id, "g": g, "tr": tr}


# ---------- 가방 항목 ----------

static func info(t: String, k: String) -> Dictionary:
	match t:
		"mat":
			return Game.rules.loot[k]
		"med":
			return Game.rules.meds[k]
		"part":
			return Game.rules.parts[k]
	return {}


static func unit_weight(e: Dictionary) -> float:
	if e.t == "gun":
		return gun_weight(e.item)
	return float(info(e.t, e.k).w)


static func stack_of(t: String, k: String) -> int:
	return int(info(t, k).get("stack", 1))


static func entry_name(e: Dictionary) -> String:
	match e.t:
		"gun":
			return gun_name(e.item)
		"mat":
			return Game.rules.loot[e.k].name
		"med":
			return Game.rules.meds[e.k].name
		"part":
			return "%s 부품" % Game.foes[e.k].name
	return ""


static func entry_color(e: Dictionary) -> Color:
	match e.t:
		"gun":
			return grade_color(e.item)
		"med":
			return Color("7be08a")
		"part":
			return Color("5fe3d0")
	return Color("ffe3a3")


## 항목의 그림. 회복약과 부품 그림이 아직 없으면 비슷한 그림으로 대신한다.
static func entry_icon(e: Dictionary) -> Texture2D:
	match e.t:
		"gun":
			return Art.tex("ui/gun_" + e.item.id)
		"mat":
			return Art.tex("ui/res_" + e.k)
		"med":
			var m := Art.tex("ui/med_" + e.k)
			return m if m else Art.tex("ui/btn_heal")
		"part":
			var q := Art.tex("ui/part_" + e.k)
			return q if q else Art.tex("ui/foe_" + e.k)
	return null


static func entry_grade(e: Dictionary) -> int:
	return int(e.item.get("g", 0)) if e.t == "gun" else 0


static func entry_text(e: Dictionary) -> String:
	if e.t == "gun":
		return entry_name(e)
	return "%s ×%d" % [entry_name(e), int(e.n)]
