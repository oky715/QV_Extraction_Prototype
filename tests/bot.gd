class_name Bot
extends RefCounted
## 사람 대신 레이드를 도는 봇. 밸런스 측정과 화면 캡처에 쓴다.
## 새로 본 적에게는 반응 시간을 두고, 예고 동작을 보면 구른다.

var w: World
var pl: Player
var mover: Mover
var seen := {}
var side := 1.0
var flip_t := 0.0
var want_crates := 7
var boss := false
## true면 장갑 정면에는 쏘지 않고 배기나 등 뒤를 기다린다.
var patient := false
var leaving := false
var exit_i := -1
var dodge_t := 0.0
## 사람 흉내: 반응 시간, 조준 오차(도), 이동 속도.
var react := 0.3
var miss := 0.0
var stroll := 1.0
var dodge := 0.75


func _init(world: World) -> void:
	w = world
	pl = w.player
	mover = Mover.new(w.grid)


func tick(dt: float) -> void:
	var c := pl.cmd
	c.move = Vector2.ZERO
	c.aim = Vector2.ZERO
	c.fire = false
	flip_t -= dt
	dodge_t -= dt
	if flip_t <= 0.0:
		flip_t = randf_range(0.7, 1.6)
		side = -side
	_dodge(c)
	var foe := _target(dt)
	if foe:
		if w.shot_clear(pl.pos, foe.pos):
			_fight(foe, c)
		elif not c.dash:
			c.move = mover.dir_to(pl.pos, foe.pos, 0.5, dt)
		return
	if pl.hp < pl.hp_max - 40.0 and pl.med_total() > 0:
		c.heal = true
		return
	var g := pl.gun()
	if not g.uses_heat() and g.ammo < int(g.d.mag) * 0.6:
		c.reload = true
	_travel(c, dt)


func _dodge(c: Dictionary) -> void:
	if pl.dash_cd > 0.0 or dodge_t > 0.0:
		return
	for e in w.enemies:
		var to := pl.pos - e.pos
		var d := to.length()
		var threat := false
		var out := to.normalized()
		match e.act:
			"charge": threat = d < 5.0 and absf(e.charge_dir.angle_to(to)) < 0.5
			"leap": threat = d < 3.0
			"slam": threat = e.act_t < 0.45 and pl.pos.distance_to(e.charge_dir) < 5.0
			"windup": threat = e.kind == "stake" and e.act_t < 0.14 and e.sees
		if threat:
			out = out.orthogonal() * side if e.act != "slam" else e.charge_dir.direction_to(pl.pos)
			# 사람처럼 가끔 놓친다.
			dodge_t = 0.8
			if randf() < dodge:
				c.move = out
				c.dash = true
			return


func _target(dt: float) -> Enemy:
	var best: Enemy = null
	var bs := INF
	for e in w.enemies:
		if e.state == Enemy.S.DEAD or not e.shown or not w.grid.los(pl.pos, e.pos):
			seen.erase(e)
			continue
		seen[e] = float(seen.get(e, 0.0)) + dt
		var d := pl.pos.distance_to(e.pos)
		if d > 17.0 or (e.kind == "sorter" and not boss and e.state != Enemy.S.COMBAT):
			continue
		var s := d
		if e.kind == "tick":
			s -= 5.0
		if e.kind == "kite" or e.kind == "mender":
			s -= 3.0
		if e.venting():
			s -= 4.0
		if s < bs:
			bs = s
			best = e
	return best if best and seen[best] > react else null


func _fight(e: Enemy, c: Dictionary) -> void:
	var g := pl.gun()
	var d := pl.pos.distance_to(e.pos)
	var to := pl.pos.direction_to(e.pos)
	if not g.uses_heat() and g.ammo == 0 and (g.reload_t > 0.8 or g.mags == 0):
		c.swap = true
	if pl.hp < 35.0 and pl.med_total() > 0 and d > 7.0:
		c.heal = true
	var ideal: float = clampf(float(g.d.range) * 0.5, 4.5, 9.0)
	var mv := to.orthogonal() * side * 0.8
	if d > ideal + 1.5:
		mv += to
	elif d < ideal - 1.5:
		mv -= to
	if e.kind == "tick" and d < 5.0:
		mv = -to
	if pl.dash_t <= 0.0 and not c.dash:
		c.move = mv.normalized()
	if d < float(g.d.range) * 0.9:
		c.aim = to
		# 부위가 있는 적은 열린 부위 하나를 골라 겨눈다.
		for id in ["core", "gun_r", "gun_l", "press", "hatch", "shield"]:
			var q := e.part(id)
			if not q.is_empty() and e.part_open(q, pl.pos):
				c.aim = e.part_pos(q) - pl.pos
				break
		if miss > 0.0:
			c.aim = c.aim.rotated(deg_to_rad(miss) * sin(w.clock * 5.3) * 1.4)
		if g.d.trigger == "release":
			c.fire = g.charge < 1.0
		else:
			c.fire = true
		if patient and e.zone_of(to) == "plate" and not e.kind in ["sorter"]:
			c.fire = false


func _travel(c: Dictionary, dt: float) -> void:
	var opened := 0
	for q in w.crates:
		if q.open:
			opened += 1
	if opened >= want_crates or w.time_left < 110.0 or (pl.hp < 45.0 and pl.med_total() == 0) or pl.ratio() >= 0.999:
		leaving = true
	var goal := Vector2.INF
	if leaving:
		if exit_i < 0 or (w.exits[exit_i].d.need != "" and not w.exits[exit_i].on and pl.bag.fuse == 0):
			exit_i = 0
			if pl.bag.fuse > 0 and w.grid.path_len(pl.pos, w.exits[1].p) < w.grid.path_len(pl.pos, w.exits[0].p) * 1.4:
				exit_i = 1
		goal = w.exits[exit_i].p
		if pl.pos.distance_to(goal) < 1.0:
			return
	else:
		var best := INF
		for q in w.crates:
			if q.open or (q.fuse and not boss):
				continue
			var l := w.grid.path_len(pl.pos, q.p)
			if l < best:
				best = l
				goal = q.p
		if goal == Vector2.INF:
			leaving = true
			return
		if pl.pos.distance_to(goal) < 1.2:
			return
	c.move = mover.dir_to(pl.pos, goal, 0.5, dt) * stroll
