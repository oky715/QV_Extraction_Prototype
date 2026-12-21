extends Node
## 데이터 로드, 저장, 거점 상태. 수치는 모두 data/*.json에서 온다.

const SAVE_PATH := "user://save.json"
const GUN_ORDER := ["sparrow", "swarm", "longpole", "hammer", "spark", "awl"]
const FOE_ORDER := ["tick", "sentry", "bulwark", "kite", "stake", "mender", "sorter"]

var guns: Dictionary
var foes: Dictionary
var rules: Dictionary
var house: Dictionary
var font: Font
var bold: Font
var save := {"scrap": 10, "chip": 0, "core": 0, "bench": 0, "armory": 0, "garden": 0, "store": 0, "loadout": ["longpole", "sparrow"], "raids": 0, "escapes": 0, "layout": [], "stash": {}, "parts": {}, "season": 0, "house_v": 2}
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
			# 마당이 12칸에서 16칸으로 넓어졌다. 예전 배치는 가운데로 두 칸씩 옮긴다.
			if not d.has("house_v"):
				for q in save.layout:
					if q is Dictionary and q.has("x"):
						q.x = int(q.x) + 2
						q.y = int(q.y) + 2
	for i in 2:
		if not unlocked(save.loadout[i]):
			save.loadout[i] = ["longpole", "sparrow"][i]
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


func unlocked(gun: String) -> bool:
	return int(guns[gun].tier) <= int(save.bench)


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


## 탈출하면 해체한 기계의 부품을 거점으로 가져온다. 하우징 재료가 된다.
func bring_parts(kills: Dictionary) -> Dictionary:
	var got := {}
	for k in kills:
		# 레이더는 기계 부품을 남기지 않는다. 대신 가방을 떨어뜨린다.
		if int(kills[k]) > 0 and k != "raider":
			got[k] = int(kills[k])
			save.parts[k] = int(save.parts.get(k, 0)) + got[k]
	return got
