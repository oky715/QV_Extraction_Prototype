class_name Gun
extends RefCounted
## 플레이어 총기 한 자루의 상태: 탄창, 과열, 충전, 탄퍼짐.

var id: String
var d: Dictionary
var ammo := 0
var mags := 0
var cool := 0.0
var reload_t := 0.0
var spread := 0.0
var charge := 0.0
var heat := 0.0
var overheated := false


func _init(gun_id: String) -> void:
	id = gun_id
	d = Game.guns[gun_id]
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
	Sfx.play("reload")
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
			Sfx.play("empty")
			cool = 0.4
		return false
	cool = 1.0 / float(d.rps)
	spread = minf(d.spread_max, spread + float(d.spread_grow))
	if uses_heat():
		heat += float(d.heat)
		if heat >= 1.0:
			heat = 1.0
			overheated = true
			Sfx.play("vent")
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
			Sfx.play("shell")
	else:
		mags -= 1
		ammo = int(d.mag)
		Sfx.play("loaded")


func hit_data() -> Dictionary:
	return {"dmg": float(d.dmg), "core": float(d.core), "plate": float(d.plate), "ap": float(d.ap),
		"impact": float(d.impact), "shock": float(d.shock), "chain": int(d.get("chain", 0))}
