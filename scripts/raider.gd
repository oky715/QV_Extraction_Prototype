class_name Raider
extends Enemy
## 다른 레이더. 실제 사람이 들어오는 PvPvE를 프로토타입에서 시험하는 AI다.
## 상자를 털고, 기계와 싸우고, 플레이어를 보면 총을 겨누고, 시간이 되면 탈출구로 간다.
## 기계와 달리 예고 동작이 없다. 대신 이름표에 든 총이 보여, 붙을지 피할지를 읽게 한다.

const CALLS := ["까마귀", "너구리", "들개", "족제비", "올빼미", "삵", "여우", "수달"]

var gun: Gun
var callsign := ""
var bag := {"scrap": 0, "chip": 0, "core": 0}
## loot: 상자 털기, fight: 교전, hide: 숨어서 치료, hunt: 소리 난 곳 확인, leave: 탈출
var goal := "loot"
var crate: Dictionary = {}
var open_t := 0.0
var want := 3
var opened := 0
var out_t := 0.0
var exit_p := Vector2.INF
var medkits := 1
var heal_t := 0.0
var dash_t := 0.0
var dash_cd := 0.0
var dash_dir := Vector2.ZERO
var running := false
var fire := false
var burst_t := 0.0
var rest_t := 0.0
## 지금 상대를 본 지 얼마나 됐나. 반응 시간이 지나야 쏜다.
var spot_t := 0.0
var lost_t := 0.0
var hunt_to := Vector2.ZERO
var hunt_t := 0.0
var hide_to := Vector2.INF
## 마지막 피해를 플레이어가 줬는가. 처치 기록에 쓴다.
var by_player := false
var hit_t := 9.0
var think_t := 0.0
var gone := false
var gun_mesh: Node3D
var ring: MeshInstance3D


func arm(id: String, n: String, it := {}) -> void:
	gun = Gun.new(id, it)
	gun.mute = true
	gun.mags = 99
	callsign = n
	want = randi_range(int(d.want[0]), int(d.want[1]))
	medkits = int(d.medkits)
	_show_gun()


func cls() -> String:
	return String(gun.d.get("class", ""))


# ---------- 외형 ----------

func _build() -> void:
	body = Node3D.new()
	add_child(body)
	eye_mat = StandardMaterial3D.new()
	eye_mat.emission_enabled = true
	eye_mat.emission_energy_multiplier = 1.6
	eye_mat.albedo_color = Color(EYE[S.PATROL])
	eye_mat.emission = Color(EYE[S.PATROL])
	eye_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	eye_mat.albedo_color.a = 0.75
	var art := Art.model("player/scavenger")
	if art:
		body.add_child(art)
		legs = [art.get_node("Leg_0"), art.get_node("Leg_1")]
		_tint(art)
	else:
		Shapes.box(body, Vector3(0.62, 0.62, 0.42), Vector3(0, 0.98, 0), "7a3b32")
		Shapes.box(body, Vector3(0.5, 0.66, 0.34), Vector3(0, 1.02, 0.36), "3d4a3a")
		Shapes.ball(body, 0.27, Vector3(0, 1.52, -0.02), "e8c9a0")
		for s in [-1, 1]:
			var l := Node3D.new()
			l.position = Vector3(0.17 * s, 0.7, 0)
			body.add_child(l)
			Shapes.box(l, Vector3(0.22, 0.7, 0.26), Vector3(0, -0.35, 0), "39424e")
			legs.append(l)
	# 쿼터뷰에서 바로 읽히도록 발밑에 고리를 둔다. 상태에 따라 색이 바뀐다.
	var m := CylinderMesh.new()
	m.top_radius = 0.62
	m.bottom_radius = 0.62
	m.height = 0.03
	ring = MeshInstance3D.new()
	ring.mesh = m
	ring.position.y = 0.03
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.material_override = eye_mat
	add_child(ring)
	eye = ring
	plates = Node3D.new()
	body.add_child(plates)
	vents = Node3D.new()
	body.add_child(vents)


## 같은 장비를 쓰는 사람이라 옷 색만 붉게 바꾼다.
func _tint(n: Node) -> void:
	for c in n.get_children():
		if c is MeshInstance3D:
			var ov := StandardMaterial3D.new()
			ov.albedo_color = Color(0.78, 0.2, 0.14, 0.32)
			ov.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			ov.roughness = 0.9
			(c as MeshInstance3D).material_overlay = ov
		_tint(c)


func _show_gun() -> void:
	if gun_mesh:
		gun_mesh.queue_free()
	gun_mesh = Shapes.gun(gun.id)
	gun_mesh.position = Vector3(0.26, 1.02, -0.36)
	body.add_child(gun_mesh)


# ---------- 갱신 ----------

func tick(dt: float) -> void:
	if state == S.DEAD or gone:
		return
	state_t += dt
	flash = maxf(0.0, flash - dt * 6.0)
	shock_t = maxf(0.0, shock_t - dt)
	dash_cd = maxf(0.0, dash_cd - dt)
	hit_t += dt
	think_t -= dt
	vel = Vector2.ZERO
	fire = false
	running = false
	_look(dt)
	if dash_t > 0.0:
		var t: float = Game.rules.player.roll_time
		vel = dash_dir * float(Game.rules.player.roll_dist) / t * (1.5 - (1.0 - dash_t / t))
		dash_t = maxf(0.0, dash_t - dt)
	elif heal_t > 0.0:
		heal_t -= dt
		if heal_t <= 0.0:
			medkits -= 1
			hp = minf(float(d.hp), hp + float(d.heal))
			if shown:
				world.text(pos, "+%d" % int(d.heal), Color("7be08a"))
	else:
		match goal:
			"fight": _fight(dt)
			"hide": _hide(dt)
			"hunt": _hunt(dt)
			"leave": _leave(dt)
			_: _loot(dt)
	if vel.length() > 0.01:
		pos = world.grid.move(pos, d.radius, vel * dt * (0.55 if shock_t > 0.0 else 1.0))
	if gun.tick(fire and dash_t <= 0.0 and heal_t <= 0.0, dt):
		_shoot()
	sync()
	_animate(dt)


## 위협을 고른다: 나를 맞힌 쪽, 보이는 플레이어와 다른 레이더, 나를 노리거나 가까운 기계.
func _look(dt: float) -> void:
	spot_t += dt
	sense_t -= dt
	if sense_t > 0.0:
		return
	sense_t = 0.12
	var best = null
	var bs := INF
	var reach := float(gun.d.range) * 1.25
	var cands: Array = []
	if not world.player.dead:
		cands.append(world.player)
	for e in world.enemies:
		if e != self and e.state != S.DEAD and not (e is Raider and e.gone):
			cands.append(e)
	for c in cands:
		var l: float = pos.distance_to(c.pos)
		if l > float(d.sight):
			continue
		var machine: bool = c is Enemy and not (c is Raider)
		var mine: bool = c == target() and goal == "fight"
		# 기계는 나를 노리거나 아주 가까울 때만 상대한다. 사람은 사거리 안에 들면 상대한다.
		if machine and not mine and not (c.state == S.COMBAT and c.target() == self) and l > 8.0:
			continue
		if not machine and not mine and l > reach and hit_t > 3.0:
			continue
		if not can_see(c.pos):
			continue
		var score := l - (5.0 if mine else 0.0) - (8.0 if mine and hit_t < 3.0 else 0.0)
		if score < bs:
			bs = score
			best = c
	sees = best != null
	if best == null:
		return
	if best != target() or goal != "fight":
		spot_t = 0.0
	foe = best
	last_seen = best.pos
	unseen_t = 0.0
	if goal != "fight" and goal != "hide":
		goal = "fight"
		_enter(S.COMBAT)


func target():
	if foe != null and is_instance_valid(foe):
		if foe is Player and not foe.dead:
			return foe
		if foe is Enemy and foe.state != S.DEAD and not (foe is Raider and foe.gone):
			return foe
	return null


func _back() -> String:
	_enter(S.PATROL)
	if opened >= want or world.time_left < float(d.leave_at) or hp < float(d.hp) * 0.25:
		return "leave"
	return "loot"


func _fight(dt: float) -> void:
	var f = target()
	if f == null:
		goal = _back()
		return
	if not sees:
		lost_t += dt
		if lost_t > 2.0:
			hunt_to = last_seen
			hunt_t = 6.0
			goal = "hunt"
			_enter(S.SEARCH)
			return
		vel = mover.dir_to(pos, last_seen, d.radius, dt) * float(d.speed)
		_turn(last_seen - pos, dt)
		return
	lost_t = 0.0
	if hp < float(d.hp) * 0.4 and medkits > 0 and hit_t > 0.5:
		goal = "hide"
		hide_to = Vector2.INF
		return
	var p: Vector2 = f.pos
	var dist := pos.distance_to(p)
	var to := pos.direction_to(p)
	var clear := world.shot_clear(pos, p)
	var pref := clampf(float(gun.d.range) * 0.6, 4.5, 14.0)
	if think_t <= 0.0:
		think_t = randf_range(0.8, 1.8)
		side = -side
	if dist > pref + 2.0 or not clear:
		vel = mover.dir_to(pos, p, d.radius, dt) * float(d.speed)
	elif dist < pref - 2.0:
		vel = (-to + to.orthogonal() * side * 0.5).normalized() * float(d.walk)
	else:
		vel = to.orthogonal() * side * float(d.walk)
	var lead: Vector2 = p + f.vel * minf(0.35, dist / float(gun.d.speed))
	_turn(lead - pos, dt, 2.0)
	var react := float(d.react) * (1.0 if f is Player else 0.6)
	var aimed := absf(face.angle_to(lead - pos)) < 0.16
	if not (spot_t >= react and aimed and clear and dist < float(gun.d.range) * 1.05):
		return
	if gun.d.trigger == "release":
		# 레일건은 끝까지 충전했다가 놓는다.
		fire = gun.charge < 1.0
		return
	if rest_t > 0.0:
		rest_t -= dt
		return
	fire = true
	burst_t -= dt
	if burst_t <= 0.0:
		burst_t = randf_range(float(d.burst[0]), float(d.burst[1]))
		rest_t = randf_range(float(d.rest[0]), float(d.rest[1]))


## 상대의 시야를 끊는 자리로 물러나 구급낭을 쓴다.
func _hide(dt: float) -> void:
	var f = target()
	var from: Vector2 = f.pos if f else last_seen
	if hide_to == Vector2.INF:
		hide_to = pos
		for i in 16:
			var q := pos + Vector2.RIGHT.rotated(randf() * TAU) * randf_range(4.0, 10.0)
			if world.grid.at(world.grid.cell(q)) == 0 and not world.grid.los(from, q) and q.distance_to(from) > pos.distance_to(from) - 1.0:
				hide_to = q
				break
	running = true
	var there := pos.distance_to(hide_to) < 0.8
	if not there:
		vel = mover.dir_to(pos, hide_to, d.radius, dt) * float(d.speed)
		_turn(vel, dt)
	if (there or not world.grid.los(from, pos)) and medkits > 0:
		heal_t = float(d.heal_time)
		goal = "fight" if sees else _back()
	elif there and medkits <= 0:
		goal = _back()


func _hunt(dt: float) -> void:
	hunt_t -= dt
	if pos.distance_to(hunt_to) > 1.2:
		vel = mover.dir_to(pos, hunt_to, d.radius, dt) * float(d.speed) * 0.85
		_turn(vel, dt)
	else:
		face = face.rotated(1.8 * side * dt)
	if hunt_t <= 0.0:
		goal = _back()


func _loot(dt: float) -> void:
	if world.time_left < float(d.leave_at):
		goal = "leave"
		return
	if crate.is_empty() or crate.open:
		crate = _pick_crate()
		open_t = 0.0
		if crate.is_empty():
			goal = "leave"
			return
	if pos.distance_to(crate.p) < 1.6:
		open_t += dt
		_turn(crate.p - pos, dt)
		if open_t >= 1.2:
			world.raider_open(crate, self)
			opened += 1
			crate = {}
			if opened >= want:
				goal = "leave"
	else:
		open_t = 0.0
		vel = mover.dir_to(pos, crate.p, d.radius, dt) * float(d.walk)
		_turn(vel, dt)


func _pick_crate() -> Dictionary:
	var best := {}
	var bs := INF
	for c in world.crates:
		if c.open:
			continue
		var who = c.get("claim")
		if who != null and who != self and is_instance_valid(who) and who.state != S.DEAD and not who.gone:
			continue
		var s: float = pos.distance_to(c.p) + randf() * 12.0
		if s < bs:
			bs = s
			best = c
	if not best.is_empty():
		best.claim = self
	return best


func _leave(dt: float) -> void:
	if exit_p == Vector2.INF:
		var bd := INF
		for x in world.exits:
			if pos.distance_to(x.p) < bd:
				bd = pos.distance_to(x.p)
				exit_p = x.p
	if exit_p == Vector2.INF:
		return
	if pos.distance_to(exit_p) < 2.2:
		out_t += dt
		face = face.rotated(1.2 * side * dt)
		if out_t >= float(d.out_time):
			_escape()
	else:
		out_t = 0.0
		running = true
		vel = mover.dir_to(pos, exit_p, d.radius, dt) * float(d.speed)
		_turn(vel, dt)


func _escape() -> void:
	gone = true
	world.on_raider_out(self)
	_enter(S.DEAD)


func _shoot() -> void:
	var g := gun.d
	var h := gun.hit_data()
	h.src = self
	h.by = "raider"
	var spread := gun.spread + float(d.aim_err)
	var f = target()
	if f is Player and (f.running or f.dash_t > 0.0):
		spread *= 1.6
	for i in int(g.pellets):
		var a := deg_to_rad(randf_range(-0.5, 0.5) * spread)
		if int(g.pellets) > 1:
			a += deg_to_rad(float(g.cone) * (float(i) / (float(g.pellets) - 1.0) - 0.5))
		world.bullet(pos + face * 0.7, face.rotated(a), g.speed, g.range, h, false, Color(g.color), int(g.pierce), pos, gun.id)
	if shown:
		Sfx.play(gun.id, pos, -3.0)
		world.muzzle(pos + face * 0.9, face, gun.id)
	world.noise(pos, g.noise, true)
	gun_mesh.position.z = -0.2


# ---------- 소리와 경보 ----------

## 총성을 들으면 욕심에 따라 확인하러 간다. 싸움이 끝난 자리를 노리는 셈이다.
func hear(p: Vector2, radius: float, loud: bool) -> bool:
	if state == S.DEAD or gone or not loud or goal == "fight" or goal == "hide":
		return false
	var dist := pos.distance_to(p)
	if not world.grid.los(pos, p):
		radius *= float(Game.rules.raid.wall_muffle)
	if dist < 3.0 or dist > radius * float(d.hear):
		return false
	if goal == "hunt" or randf() < float(d.greed):
		hunt_to = p + Vector2.RIGHT.rotated(randf() * TAU) * dist * 0.1
		hunt_t = 8.0
		goal = "hunt"
		_enter(S.SUSPECT)
	return false


func alert(p: Vector2) -> void:
	if goal in ["loot", "leave", "hunt"]:
		hunt_to = p
		hunt_t = 6.0
		goal = "hunt"


# ---------- 피격 ----------

func guarded() -> bool:
	return dash_t > 0.0 and float(Game.rules.player.roll_time) - dash_t < float(Game.rules.player.roll_guard)


## 사람은 장갑판도 부위도 없다. 총의 대인 배율(bio)이 그대로 피해가 된다.
func take(h: Dictionary, dir: Vector2, power := 1.0) -> String:
	if state == S.DEAD or gone:
		return "none"
	if guarded():
		return "none"
	var dmg: float = float(h.dmg) * power * float(h.get("bio", 1.0))
	hp -= dmg
	flash = 1.0
	hit_t = 0.0
	world.damage_text(self, dmg, "body")
	var src = h.get("src")
	if src == null or not is_instance_valid(src):
		src = world.player
	by_player = src == world.player
	if src != self:
		if target() == null or goal != "fight" or randf() < 0.6:
			if target() != src:
				spot_t = float(d.react) * 0.5
			foe = src
		last_seen = src.pos
		if goal != "hide":
			goal = "fight"
			_enter(S.COMBAT)
	if hp <= 0.0:
		_die(false)
		return "body"
	if dash_cd <= 0.0 and heal_t <= 0.0 and randf() < float(d.roll):
		dash_dir = dir.orthogonal() * (1.0 if randf() < 0.5 else -1.0)
		dash_t = float(Game.rules.player.roll_time)
		dash_cd = 2.4
	return "body"


func hurt(dmg: float, _from: Vector2, _by := "") -> void:
	take({"dmg": dmg}, Vector2.RIGHT)


func repair(_h: float, _pl: float) -> void:
	pass


func stun(t: float) -> void:
	shock_t = maxf(shock_t, t)


# ---------- 움직임 ----------

func _animate(dt: float) -> void:
	phase += vel.length() * dt * 2.6
	var amt := clampf(vel.length() / 4.0, 0.0, 1.0)
	var sw := sin(phase) * amt * 0.7
	if legs.size() >= 2:
		legs[0].rotation.x = sw
		legs[1].rotation.x = -sw
	body.position = Vector3(0, absf(cos(phase)) * 0.06 * amt, 0)
	body.rotation.x = 0.0
	body.scale = Vector3.ONE * (1.0 + flash * 0.05)
	if dash_t > 0.0:
		var t: float = Game.rules.player.roll_time
		var turn := clampf((1.0 - dash_t / t) / 0.85, 0.0, 1.0)
		body.rotation.y = atan2(-dash_dir.x, -dash_dir.y)
		body.rotation.x = -TAU * (turn * turn * (3.0 - 2.0 * turn))
		var mid := Vector3(0, 0.8, 0)
		body.position = mid - body.basis * mid
		body.position.y -= sin(turn * PI) * 0.25
	if gun_mesh:
		gun_mesh.position.z = lerpf(gun_mesh.position.z, -0.36, minf(1.0, dt * 14.0))
	if heal_t > 0.0:
		body.rotation.x = 0.25
