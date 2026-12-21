class_name Player
extends Node3D

var world: World
var pos := Vector2.ZERO
var vel := Vector2.ZERO
var aim := Vector2(0, -1)
var hp := 100.0
var hp_max := 100.0
var guns: Array[Gun] = []
var cur := 0
var medkits := 2
var heal_t := 0.0
var dash_t := 0.0
var dash_cd := 0.0
var dash_dir := Vector2.ZERO
var dash_total := 0.3
var running := false
var dead := false
var god := false
var bag := {"scrap": 0, "chip": 0, "core": 0, "fuse": 0}
var fire_held := false
var hurt_t := 0.0
var step_t := 0.0
var aim_target: Enemy
## 에임이 올라간 부위의 id. 부위가 없는 적이면 비어 있다.
var aim_part := ""
var shots := 0
var aim_hold := 0.0
## 입력은 HUD(터치, 마우스)나 테스트 봇이 매 프레임 채운다.
var cmd := {"move": Vector2.ZERO, "aim": Vector2.ZERO, "cursor": null, "fire": false, "dash": false, "reload": false, "swap": false, "heal": false}

var body: Node3D
var gun_mesh: Node3D
var legs: Array[Node3D] = []
var walk_phase := 0.0
var laser: MeshInstance3D


func _ready() -> void:
	hp_max = Game.max_hp()
	hp = hp_max
	medkits = Game.medkits()
	for id in Game.save.loadout:
		guns.append(Gun.new(id))
	body = Node3D.new()
	add_child(body)
	var art := Art.model("player/scavenger")
	if art:
		body.add_child(art)
		legs = [art.get_node("Leg_0"), art.get_node("Leg_1")]
	else:
		_build_blocks()
	_show_gun()
	laser = Shapes.box(self, Vector3(0.05, 0.02, 1), Vector3.ZERO, "b79cff", 1.5, 0.55)
	laser.visible = false
	sync()


func _build_blocks() -> void:
	Shapes.box(body, Vector3(0.62, 0.62, 0.42), Vector3(0, 0.98, 0), "d9822b")
	Shapes.box(body, Vector3(0.66, 0.2, 0.46), Vector3(0, 0.78, 0), "5a4632")
	Shapes.box(body, Vector3(0.5, 0.66, 0.34), Vector3(0, 1.02, 0.36), "4f6f5d")
	Shapes.box(body, Vector3(0.54, 0.14, 0.38), Vector3(0, 1.4, 0.36), "c9b27c")
	Shapes.ball(body, 0.27, Vector3(0, 1.52, -0.02), "e8c9a0")
	Shapes.cyl(body, 0.36, 0.1, Vector3(0, 1.66, -0.02), "3d4a3a")
	Shapes.cyl(body, 0.24, 0.2, Vector3(0, 1.76, -0.02), "3d4a3a")
	Shapes.box(body, Vector3(0.36, 0.1, 0.1), Vector3(0, 1.55, -0.25), "5fe3d0", 0.8)
	for s in [-1, 1]:
		var l := Node3D.new()
		l.position = Vector3(0.17 * s, 0.7, 0)
		body.add_child(l)
		Shapes.box(l, Vector3(0.22, 0.7, 0.26), Vector3(0, -0.35, 0), "39424e")
		legs.append(l)


func gun() -> Gun:
	return guns[cur]


func _show_gun() -> void:
	if gun_mesh:
		gun_mesh.queue_free()
	gun_mesh = Shapes.gun(gun().id)
	gun_mesh.position = Vector3(0.26, 1.02, -0.36)
	body.add_child(gun_mesh)


func set_gun(i: int, id := "") -> void:
	if id != "":
		guns[i] = Gun.new(id)
	cur = i
	gun().charge = 0.0
	_show_gun()


func bag_weight() -> float:
	var t := 0.0
	for k in bag:
		t += bag[k] * float(Game.rules.loot[k].w)
	return t


func weight_factor() -> float:
	var r := bag_weight() / Game.bag()
	return 1.0 if r <= 0.7 else lerpf(1.0, 0.72, clampf((r - 0.7) / 0.5, 0.0, 1.0))


func tick(dt: float) -> void:
	if dead:
		return
	var R: Dictionary = Game.rules.player
	hurt_t = maxf(0.0, hurt_t - dt)
	dash_cd = maxf(0.0, dash_cd - dt)
	var g := gun()
	if cmd.swap and guns.size() > 1 and dash_t <= 0.0:
		g.reload_t = 0.0
		set_gun(1 - cur)
		g = gun()
		g.cool = maxf(g.cool, 0.25)
		Sfx.play("loaded")
	if cmd.reload and g.start_reload():
		heal_t = 0.0
	if cmd.heal and medkits > 0 and heal_t <= 0.0 and hp < hp_max:
		heal_t = R.heal_time
		g.reload_t = 0.0
		Sfx.play("shell")
	var mv: Vector2 = cmd.move.limit_length(1.0)
	if cmd.dash and dash_cd <= 0.0:
		# 구르기. 움직이던 방향으로, 서 있으면 조준 반대쪽으로 정해진 거리를 구른다.
		dash_dir = mv.normalized() if mv.length() > 0.1 else -aim
		dash_total = float(R.roll_time)
		dash_t = dash_total
		dash_cd = R.dash_cd
		heal_t = 0.0
		Sfx.play("dash")
	cmd.swap = false
	cmd.reload = false
	cmd.heal = false
	cmd.dash = false

	# 조준. 스틱 방향을 총기별 보정각 안의 적에게 붙인다.
	var want: Vector2 = cmd.aim
	fire_held = cmd.fire and heal_t <= 0.0 and dash_t <= 0.0
	aim_target = null
	var was := aim_part
	aim_part = ""
	if want.length() > 0.1:
		want = want.normalized()
		aim_target = world.assist(pos, want, g.d)
		var hit := {} if g.d.get("loose", false) else world.pick_part(pos, want, g.d, cmd.cursor, aim_target, was)
		if not hit.is_empty():
			aim_target = hit.e
			aim_part = hit.q.id
			want = pos.direction_to(aim_target.part_pos(hit.q) + aim_target.vel * minf(0.3, pos.distance_to(aim_target.pos) / float(g.d.speed)))
		elif aim_target and (aim_target.parts.is_empty() or cmd.cursor == null):
			want = pos.direction_to(aim_target.lead_point(pos, g.d.speed))
		aim = aim.slerp(want, minf(1.0, dt * 22.0)).normalized()
		aim_hold = 0.3
	elif aim_hold > 0.0:
		aim_hold -= dt
	elif mv.length() > 0.1:
		aim = aim.slerp(mv.normalized(), minf(1.0, dt * 12.0)).normalized()

	# 이동
	running = mv.length() > 0.9 and not cmd.fire and heal_t <= 0.0
	var sp: float = R.speed * float(g.d.move) * weight_factor()
	if cmd.fire:
		sp *= float(g.d.fire_move)
	elif running:
		sp *= float(R.run)
	if heal_t > 0.0:
		sp *= 0.45
	if dash_t > 0.0:
		# 처음에 빠르고 끝에서 느려진다. 평균 속도 x 시간 = roll_dist
		var p := 1.0 - dash_t / dash_total
		vel = dash_dir * float(R.roll_dist) / dash_total * (1.5 - p)
		dash_t = maxf(0.0, dash_t - dt)
	else:
		vel = vel.lerp(mv * sp, minf(1.0, dt * 14.0))
	pos = world.grid.move(pos, R.radius, vel * dt)
	if mv.length() > 0.3 and dash_t <= 0.0:
		step_t -= dt * vel.length()
		if step_t <= 0.0:
			step_t = 2.1
			Sfx.play("step", pos, -14.0 if running else -22.0)
			world.noise(pos, R.noise_run if running else R.noise_walk, false)

	if heal_t > 0.0:
		heal_t -= dt
		if heal_t <= 0.0:
			medkits -= 1
			hp = minf(hp_max, hp + Game.heal())
			Sfx.play("heal")
			world.text(pos, "+%d" % Game.heal(), Color("7be08a"))

	# 사격
	var eff := fire_held
	if g.tick(eff, dt):
		_shoot(g)
	sync()
	_animate(dt)


func _shoot(g: Gun) -> void:
	shots += 1
	var d := g.d
	var origin := pos + aim * 0.7
	var h := g.hit_data()
	h.part = aim_part
	h.loose = d.get("loose", false)
	if not world.grid.los(pos, origin):
		origin = pos
	var tip := pos + Vector2(gun_mesh.position.x, -0.36 - float(Fx.MUZZLE[g.id])).rotated(aim.angle() + PI / 2)
	for i in int(d.pellets):
		var a := deg_to_rad(randf_range(-0.5, 0.5) * g.spread)
		if int(d.pellets) > 1:
			a += deg_to_rad(float(d.cone) * (float(i) / (float(d.pellets) - 1.0) - 0.5))
		world.bullet(origin, aim.rotated(a), d.speed, d.range, h, true, Color(d.color), int(d.pierce), pos, g.id, tip)
	Sfx.play(g.id, pos)
	world.noise(pos, d.noise, true, d.alarm)
	world.muzzle(tip, aim, g.id)
	world.kick(aim, clampf(float(d.noise) / 90.0 * (1.0 if float(d.rps) > 4 else 2.2), 0.05, 0.9))
	gun_mesh.position.z = -0.2


# 구르기 앞부분만 무적이다. 끝의 일어서는 동작에는 맞는다.
func guarded() -> bool:
	return dash_t > 0.0 and dash_total - dash_t < float(Game.rules.player.roll_guard)


func hurt(dmg: float, from: Vector2, by := "") -> void:
	if dead or god or guarded():
		return
	hp -= dmg
	hurt_t = 0.5
	heal_t = 0.0
	world.on_player_hurt(dmg, by)
	Sfx.play("hurt")
	if hp <= 0.0:
		hp = 0.0
		dead = true
		body.rotation.x = -PI / 2
		body.position.y = 0.3
		world.on_player_dead()


func sync() -> void:
	position = Vector3(pos.x, 0, pos.y)
	body.rotation.y = atan2(-aim.x, -aim.y)


func _animate(dt: float) -> void:
	walk_phase += vel.length() * dt * 2.6
	var sw := sin(walk_phase) * clampf(vel.length() / 4.0, 0.0, 1.0) * 0.7
	legs[0].rotation.x = sw
	legs[1].rotation.x = -sw
	body.position.y = absf(cos(walk_phase)) * 0.06 * clampf(vel.length() / 4.0, 0.0, 1.0)
	body.rotation.x = 0.0
	body.position.x = 0.0
	body.position.z = 0.0
	if dash_t > 0.0:
		# 구르는 방향을 보고 몸의 가운데를 축으로 앞으로 한 바퀴 돈다.
		var p := 1.0 - dash_t / dash_total
		var turn := clampf(p / 0.85, 0.0, 1.0)
		body.rotation.y = atan2(-dash_dir.x, -dash_dir.y)
		body.rotation.x = -TAU * (turn * turn * (3.0 - 2.0 * turn))
		var mid := Vector3(0, 0.8, 0)
		body.position = mid - body.basis * mid
		body.position.y -= sin(turn * PI) * 0.25
		legs[0].rotation.x = -1.3 * sin(turn * PI)
		legs[1].rotation.x = legs[0].rotation.x
	gun_mesh.position.z = lerpf(gun_mesh.position.z, -0.36, minf(1.0, dt * 14.0))
	var g := gun()
	laser.visible = dash_t <= 0.0 and g.d.trigger == "release" and cmd.aim.length() > 0.1 and g.reload_t <= 0.0 and g.cool <= 0.0
	if laser.visible:
		var l := world.grid.ray(pos, aim, g.d.range)
		laser.scale = Vector3(1.0 + g.charge * 1.6, 1, l)
		laser.position = Vector3(aim.x, 0, aim.y) * l * 0.5 + Vector3(0, 1.0, 0)
		laser.rotation.y = body.rotation.y
