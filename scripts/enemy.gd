class_name Enemy
extends Node3D
## 기계형 적 공통 뼈대.
## 감지(시야, 소리) -> 의심 -> 전투 -> 수색 순으로 움직이고, 전투 행동은 종류별 함수가 맡는다.
## 모든 사격형 적은 "예고 -> 공격 -> 배기" 박자를 지킨다. 배기 중에는 온몸이 약점이다.

enum S { PATROL, SUSPECT, COMBAT, SEARCH, STUN, DEAD }

const EYE := {S.PATROL: "dfe8e4", S.SUSPECT: "ffc53d", S.COMBAT: "ff4d3d", S.SEARCH: "ff9a3d", S.STUN: "5fe3d0", S.DEAD: "20262a"}

var world: World
var kind: String
var d: Dictionary
var pos := Vector2.ZERO
var vel := Vector2.ZERO
var face := Vector2(0, 1)
var home := Vector2.ZERO
var hp := 1.0
var plate := 0.0
var state := S.PATROL
var state_t := 0.0
var notice := 0.0
var last_seen := Vector2.ZERO
var unseen_t := 0.0
var sees := false
var sense_t := 0.0
var act := ""
var act_t := 0.0
var shots_left := 0
var vent_t := 0.0
var stagger := 0.0
var shock_t := 0.0
var patrol_to := Vector2.ZERO
var wait_t := 0.0
var mover: Mover
var ai := true
var token := false
var shown := true
var hidden_t := 0.0
var off_t := 0.0
var flash := 0.0
var charge_dir := Vector2.ZERO
var charge_left := 0.0
var lock := 0.0
var side := 1.0
var ward: Enemy
var cycle := 0
var pack_lead: Enemy
## 지금 상대하는 쪽: 플레이어(Player) 또는 다른 레이더(Raider). 비어 있으면 플레이어다.
var foe = null
## 부위 목록. enemies.json의 parts를 가진 적만 쓴다.
var parts: Array[Dictionary] = []

var body: Node3D
var eye: MeshInstance3D
var eye_mat: StandardMaterial3D
var plates: Node3D
var vents: Node3D
var spin: Node3D
var tele: MeshInstance3D
var beam: MeshInstance3D
var legs: Array[Node3D] = []
var phase := 0.0
var steam_t := 0.0


func setup(w: World, k: String, p: Vector2) -> void:
	world = w
	kind = k
	d = Game.foes[k]
	pos = p
	home = p
	patrol_to = p
	hp = d.hp
	plate = d.plate
	for q in d.get("parts", []):
		var c: Dictionary = q.duplicate()
		c.left = float(c.get("hp", 0.0))
		c.broken = false
		parts.append(c)
	mover = Mover.new(w.grid)
	face = Vector2.RIGHT.rotated(randf() * TAU)
	side = 1.0 if randf() < 0.5 else -1.0
	sense_t = randf() * 0.1
	_build()
	sync()


# ---------- 공통 갱신 ----------

func tick(dt: float) -> void:
	if state == S.DEAD:
		return
	state_t += dt
	act_t -= dt
	flash = maxf(0.0, flash - dt * 6.0)
	stagger = maxf(0.0, stagger - float(d.stagger) * 0.22 * dt)
	shock_t = maxf(0.0, shock_t - dt)
	if vent_t > 0.0:
		vent_t -= dt
		steam_t -= dt
		if steam_t <= 0.0 and shown:
			steam_t = 0.12
			world.steam(pos, body.position.y + 1.1)
		if vent_t <= 0.0 and state == S.STUN:
			_enter(S.COMBAT)
	vel = Vector2.ZERO
	if ai and state != S.STUN:
		_sense(dt)
		match state:
			S.PATROL: _patrol(dt)
			S.SUSPECT: _suspect(dt)
			S.SEARCH: _search(dt)
			S.COMBAT: _combat(dt)
	if vel.length() > 0.01:
		var slow := 0.55 if shock_t > 0.0 else 1.0
		pos = _step(vel * slow * dt)
	sync()
	_animate(dt)


func _step(delta: Vector2) -> Vector2:
	if kind == "kite":
		# 비행형은 벽을 넘는다. 지도 밖으로만 나가지 않는다.
		var q := pos + delta
		return q.clamp(Vector2(3, 3), Vector2(world.grid.w, world.grid.h) * Grid.CELL - Vector2(3, 3))
	return world.grid.move(pos, d.radius, delta)


func _enter(s: S) -> void:
	if state == s or state == S.DEAD:
		return
	state = s
	state_t = 0.0
	act = ""
	act_t = 0.0
	lock = 0.0
	if s != S.COMBAT:
		_drop_token()
	_hide_tele()
	eye_mat.albedo_color = Color(EYE[s])
	eye_mat.emission = Color(EYE[s])
	if s == S.SEARCH:
		# 마지막으로 본 곳부터 뒤진다.
		patrol_to = last_seen
		wait_t = 0.0
		side = 1.0 if randf() < 0.5 else -1.0
	if s == S.COMBAT:
		Sfx.play("alert", pos, -6.0)
	elif s == S.SUSPECT:
		Sfx.play("huh", pos, -10.0)


func can_see(p: Vector2) -> bool:
	var v := p - pos
	var l := v.length()
	if l > float(d.sight):
		return false
	if l > 2.5 and absf(face.angle_to(v)) > deg_to_rad(float(d.fov)) * 0.5:
		return false
	return world.grid.los(pos, p)


func _sense(dt: float) -> void:
	sense_t -= dt
	if sense_t <= 0.0:
		sense_t = 0.1
		_pick_foe()
	var pl = target()
	if sees:
		unseen_t = 0.0
		last_seen = pl.pos
		if state != S.COMBAT:
			var near := 1.0 - clampf(pos.distance_to(pl.pos) / float(d.sight), 0.0, 0.8)
			var keen := float(Game.rules.ai.search_notice) if state == S.SEARCH else 1.0
			notice += dt / float(d.react) * (0.5 + near) * keen
			if notice >= 1.0:
				alert(pl.pos)
	else:
		unseen_t += dt
		if state != S.COMBAT:
			notice = maxf(0.0, notice - dt * 0.6)


## 보이는 사람 가운데 가까운 쪽을 상대로 고른다. 기계에게는 플레이어도 다른 레이더도 침입자다.
func _pick_foe() -> void:
	var pl := world.player
	var best = null
	var bs := INF
	if not pl.dead and can_see(pl.pos):
		best = pl
		bs = pos.distance_to(pl.pos) * (0.85 if target() == pl else 1.0)
	for r in world.raiders():
		if can_see(r.pos):
			var l := pos.distance_to(r.pos) * (0.85 if target() == r else 1.0)
			if l < bs:
				bs = l
				best = r
	sees = best != null
	if best:
		foe = best


## 상대. 상대가 죽었거나 빠져나갔으면 플레이어로 돌아간다.
func target():
	if foe != null and is_instance_valid(foe) and foe is Enemy and foe.state != S.DEAD:
		return foe
	return world.player


func fpos() -> Vector2:
	return target().pos


func fvel() -> Vector2:
	return target().vel


func _foe_dead() -> bool:
	var t = target()
	return t.dead if t is Player else t.state == S.DEAD


## 몸으로 하는 공격(돌진, 내려찍기)이 상대에게 맞았다.
func _hurt_foe(dmg: float) -> void:
	var t = target()
	if t is Player:
		t.hurt(dmg, pos, kind)
	else:
		t.take({"dmg": dmg, "src": self}, pos.direction_to(t.pos))


## 맞힌 쪽을 상대로 삼는다. 플레이어의 탄에는 src가 없다.
func _hit_by(h: Dictionary) -> void:
	var src = h.get("src")
	if src == null or not is_instance_valid(src) or src == self:
		src = world.player
	if src is Enemy and not (src is Raider):
		return
	if state != S.COMBAT or randf() < 0.5:
		foe = src
	if state != S.COMBAT and state != S.STUN and ai:
		alert(src.pos)


func alert(p: Vector2) -> void:
	last_seen = p
	unseen_t = 0.0
	if state == S.DEAD or state == S.STUN:
		return
	var fresh := state != S.COMBAT
	_enter(S.COMBAT)
	if fresh and pack_lead == null:
		for e in world.enemies:
			if e.pack_lead == self:
				e.alert(p)


## 소리를 들었다. 총성이 가까우면 바로 전투, 멀면 확인하러 간다.
func hear(p: Vector2, radius: float, loud: bool) -> bool:
	if not ai or state == S.DEAD or state == S.STUN:
		return false
	var dist := pos.distance_to(p)
	# 벽 너머 소리는 멀리 가지 못한다. 문을 닫은 방에서 싸우는 것이 선택지가 된다.
	if not world.grid.los(pos, p):
		radius *= float(Game.rules.raid.wall_muffle)
	if dist > radius * float(d.hear):
		return false
	if state == S.COMBAT:
		# 시야를 잃은 뒤에는 총성처럼 큰 소리나 바로 옆 발소리만 위치를 알려 준다.
		# 발소리마다 위치를 갱신하면 벽 뒤로 숨어도 끝까지 따라온다.
		if not sees and (loud or dist < float(Game.rules.ai.step_hear)):
			last_seen = p
		return false
	if state == S.SEARCH:
		if loud and dist < radius * 0.45:
			alert(p)
			return true
		# 수색 중에 들린 소리는 그쪽을 뒤지게 할 뿐, 바로 전투로 돌아가지 않는다.
		last_seen = p + Vector2.RIGHT.rotated(randf() * TAU) * dist * 0.15
		patrol_to = last_seen
		wait_t = 0.0
		return true
	if loud and dist < radius * 0.45:
		alert(p)
	else:
		last_seen = p + Vector2.RIGHT.rotated(randf() * TAU) * dist * 0.12
		if state == S.SUSPECT:
			state_t = minf(state_t, 1.0)
		_enter(S.SUSPECT)
	return true


func _turn(to: Vector2, dt: float, mul := 1.0) -> void:
	if to.length() < 0.01:
		return
	var a := face.angle_to(to)
	var m := deg_to_rad(float(d.turn)) * mul * dt * (0.6 if shock_t > 0.0 else 1.0)
	face = face.rotated(clampf(a, -m, m)).normalized()


func _go(to: Vector2, sp: float, dt: float, look := true) -> bool:
	if kind == "kite":
		if pos.distance_to(to) < 0.5:
			return true
		vel = pos.direction_to(to) * sp
	else:
		if pos.distance_to(to) < 0.6:
			return true
		vel = mover.dir_to(pos, to, d.radius, dt) * sp
	if look:
		_turn(vel, dt)
	return vel.length() < 0.01


func _patrol(dt: float) -> void:
	if kind == "stake":
		face = face.rotated(sin(state_t * 0.5) * 0.45 * dt)
		return
	if kind == "sorter":
		return
	if pack_lead and is_instance_valid(pack_lead) and pack_lead.state != S.DEAD:
		if pos.distance_to(pack_lead.pos) > 2.5:
			_go(pack_lead.pos, float(d.walk) * 1.3, dt)
		return
	wait_t -= dt
	if wait_t > 0.0:
		return
	if _go(patrol_to, d.walk, dt):
		wait_t = randf_range(1.0, 3.0)
		for i in 6:
			var c := home + Vector2.RIGHT.rotated(randf() * TAU) * randf_range(2, 8)
			if world.grid.at(world.grid.cell(c)) == 0 and world.grid.los(home, c, true):
				patrol_to = c
				break


func _suspect(dt: float) -> void:
	if state_t < 0.5:
		_turn(last_seen - pos, dt)
	elif float(d.speed) == 0.0 or _go(last_seen, float(d.walk) * 1.4, dt):
		face = face.rotated(sin(state_t * 2.0) * 1.2 * dt)
		if state_t > 5.0:
			_enter(S.PATROL)
	if state_t > 14.0:
		_enter(S.PATROL)


## 놓친 플레이어를 찾는다. 마지막으로 본 곳에 가 본 뒤 그 둘레를 몇 군데 뒤지고,
## 시간이 다 되면 다른 구역으로 옮겨 순찰한다.
func _search(dt: float) -> void:
	var A: Dictionary = Game.rules.ai
	if float(d.speed) == 0.0:
		face = face.rotated(1.2 * side * dt)
	elif wait_t > 0.0:
		wait_t -= dt
		face = face.rotated(2.2 * side * dt)
	elif _go(patrol_to, float(d.speed) * 0.6, dt):
		wait_t = randf_range(0.8, 1.6)
		side = -side
		patrol_to = _spot_near(last_seen, 2.0, float(A.search_r))
	if state_t > float(A.search_time):
		notice = 0.0
		_roam()
		_enter(S.PATROL)


## c 둘레에서 걸어갈 수 있고 c에서 보이는 자리 하나.
func _spot_near(c: Vector2, r0: float, r1: float) -> Vector2:
	for i in 10:
		var q := c + Vector2.RIGHT.rotated(randf() * TAU) * randf_range(r0, r1)
		if world.grid.at(world.grid.cell(q)) == 0 and world.grid.los(c, q, true):
			return q
	return c


## 순찰 구역을 옮긴다. 플레이어를 놓친 곳에서 떨어진 다른 구역으로 간다.
func _roam() -> void:
	if float(d.speed) == 0.0 or (pack_lead and is_instance_valid(pack_lead) and pack_lead.state != S.DEAD):
		return
	var A: Dictionary = Game.rules.ai
	var lim := Vector2(world.grid.w, world.grid.h) * Grid.CELL - Vector2(3, 3)
	for i in 24:
		var q := (pos + Vector2.RIGHT.rotated(randf() * TAU) * randf_range(float(A.roam_min), float(A.roam_max))).clamp(Vector2(3, 3), lim)
		if world.grid.at(world.grid.cell(q)) != 0:
			continue
		if q.distance_to(world.player.pos) < float(A.roam_clear):
			continue
		home = q
		patrol_to = q
		wait_t = 0.0
		return


func _combat(dt: float) -> void:
	if _foe_dead():
		_enter(S.PATROL)
		return
	if unseen_t > float(Game.rules.ai.lose) and act == "":
		_enter(S.SEARCH)
		return
	call("_do_" + kind, dt)


# ---------- 종류별 전투 ----------

func _do_tick(dt: float) -> void:
	var p := fpos()
	match act:
		"arm":
			_turn(p - pos, dt)
			body.scale = Vector3.ONE * (1.0 + 0.16 * sin(state_t * 40.0))
			if act_t <= 0.0:
				act = "leap"
				act_t = 0.42
				charge_dir = pos.direction_to(p)
				Sfx.play("dash", pos, -6.0)
		"leap":
			vel = charge_dir * float(d.leap)
			if act_t <= 0.0 or pos.distance_to(p) < 1.0:
				_explode(false)
		_:
			var t := p if sees else last_seen
			_go(t, d.speed, dt)
			if sees and pos.distance_to(p) < 3.6:
				act = "arm"
				act_t = d.fuse
				Sfx.play("beep", pos)


## foes: 이웃 기계까지 터뜨리는가. 플레이어가 쏘아 터뜨렸을 때만 그렇다.
## 스스로 뛰어들어 터질 때 이웃까지 죽이면 무리가 한 번에 사라져 위협이 되지 않는다.
func _explode(foes := true) -> void:
	if state == S.DEAD:
		return
	# 먼저 죽은 상태로 만들어야 이웃끼리 서로를 끝없이 터뜨리지 않는다.
	_die(true)
	world.boom(pos, d.boom_r, d.boom_dmg, self, foes)


func _do_sentry(dt: float) -> void:
	var p := fpos()
	var dist := pos.distance_to(p)
	match act:
		"windup":
			_turn(p - pos, dt)
			if act_t <= 0.0:
				act = "burst"
				shots_left = int(d.burst)
		"burst":
			# 걷기만 해서는 피할 수 없게 움직이는 쪽을 조금 앞질러 쏜다. 구르기와 엄폐가 회피다.
			var pv := fvel() * minf(0.8, dist / float(d.bullet_speed)) * float(d.get("lead", 0.0))
			_turn(p + pv - pos, dt, 0.35)
			if act_t <= 0.0:
				_fire(face, d.spread, d.dmg, d.bullet_speed, "e_shot")
				shots_left -= 1
				act_t = d.burst_gap
				if shots_left <= 0:
					_drop_token()
					_vent()
		"vent":
			# 배기 중에는 옆으로 천천히 움직인다. 등을 돌리지 않아도 약점이 열려 있다.
			_turn(p - pos, dt, 0.4)
			vel = (p - pos).normalized().orthogonal() * side * float(d.walk)
			if act_t <= 0.0:
				act = ""
				side = -side
		_:
			# 엄폐물에 사선이 막히면 제자리에서 쏘지 않고 자리를 옮긴다.
			if sees and dist < float(d.keep_max) and world.shot_clear(pos, p):
				_turn(p - pos, dt)
				if dist < float(d.keep_min):
					vel = -pos.direction_to(p) * float(d.walk)
				else:
					vel = pos.direction_to(p).orthogonal() * side * float(d.walk)
				if absf(face.angle_to(p - pos)) < 0.2 and _may_attack() and _take_token():
					act = "windup"
					act_t = d.windup
					Sfx.play("beep", pos, -10.0)
			else:
				_go(p if sees else last_seen, d.speed, dt)


func _do_bulwark(dt: float) -> void:
	var p := fpos()
	var dist := pos.distance_to(p)
	match act:
		"windup":
			if act_t > 0.3:
				_turn(p - pos, dt, 0.9)
			_tele_line(1.9, world.grid.ray(pos, face, d.charge_dist, true), act_t / float(d.windup))
			if act_t <= 0.0:
				act = "charge"
				charge_dir = face
				charge_left = d.charge_dist
				_hide_tele()
				Sfx.play("charge", pos)
		"charge":
			vel = charge_dir * float(d.charge_speed)
			var before := pos
			var next := world.grid.move(pos, d.radius, vel * dt)
			charge_left -= vel.length() * dt
			if pos.distance_to(p) < float(d.radius) + 0.6:
				_hurt_foe(d.dmg)
				world.kick(charge_dir, 1.2)
				charge_left = 0.0
			elif next.distance_to(before) < vel.length() * dt * 0.5:
				# 벽에 박으면 스스로 멈춘다. 벽을 등지고 피하는 플레이의 보상이다.
				world.kick(charge_dir, 0.8)
				Sfx.play("slam", pos)
				stun(2.6)
				return
			if charge_left <= 0.0:
				_vent()
		"vent":
			if act_t <= 0.0:
				act = ""
		_:
			_go(p if sees else last_seen, d.speed, dt, false)
			_turn((p if sees else last_seen) - pos, dt)
			if sees and dist < 9.5 and absf(face.angle_to(p - pos)) < 0.15 and world.grid.clear(pos, p, 0.5) and _may_attack():
				act = "windup"
				act_t = d.windup
				Sfx.play("rev", pos)


func _do_kite(dt: float) -> void:
	var p := fpos() if sees else last_seen
	if act == "flee":
		_go(pos - pos.direction_to(p) * 5.0, d.speed, dt)
		if act_t <= 0.0:
			act = ""
		return
	var want := p + (pos - p).normalized().rotated(side * 0.5) * float(d.orbit)
	_go(want, d.speed, dt, false)
	_turn(p - pos, dt)
	var ok := sees and pos.distance_to(p) < float(d.orbit) + 4.0
	lock = clampf(lock + (dt if ok else -dt * 1.5), 0.0, d.lock)
	_beam(p, lock / float(d.lock), "ffc53d")
	if ok and fmod(lock, 0.5) < dt:
		Sfx.play("beep", pos, -12.0)
	if lock >= float(d.lock):
		lock = 0.0
		act = "flee"
		act_t = 4.0
		_beam(p, 0.0, "ffc53d")
		world.raise_alarm(d.alarm, pos)
		world.text(pos, "신고!", Color("ff4d3d"))
		Sfx.play("siren", pos)
		for e in world.enemies:
			if e != self and e.pos.distance_to(pos) < float(d.call_r) and e.kind != "sorter" and not (e is Raider):
				e.alert(p)


func _do_stake(dt: float) -> void:
	var p := fpos()
	var dist := pos.distance_to(p)
	match act:
		"windup":
			# 플레이어가 갈 곳을 겨눈다. 마지막 순간에는 조준을 고정해 방향을 바꿔 피할 틈을 준다.
			var fix: float = d.aim_lock
			var locked := act_t <= fix
			if not locked:
				var lead := fvel().limit_length(6.5) * (fix + dist / float(d.bullet_speed))
				_turn(p + lead - pos, dt, 1.6)
				if act_t - dt <= fix:
					Sfx.play("beep", pos)
			var l := world.grid.ray(pos, face, d.sight)
			_beam(pos + face * l, 2.2 if locked else 0.2 + 0.6 * (1.0 - act_t / float(d.windup)), "ff4d3d")
			if not sees and not locked:
				act = ""
				_hide_tele()
				_drop_token()
			elif act_t <= 0.0:
				_fire(face, 0.0, d.dmg, d.bullet_speed, "awl")
				_hide_tele()
				_drop_token()
				_vent()
		"vent":
			if act_t <= 0.0:
				act = ""
		_:
			_turn((p if sees else last_seen) - pos, dt)
			if sees and absf(face.angle_to(p - pos)) < 0.12 and _may_attack() and _take_token():
				act = "windup"
				act_t = d.windup
				Sfx.play("rev", pos, -6.0)


func _do_mender(dt: float) -> void:
	var p := fpos()
	if ward == null or not is_instance_valid(ward) or ward.state == S.DEAD or state_t > 3.0:
		state_t = 0.0
		ward = null
		var best := 18.0
		for e in world.enemies:
			if e == self or e.state == S.DEAD or e.kind == "mender" or e.kind == "tick" or e is Raider:
				continue
			var miss := 1.0 - (e.hp + e.plate) / (float(e.d.hp) + float(e.d.plate))
			var score := pos.distance_to(e.pos) - miss * 14.0
			if score < best:
				best = score
				ward = e
	if ward == null:
		# 고칠 대상이 없으면 달아난다.
		if sees:
			_go(pos - pos.direction_to(p) * 5.0, d.speed, dt)
		return
	var behind := ward.pos + p.direction_to(ward.pos) * 2.6
	_go(behind, d.speed, dt, false)
	_turn(ward.pos - pos, dt)
	var near := pos.distance_to(ward.pos) < float(d.heal_r) and world.grid.los(pos, ward.pos)
	var need := ward.hp < float(ward.d.hp) or ward.plate < float(ward.d.plate) or ward.act == "vent"
	if near and need and shock_t <= 0.0:
		ward.repair(float(d.heal_hp) * dt, float(d.heal_plate) * dt)
		ward.chill(float(d.cool) * dt)
		_beam(ward.pos, 1.0, "7be08a")
	else:
		_beam(ward.pos, 0.0, "7be08a")


func _do_sorter(dt: float) -> void:
	var p := fpos()
	var angry := hp < float(d.hp) * 0.5
	if spin:
		spin.rotation.y += dt * (4.0 if act == "ring" else 0.8)
	if pos.distance_to(home) > 13.0 and act == "":
		_go(home, d.speed, dt)
		return
	match act:
		"ring":
			if act_t <= 0.0:
				var n := 18 if angry else 14
				var gap := randi() % n
				var right := face.rotated(PI / 2)
				for i in n:
					# 탄막에 항상 빈 곳 두 칸을 남긴다.
					if (i - gap + n) % n < 2:
						continue
					# 부서진 포탑 쪽으로는 탄이 나오지 않는다. 그쪽이 안전지대가 된다.
					var fd := Vector2.RIGHT.rotated(TAU * i / n + shots_left * 0.2)
					if part("gun_r" if fd.dot(right) > 0.0 else "gun_l").broken:
						continue
					_fire(fd, 0.0, d.dmg, d.bullet_speed, "e_shot" if i == 0 or i == 2 else "")
				shots_left -= 1
				act_t = 0.62 if angry else 0.8
				if shots_left <= 0:
					_next(0.8)
		"slam":
			var t := 1.0 - act_t / float(d.windup)
			_tele_disc(charge_dir, d.slam_r, t)
			vel = (charge_dir - pos) * 2.2
			if act_t <= 0.0:
				_hide_tele()
				Sfx.play("slam", pos)
				world.kick(Vector2.DOWN, 1.4)
				world.ring(charge_dir, d.slam_r, "ff9a3d")
				if p.distance_to(charge_dir) < float(d.slam_r):
					_hurt_foe(d.slam_dmg)
				_next(0.7)
		"feed":
			if act_t <= 0.0:
				for i in (4 if angry else 3):
					var e := world.spawn("tick", pos + Vector2.RIGHT.rotated(TAU * i / 3.0) * 2.8)
					e.alert(p)
				_next(1.2)
		"vent":
			if act_t <= 0.0:
				act = ""
		"wait":
			_turn(p - pos, dt)
			if sees and pos.distance_to(p) > 6.0:
				vel = pos.direction_to(p) * float(d.speed)
			if act_t <= 0.0:
				act = ""
		_:
			if cycle >= (3 if angry else 2):
				cycle = 0
				_vent()
				world.text(pos, "과열", Color("5fe3d0"))
				return
			if not sees and unseen_t > 1.0:
				return
			cycle += 1
			# 부서진 부위의 공격은 더 쓰지 못한다.
			var can: Array[String] = []
			if not (part("gun_l").broken and part("gun_r").broken):
				can.append("ring")
			if not part("press").broken:
				can.append("slam")
			if not part("hatch").broken and world.alive("tick") <= 4:
				can.append("feed")
			if can.is_empty():
				cycle = 0
				_vent()
				world.text(pos, "무장 해제", Color("5fe3d0"))
				return
			match can.pick_random():
				"ring":
					act = "ring"
					shots_left = 5 if angry else 4
					act_t = 0.7
					Sfx.play("rev", pos)
				"slam":
					act = "slam"
					act_t = d.windup
					charge_dir = p
					Sfx.play("rev", pos)
				"feed":
					act = "feed"
					act_t = 0.9
					Sfx.play("siren", pos)


func _next(t: float) -> void:
	act = "wait"
	act_t = t


# ---------- 공격 보조 ----------

func _vent() -> void:
	act = "vent"
	act_t = d.vent
	vent_t = d.vent
	Sfx.play("vent", pos, -4.0)


func venting() -> bool:
	return vent_t > 0.0


## 화면 밖의 적은 공격을 시작하지 못한다. 화면에 들어온 뒤에도 짧게 기다린다.
func _may_attack() -> bool:
	if not (target() is Player):
		return true
	return world.mode == "range" or off_t >= float(Game.rules.raid.offscreen_delay)


func _take_token() -> bool:
	if not (target() is Player):
		return true
	if token:
		return true
	if world.tokens >= int(Game.rules.raid.shooters_max):
		return false
	world.tokens += 1
	token = true
	return true


func _drop_token() -> void:
	if token:
		token = false
		world.tokens -= 1


func _fire(dir: Vector2, spread: float, dmg: float, speed: float, snd: String) -> void:
	var s := spread
	var t = target()
	if t.running or t.dash_t > 0.0:
		s *= float(Game.rules.raid.run_dodge_spread)
	dir = dir.rotated(deg_to_rad(randf_range(-0.5, 0.5) * s))
	world.bullet(pos + dir * (float(d.radius) + 0.2), dir, speed, 30.0, {"dmg": dmg, "by": kind, "src": self}, false, Color("ff5a45"), 0, pos)
	world.muzzle(pos + dir * (float(d.radius) + 0.1), dir, "foe")
	if snd != "":
		Sfx.play(snd, pos, -5.0)


## 지정한 속도로 쏠 탄의 예상 위치.
func lead_point(from: Vector2, speed: float) -> Vector2:
	return pos + vel * minf(0.4, from.distance_to(pos) / speed)


func repair(h: float, pl: float) -> void:
	hp = minf(d.hp, hp + h)
	var was := plate
	plate = minf(d.plate, plate + pl)
	if was <= 0.0 and plate > 0.0:
		_plates()


## 수리공이 열을 식혀 배기를 일찍 끝낸다. 경직으로 멈춘 기계에는 통하지 않는다.
func chill(t: float) -> void:
	if act == "vent" and state == S.COMBAT:
		vent_t -= t
		act_t -= t


func stun(t: float) -> void:
	_enter(S.STUN)
	vent_t = t
	stagger = 0.0
	Sfx.play("vent", pos)


# ---------- 피격 ----------

## 피해 판정. 맞은 위치를 "core", "plate", "body" 중 하나로 돌려준다.
func take(h: Dictionary, dir: Vector2, power := 1.0) -> String:
	if state == S.DEAD:
		return "none"
	var zone := zone_of(dir)
	var dmg: float = float(h.dmg) * power
	if zone == "body":
		# 부위가 있는 적은 부위가 아닌 곳을 쏘면 피해가 크게 준다.
		dmg *= float(d.get("hull", 1.0))
	match zone:
		"core":
			dmg *= float(h.get("core", 1.5))
		"plate":
			# 방어 초과분이 클수록 피해가 완만하게 준다.
			dmg *= 2.0 / (maxf(0.0, float(d.armor) + 4.0 - float(h.get("ap", 0.0))) + 2.0)
			plate -= float(h.get("plate", 0.0)) * power
			if plate <= 0.0:
				plate = 0.0
				_plates()
				world.plate_break(self, dir)
	var shock: float = float(h.get("shock", 0.0)) * float(d.shock_mult) * power
	if zone == "plate":
		shock *= 0.35
	if shock > 0.0:
		dmg += shock
		shock_t = 1.2
	hp -= dmg
	flash = 1.0
	stagger += float(h.get("impact", 0.0)) * power * (1.0 if zone != "core" else 1.4)
	world.damage_text(self, dmg, zone)
	if hp <= 0.0:
		if kind == "tick" and act == "arm":
			_explode()
		else:
			_die(false)
		return zone
	_hit_by(h)
	if stagger >= float(d.stagger) and state != S.STUN and kind != "sorter":
		world.text(pos, "정지", Color("5fe3d0"))
		stun(1.5)
	return zone


# ---------- 부위 ----------

func part(id: String) -> Dictionary:
	for q in parts:
		if q.id == id:
			return q
	return {}


## 부위의 지도 위치.
func part_pos(q: Dictionary) -> Vector2:
	return pos - face * float(q.at[2]) + face.rotated(PI / 2) * float(q.at[0])


func part_pos3(q: Dictionary) -> Vector3:
	var p := part_pos(q)
	return Vector3(p.x, body.position.y + float(q.at[1]), p.y)


## 지금 그 자리에서 노릴 수 있는 부위인가.
func part_open(q: Dictionary, from: Vector2) -> bool:
	if q.broken or (q.id == "shield" and plate <= 0.0):
		return false
	if q.id == "core":
		if venting():
			return true
		if plate > 0.0:
			return false
	if q.id == "shield" and venting():
		return false
	var front := face.rotated(deg_to_rad(float(q.dir)))
	return absf(front.angle_to(from - pos)) <= deg_to_rad(float(q.arc)) * 0.5


## 탄이 실제로 지나가는 선에서 부위를 찾는다.
## 에임한 부위가 선 위에 있으면 그 부위다. 흩어지는 탄(산탄)은 가장 가까운 부위에 맞는다.
func part_hit(p: Vector2, dir: Vector2, from: Vector2, want: String, loose: bool) -> Dictionary:
	var best := {}
	var bs := 1.0
	for q in parts:
		if not part_open(q, from) or (not loose and q.id != want):
			continue
		var v := part_pos(q) - p
		# 과열되면 코어가 몸체 전체로 드러난다.
		var r: float = float(q.r) * (1.8 if q.id == "core" and venting() else 1.0)
		var s := absf(v.cross(dir)) / r
		if s < bs:
			bs = s
			best = q
	return best


func take_part(q: Dictionary, h: Dictionary, dir: Vector2, power := 1.0) -> String:
	if state == S.DEAD:
		return "none"
	if q.id == "shield":
		return take(h, dir, power)
	var dmg: float = float(h.dmg) * power
	if q.id == "core":
		dmg *= float(h.get("core", 1.5))
	var shock: float = float(h.get("shock", 0.0)) * float(d.shock_mult) * power
	dmg += shock
	hp -= dmg
	flash = 1.0
	world.damage_text(self, dmg, "core" if q.id == "core" else "part", part_pos(q))
	if q.id != "core":
		q.left -= dmg
		if q.left <= 0.0:
			_break(q)
	_hit_by(h)
	if hp <= 0.0:
		_die(false)
	return "core" if q.id == "core" else "part"


## 부위 파괴: 큰 피해를 주고, 그 부위의 공격을 없애고, 잠깐 과열시킨다.
func _break(q: Dictionary) -> void:
	q.broken = true
	q.left = 0.0
	hp -= float(d.part_burst)
	if q.has("node"):
		q.node.visible = false
	world.part_break(self, q)
	var using: bool = act == "ring" and q.use == "ring" and part("gun_l").broken and part("gun_r").broken
	if hp > 0.0 and not venting() and (using or q.use == act or act in ["", "wait"]):
		_hide_tele()
		cycle = 0
		_vent()
		act_t = d.part_vent
		vent_t = d.part_vent


func zone_of(dir: Vector2) -> String:
	if vent_t > 0.0:
		return "core"
	var from := absf(face.angle_to(-dir))
	if float(d.core_arc) > 0.0 and from > PI - deg_to_rad(float(d.core_arc)) * 0.5:
		return "core"
	if plate > 0.0 and from <= deg_to_rad(float(d.plate_arc)) * 0.5:
		return "plate"
	return "body"


func _die(quiet: bool) -> void:
	_enter(S.DEAD)
	_drop_token()
	_hide_tele()
	if beam:
		beam.visible = false
	world.on_enemy_dead(self, quiet)


# ---------- 외형 ----------

func _build() -> void:
	body = Node3D.new()
	add_child(body)
	eye_mat = StandardMaterial3D.new()
	eye_mat.emission_enabled = true
	eye_mat.emission_energy_multiplier = 2.2
	eye_mat.albedo_color = Color(EYE[S.PATROL])
	eye_mat.emission = Color(EYE[S.PATROL])
	var dark := "2f373d"
	var mid := "5d6a70"
	var paint := "c9b27c"
	var art := Art.model("foes/" + kind)
	if art:
		_bind(art)
		return
	plates = Node3D.new()
	vents = Node3D.new()
	match kind:
		"tick":
			Shapes.ball(body, 0.36, Vector3(0, 0.42, 0), mid).scale = Vector3(1, 0.75, 1.15)
			Shapes.box(body, Vector3(0.3, 0.16, 0.3), Vector3(0, 0.66, 0.06), "c8553d")
			for i in 6:
				var l := _leg(Vector3(0.28 * (1 if i < 3 else -1), 0.4, -0.26 + 0.26 * (i % 3)))
				Shapes.box(l, Vector3(0.36, 0.07, 0.07), Vector3(0.18 * (1 if i < 3 else -1), 0, 0), dark)
				Shapes.box(l, Vector3(0.07, 0.36, 0.07), Vector3(0.36 * (1 if i < 3 else -1), -0.18, 0), dark)
			_eye(Vector3(0.26, 0.1, 0.06), Vector3(0, 0.48, -0.4))
		"sentry":
			Shapes.box(body, Vector3(0.72, 0.62, 0.56), Vector3(0, 1.2, 0), mid)
			Shapes.box(body, Vector3(0.4, 0.26, 0.4), Vector3(0, 1.66, -0.04), dark)
			Shapes.cyl(body, 0.08, 0.8, Vector3(0.48, 1.22, -0.4), dark).rotation.x = PI / 2
			Shapes.box(body, Vector3(0.22, 0.26, 0.42), Vector3(0.48, 1.22, 0), paint)
			for s in [-1, 1]:
				var l := _leg(Vector3(0.24 * s, 0.9, 0))
				Shapes.box(l, Vector3(0.18, 0.9, 0.22), Vector3(0, -0.45, 0), dark)
				Shapes.box(l, Vector3(0.26, 0.1, 0.42), Vector3(0, -0.85, -0.08), paint)
			Shapes.box(plates, Vector3(0.86, 0.66, 0.12), Vector3(0, 1.2, -0.36), paint)
			Shapes.box(plates, Vector3(0.86, 0.1, 0.14), Vector3(0, 1.2, -0.37), "c8553d")
			_vent_box(Vector3(0.42, 0.36, 0.14), Vector3(0, 1.22, 0.32))
			_eye(Vector3(0.3, 0.09, 0.06), Vector3(0, 1.68, -0.25))
		"bulwark":
			Shapes.box(body, Vector3(1.4, 0.9, 1.5), Vector3(0, 0.95, 0.1), mid)
			Shapes.box(body, Vector3(0.9, 0.4, 0.8), Vector3(0, 1.58, 0.1), dark)
			for s in [-1, 1]:
				Shapes.box(body, Vector3(0.36, 0.62, 1.8), Vector3(0.78 * s, 0.34, 0.1), "20262a")
				Shapes.box(body, Vector3(0.38, 0.16, 1.5), Vector3(0.78 * s, 0.34, 0.1), dark)
			Shapes.box(plates, Vector3(2.0, 1.3, 0.2), Vector3(0, 0.95, -0.92), paint)
			for i in 4:
				Shapes.box(plates, Vector3(0.18, 1.32, 0.22), Vector3(-0.75 + 0.5 * i, 0.95, -0.93), "2f373d").rotation.z = 0.5
			Shapes.box(plates, Vector3(0.2, 0.8, 0.9), Vector3(-0.98, 1.05, -0.45), paint)
			Shapes.box(plates, Vector3(0.2, 0.8, 0.9), Vector3(0.98, 1.05, -0.45), paint)
			_vent_box(Vector3(0.9, 0.5, 0.16), Vector3(0, 1.05, 0.88))
			_eye(Vector3(0.6, 0.12, 0.08), Vector3(0, 1.64, -0.32))
		"kite":
			body.position.y = 1.9
			Shapes.ball(body, 0.26, Vector3(0, 0, 0), mid).scale = Vector3(1, 0.7, 1.3)
			spin = Node3D.new()
			body.add_child(spin)
			for s in [-1, 1]:
				Shapes.box(body, Vector3(0.8, 0.05, 0.22), Vector3(0.45 * s, 0.05, 0.05), paint).rotation.z = 0.18 * s
				Shapes.cyl(body, 0.24, 0.03, Vector3(0.82 * s, 0.16, 0.05), "dfe8e4", 0.0, 0.35)
			Shapes.box(body, Vector3(0.06, 0.3, 0.3), Vector3(0, 0.14, 0.42), "c8553d")
			_eye(Vector3(0.2, 0.14, 0.1), Vector3(0, -0.08, -0.32))
		"stake":
			Shapes.cyl(body, 0.75, 0.3, Vector3(0, 0.15, 0), "20262a")
			Shapes.cyl(body, 0.4, 0.8, Vector3(0, 0.6, 0), dark, 0.0, 1.0, 0.28)
			Shapes.box(body, Vector3(0.6, 0.5, 0.9), Vector3(0, 1.3, 0.05), mid)
			Shapes.cyl(body, 0.09, 1.5, Vector3(0, 1.3, -1.0), dark).rotation.x = PI / 2
			Shapes.cyl(body, 0.14, 0.22, Vector3(0, 1.3, -1.7), paint).rotation.x = PI / 2
			for s in [-1, 1]:
				Shapes.box(plates, Vector3(0.12, 0.8, 1.0), Vector3(0.44 * s, 1.3, -0.2), paint)
			Shapes.box(plates, Vector3(0.8, 0.3, 0.1), Vector3(0, 1.0, -0.5), paint)
			_vent_box(Vector3(0.4, 0.34, 0.14), Vector3(0, 1.3, 0.54))
			_eye(Vector3(0.22, 0.14, 0.06), Vector3(0, 1.62, -0.3))
		"mender":
			Shapes.cyl(body, 0.42, 0.5, Vector3(0, 0.85, 0), "dfe8e4", 0.0, 1.0, 0.34)
			Shapes.box(body, Vector3(0.5, 0.12, 0.1), Vector3(0, 0.88, -0.38), "7be08a", 0.6)
			Shapes.box(body, Vector3(0.12, 0.4, 0.1), Vector3(0, 0.88, -0.38), "7be08a", 0.6)
			Shapes.ball(body, 0.46, Vector3(0, 0.36, 0), dark).scale.y = 0.7
			for s in [-1, 1]:
				var l := _leg(Vector3(0.42 * s, 1.0, 0))
				Shapes.box(l, Vector3(0.08, 0.08, 0.6), Vector3(0, 0, -0.3), paint)
				Shapes.box(l, Vector3(0.16, 0.16, 0.12), Vector3(0, 0, -0.62), "7be08a", 0.8)
			_vent_box(Vector3(0.34, 0.3, 0.12), Vector3(0, 0.86, 0.38))
			_eye(Vector3(0.22, 0.1, 0.08), Vector3(0, 1.2, -0.28))
		"sorter":
			Shapes.cyl(body, 1.5, 0.5, Vector3(0, 0.45, 0), "20262a")
			Shapes.cyl(body, 1.1, 1.3, Vector3(0, 1.3, 0), mid, 0.0, 1.0, 0.9)
			Shapes.cyl(body, 0.8, 0.5, Vector3(0, 2.2, 0), dark, 0.0, 1.0, 0.5)
			spin = Node3D.new()
			spin.position.y = 2.55
			body.add_child(spin)
			for i in 2:
				Shapes.box(spin, Vector3(1.3, 0.08, 0.16), Vector3.ZERO, paint).rotation.y = PI / 2 * i
			for q in parts:
				var n := Node3D.new()
				var at := Vector3(q.at[0], q.at[1], q.at[2])
				n.position = at
				body.add_child(n)
				q.node = n
				match q.id:
					"shield":
						n.position = Vector3.ZERO
						for i in 3:
							var pn := Node3D.new()
							pn.rotation.y = 0.62 * (i - 1)
							n.add_child(pn)
							Shapes.box(pn, Vector3(0.96, 1.35, 0.18), Vector3(0, 1.2, -1.36), paint if i != 1 else "c8553d")
							Shapes.box(pn, Vector3(0.96, 0.14, 0.2), Vector3(0, 1.5, -1.37), dark)
					"core":
						Shapes.ball(n, 0.5, Vector3(0, 0, 0.1), "5fe3d0", 1.8)
						Shapes.box(n, Vector3(1.1, 0.12, 0.3), Vector3(0, 0.5, 0), dark)
						Shapes.box(n, Vector3(1.1, 0.12, 0.3), Vector3(0, -0.5, 0), dark)
					"gun_l", "gun_r":
						Shapes.box(n, Vector3(0.6, 0.7, 0.8), Vector3.ZERO, "4f6f8f")
						Shapes.cyl(n, 0.13, 0.9, Vector3(0, 0.05, -0.7), dark).rotation.x = PI / 2
						Shapes.box(n, Vector3(0.64, 0.12, 0.84), Vector3(0, 0.3, 0), "ffc53d", 0.5)
						Shapes.box(body, Vector3(0.7, 0.25, 0.35), Vector3(at.x * 0.6, at.y - 0.3, at.z), dark)
					"press":
						Shapes.box(n, Vector3(0.4, 2.0, 0.4), Vector3(0, -0.6, 0), paint)
						Shapes.box(n, Vector3(0.85, 0.55, 0.85), Vector3(0, 0.45, 0), "c8553d")
						Shapes.box(n, Vector3(0.89, 0.12, 0.89), Vector3(0, 0.25, 0), dark)
					"hatch":
						Shapes.box(n, Vector3(0.95, 1.0, 0.5), Vector3.ZERO, "5d8f5a")
						Shapes.box(n, Vector3(0.7, 0.6, 0.12), Vector3(0, 0.05, 0.24), "20262a")
						Shapes.box(n, Vector3(0.74, 0.1, 0.14), Vector3(0, 0.4, 0.26), "ffc53d", 0.5)
			for i in 3:
				var vn := Node3D.new()
				vn.rotation.y = TAU * i / 3 + 0.5
				vents.add_child(vn)
				Shapes.box(vn, Vector3(0.5, 0.6, 0.2), Vector3(0, 1.3, -1.06), "5fe3d0", 2.6)
			_eye(Vector3(0.7, 0.2, 0.12), Vector3(0, 2.2, -0.7))
	body.add_child(plates)
	body.add_child(vents)
	vents.visible = kind != "sorter"
	_plates()


## GLB의 이름 붙은 노드를 게임이 움직이는 변수에 연결한다.
func _bind(art: Node3D) -> void:
	body.add_child(art)
	if kind == "kite":
		body.position.y = 1.9
	plates = art.get_node_or_null("Plates")
	if plates == null:
		plates = Node3D.new()
		art.add_child(plates)
	vents = art.get_node_or_null("Vents")
	if vents == null:
		vents = Node3D.new()
		art.add_child(vents)
	spin = art.get_node_or_null("Spin")
	eye = art.get_node("Eye")
	eye.material_override = eye_mat
	while art.has_node("Leg_%d" % legs.size()):
		legs.append(art.get_node("Leg_%d" % legs.size()))
	for q in parts:
		q.node = art.get_node("Part_" + q.id)
	vents.visible = kind != "sorter"
	_plates()


func _leg(at: Vector3) -> Node3D:
	var l := Node3D.new()
	l.position = at
	body.add_child(l)
	legs.append(l)
	return l


func _vent_box(size: Vector3, at: Vector3) -> void:
	# 등 뒤 코어는 늘 은은하게 빛난다. 어디를 노릴지 설명 없이 보이게 한다.
	Shapes.box(vents, size, at, "5fe3d0", 1.6)


func _eye(size: Vector3, at: Vector3) -> void:
	eye = Shapes.box(body, size, at, "ffffff")
	eye.material_override = eye_mat


func _plates() -> void:
	plates.visible = plate > 0.0
	for q in parts:
		if q.id == "shield" and q.has("node"):
			q.node.visible = plate > 0.0


func sync() -> void:
	position = Vector3(pos.x, 0, pos.y)
	if body:
		body.rotation.y = atan2(-face.x, -face.y)


func _animate(dt: float) -> void:
	phase += vel.length() * dt * 3.0
	var amt := clampf(vel.length() / 3.0, 0.0, 1.0)
	for i in legs.size():
		legs[i].rotation.x = sin(phase + (PI if i % 2 else 0.0)) * 0.55 * amt
	if kind == "kite":
		body.position.y = 1.9 + sin(Time.get_ticks_msec() * 0.003 + home.x) * 0.15
		body.rotation.z = clampf(vel.length() * 0.05, 0, 0.3) * side
	var open := vent_t > 0.0
	if kind == "sorter":
		vents.visible = open
		# 과열되면 방패가 내려가 코어가 보인다.
		var sh: Node3D = part("shield").node
		sh.position.y = lerpf(sh.position.y, -1.0 if open else 0.0, minf(1.0, dt * 6.0))
	else:
		vents.scale = Vector3.ONE * (1.25 + 0.15 * sin(state_t * 18.0) if open else 1.0)
	if act != "arm":
		body.scale = Vector3.ONE * (1.0 + flash * 0.07)
	body.rotation.x = 0.16 if state == S.STUN else 0.0
	eye_mat.emission_energy_multiplier = 5.0 if act == "windup" and fmod(act_t, 0.16) < 0.08 else 2.2


func _tele_line(width: float, length: float, t: float) -> void:
	if tele == null:
		tele = Shapes.box(self, Vector3(1, 0.02, 1), Vector3.ZERO, "ff4d3d", 0.0, 0.34)
	tele.visible = true
	tele.scale = Vector3(width * (1.0 - t * 0.5), 1, length)
	tele.position = Vector3(face.x, 0, face.y) * length * 0.5 + Vector3(0, 0.09, 0)
	tele.rotation.y = body.rotation.y


func _tele_disc(at: Vector2, r: float, t: float) -> void:
	if tele == null:
		tele = Shapes.disc(self, 1.0, "ff4d3d", 0.3)
		tele.top_level = true
	tele.visible = true
	tele.global_position = Vector3(at.x, 0.09, at.y)
	tele.scale = Vector3(r * t, 1, r * t)


func _hide_tele() -> void:
	if tele:
		tele.visible = false
	if beam:
		beam.visible = false


func _beam(to: Vector2, power: float, hex: String) -> void:
	if beam == null:
		beam = Shapes.box(self, Vector3(1, 1, 1), Vector3.ZERO, hex, 2.0, 0.7)
		beam.top_level = true
	beam.visible = power > 0.02
	if not beam.visible:
		return
	var y := body.position.y + (0.0 if kind == "kite" else 1.2)
	var a := Vector3(pos.x, y, pos.y)
	var b := Vector3(to.x, 1.0, to.y)
	if a.distance_to(b) < 0.1:
		beam.visible = false
		return
	var w := 0.02 + 0.06 * power
	beam.global_position = (a + b) * 0.5
	beam.look_at(b, Vector3.UP)
	beam.scale = Vector3(w, w, a.distance_to(b))
