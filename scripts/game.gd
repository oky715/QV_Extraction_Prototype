extends Node
## 데이터 로드, 저장, 거점 상태. 수치는 모두 data/*.json에서 온다.

const SAVE_PATH := "user://save.json"
const GUN_ORDER := ["sparrow", "swarm", "longpole", "hammer", "spark", "awl"]
## 언제나 받는 기본 지급 총(일반 등급, 죽어도 잃지 않는다). 나머지는 창고에 있어야 들고 나간다.
const BASIC := ["longpole", "sparrow"]
const FOE_ORDER := ["tick", "sentry", "bulwark", "kite", "stake", "mender", "sorter"]

var guns: Dictionary
var foes: Dictionary
var rules: Dictionary
var house: Dictionary
var font: Font
var bold: Font
var save := {"scrap": 10, "chip": 0, "core": 0, "bench": 0, "armory": 0, "garden": 0, "store": 0, "loadout": ["longpole", "sparrow"], "raids": 0, "escapes": 0, "layout": [], "stash": {}, "parts": {}, "season": 0, "house_v": 2,
	"arms": [], "meds": {}, "take": {}, "uid": 1}
var persist := true


func _ready() -> void:
	guns = _json("res://data/weapons.json")
	foes = _json("res://data/enemies.json")
	rules = _json("res://data/rules.json")
	house = _json("res://data/housing.json")
	font = _font("ui", 500)
	bold = _font("ui_bold", 800)
	if FileAccess.file_exists(SAVE_PATH):
		var d = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
		if d is Dictionary:
			for k in d:
				if save.has(k):
					save[k] = d[k]
			# 예전에는 작업대로 해금한 총을 기본 지급처럼 장착했다. 그 총은 창고에 일반 등급으로 넣어 준다.
			for i in 2:
				var x = save.loadout[i]
				if x is String and not BASIC.has(x) and guns.has(x):
					save.loadout[i] = add_arm({"id": x, "g": 0, "tr": []})
			# 마당이 12칸에서 16칸으로 넓어졌다. 예전 배치는 가운데로 두 칸씩 옮긴다.
			if not d.has("house_v"):
				for q in save.layout:
					if q is Dictionary and q.has("x"):
						q.x = int(q.x) + 2
						q.y = int(q.y) + 2
	_fix_loadout()
	save.layout = Housing.repair(save.layout)


## assets/fonts에 글꼴이 있으면 쓰고, 없으면 기기에 깔린 한글 글꼴을 빌린다.
func _font(file: String, weight: int) -> Font:
	var path := "res://assets/fonts/%s.ttf" % file
	if ResourceLoader.exists(path):
		return load(path)
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["Pretendard", "Noto Sans KR", "Noto Sans CJK KR", "Malgun Gothic", "Apple SD Gothic Neo", "sans-serif"])
	f.font_weight = weight
	return f


func _json(path: String) -> Dictionary:
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	assert(d is Dictionary, "JSON 오류: " + path)
	return d


func store() -> void:
	if persist:
		var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
		if f:
			f.store_string(JSON.stringify(save))


## 장착 칸은 종류 이름(기본 지급품)이나 창고 총의 번호를 가리킨다.
## 가리키던 총이 창고에 없거나 기본 지급 총이 아니면 기본 총으로 되돌린다.
func _fix_loadout() -> void:
	for i in 2:
		var x = save.loadout[i]
		if x is String:
			if not BASIC.has(x):
				save.loadout[i] = BASIC[i]
		elif find_arm(int(x)).is_empty() or (i == 1 and not (save.loadout[0] is String) and int(save.loadout[0]) == int(x)):
			save.loadout[i] = BASIC[i]


func find_arm(u: int) -> Dictionary:
	for a in save.arms:
		if int(a.get("u", -1)) == u:
			return a
	return {}


func loadout_item(i: int) -> Dictionary:
	var x = save.loadout[i]
	if x is String:
		return Inv.basic(x)
	var a := find_arm(int(x))
	return a if not a.is_empty() else Inv.basic(BASIC[i])


## 레이드에서 가져온 총을 창고에 넣고 번호를 붙인다.
func add_arm(item: Dictionary) -> int:
	var a := item.duplicate(true)
	a.erase("free")
	a.u = int(save.uid)
	save.uid = int(save.uid) + 1
	save.arms.append(a)
	return int(a.u)


## 출격하면 장착한 창고 총과 챙긴 회복약을 꺼낸다. 살아 나오지 못하면 함께 잃는다.
func carry_out() -> Dictionary:
	var out := {"guns": [], "meds": {}}
	for i in 2:
		var it := loadout_item(i)
		out.guns.append(it)
		if not it.get("free", false):
			save.arms.erase(it)
	for k in save.take:
		var n := mini(int(save.take[k]), int(save.meds.get(k, 0)))
		if n > 0:
			out.meds[k] = n
			save.meds[k] = int(save.meds[k]) - n
	return out


## 작업대 단계로 조립할 수 있는 종류인가.
func unlocked(gun: String) -> bool:
	return int(guns[gun].tier) <= int(save.bench)


## 작업대에서 일반 등급 총을 조립해 창고에 넣는다. 기본 지급 총은 조립하지 않는다.
func craft_cost(gun: String) -> Array:
	return rules.craft.get(gun, [])


func can_craft(gun: String) -> bool:
	var c := craft_cost(gun)
	return not c.is_empty() and unlocked(gun) and save.scrap >= c[0] and save.chip >= c[1] and save.core >= c[2]


func craft(gun: String) -> int:
	if not can_craft(gun):
		return -1
	var c := craft_cost(gun)
	save.scrap -= c[0]
	save.chip -= c[1]
	save.core -= c[2]
	var u := add_arm({"id": gun, "g": 0, "tr": []})
	store()
	return u


func max_hp() -> float:
	return float(rules.player.hp) + 15.0 * int(save.armory) + Housing.bonus(save.layout).hp


## 구급낭 하나가 채우는 체력.
func heal() -> float:
	return float(rules.player.heal) + Housing.bonus(save.layout).heal


func medkits() -> int:
	return int(rules.player.medkits) + int(save.garden)


func bag() -> float:
	return float(rules.player.bag) + 6.0 * int(save.store) + Housing.bonus(save.layout).bag


func cost_of(fac: String) -> Array:
	var d: Dictionary = rules.facilities[fac]
	var lv := int(save[fac])
	if lv >= int(d.max):
		return []
	# 발전기에 붙은 시설은 고철을 덜 쓴다.
	var c: Array = d.cost[lv].duplicate()
	c[0] = int(ceilf(float(c[0]) * (1.0 - Housing.discount(fac, save.layout))))
	return c


func can_build(fac: String) -> bool:
	var c := cost_of(fac)
	return not c.is_empty() and save.scrap >= c[0] and save.chip >= c[1] and save.core >= c[2]


func build(fac: String) -> bool:
	if not can_build(fac):
		return false
	var c := cost_of(fac)
	save.scrap -= c[0]
	save.chip -= c[1]
	save.core -= c[2]
	save[fac] = int(save[fac]) + 1
	store()
	return true


## 탈출하면 가방의 부품, 회복약, 총을 창고에 넣는다. 손에 든 두 자루는 다음 출격에도 장착한다.
## 기본으로 받은 구급낭은 창고에 쌓이지 않는다(남은 것 중 그만큼은 반납).
func bring_home(r: Dictionary) -> void:
	for k in r.parts:
		if int(r.parts[k]) > 0:
			save.parts[k] = int(save.parts.get(k, 0)) + int(r.parts[k])
	var m: Dictionary = r.meds.duplicate()
	m.medkit = maxi(0, int(m.get("medkit", 0)) - int(r.issued))
	r.meds = m
	for k in m:
		if int(m[k]) > 0:
			save.meds[k] = int(save.meds.get(k, 0)) + int(m[k])
	var held: Array = r.loadout
	for it in r.arms:
		var u := add_arm(it)
		for i in held.size():
			if is_same(held[i], it):
				save.loadout[i] = u
	for i in held.size():
		if held[i].get("free", false):
			save.loadout[i] = held[i].id
	_fix_loadout()


## 탈출하면 해체한 기계의 부품을 거점으로 가져온다. 하우징 재료가 된다.
func bring_parts(kills: Dictionary) -> Dictionary:
	var got := {}
	for k in kills:
		# 레이더는 기계 부품을 남기지 않는다. 대신 가방을 떨어뜨린다.
		if int(kills[k]) > 0 and k != "raider":
			got[k] = int(kills[k])
			save.parts[k] = int(save.parts.get(k, 0)) + got[k]
	return got
