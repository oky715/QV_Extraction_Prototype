class_name Gun
extends RefCounted
## 플레이어 총기 한 자루의 상태: 탄창, 과열, 충전, 탄퍼짐.

var id: String
var d: Dictionary
## 이 총의 실물 정보(등급, 특성). 기본 지급품이면 "free"가 붙는다.
var item: Dictionary
var ammo := 0
var mags := 0
var cool := 0.0
var reload_t := 0.0
var spread := 0.0
var charge := 0.0
var heat := 0.0
var overheated := false
## AI 레이더의 총은 장전 소리를 화면 전체에 내지 않는다.
var mute := false


func _init(gun_id: String, it := {}) -> void:
	id = gun_id
	item = it if not it.is_empty() else Inv.basic(gun_id)
	d = Inv.stats(item)
	ammo = int(d.mag)
	mags = int(d.mags)
	spread = d.spread_min


func uses_heat() -> bool:
	return d.has("heat")


func busy() -> bool:
	return reload_t > 0.0 or overheated


func start_reload() -> bool:
	if uses_heat() or reload_t > 0.0 or ammo >= int(d.mag) or mags <= 0:
		return false
	reload_t = d.reload
	charge = 0.0
	_snd("reload")
	return true


## held: 이번 프레임에 방아쇠가 눌려 있는가. 발사했으면 true.
func tick(held: bool, dt: float) -> bool:
	cool = maxf(0.0, cool - dt)
	spread = move_toward(spread, d.spread_min, float(d.spread_recover) * dt)
	if uses_heat():
		if not held or overheated:
			heat = maxf(0.0, heat - float(d.cool) * dt)
		if overheated and heat <= 0.0:
			overheated = false
	if reload_t > 0.0:
		if d.get("shell_reload", false) and held and ammo > 0:
			reload_t = 0.0
		else:
			reload_t -= dt
			if reload_t <= 0.0:
				_load()
			return false
	if d.trigger == "release":
		if held and cool <= 0.0 and ammo > 0:
			charge = minf(1.0, charge + dt / float(d.charge))
			return false
		var full := charge >= 1.0
		charge = 0.0
		if not full:
			if held and ammo <= 0:
				start_reload()
			return false
	elif not held:
		return false
	if cool > 0.0 or overheated:
		return false
	if not uses_heat() and ammo <= 0:
		if not start_reload() and cool <= 0.0:
			_snd("empty")
			cool = 0.4
		return false
	cool = 1.0 / float(d.rps)
	spread = minf(d.spread_max, spread + float(d.spread_grow))
	if uses_heat():
		heat += float(d.heat)
		if heat >= 1.0:
			heat = 1.0
			overheated = true
			_snd("vent")
	else:
		ammo -= 1
	return true


func _load() -> void:
	reload_t = 0.0
	if d.get("shell_reload", false):
		# 산탄총은 한 발씩 넣고, 한 탄창 분량을 넣으면 예비 탄창 하나를 쓴다.
		ammo += 1
		if ammo >= int(d.mag):
			mags -= 1
		else:
			reload_t = d.reload
			_snd("shell")
	else:
		mags -= 1
		ammo = int(d.mag)
		_snd("loaded")


func _snd(n: String) -> void:
	if not mute:
		Sfx.play(n)


func hit_data() -> Dictionary:
	return {"dmg": float(d.dmg), "bio": float(d.get("bio", 1.0)), "core": float(d.core), "plate": float(d.plate), "ap": float(d.ap),
		"impact": float(d.impact), "shock": float(d.shock), "chain": int(d.get("chain", 0))}
