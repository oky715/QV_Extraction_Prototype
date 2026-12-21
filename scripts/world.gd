class_name World
extends Node3D
## 레이드 한 판. 지도 생성, 탄환, 소음과 경보, 상자, 탈출을 맡는다.

signal finished(result: Dictionary)

const CAM_YAW := PI / 4
const MARK := {"t": "tick", "s": "sentry", "b": "bulwark", "k": "kite", "j": "stake", "m": "mender", "X": "sorter"}

var mode := "raid"
var grid: Grid
var player: Player
var enemies: Array[Enemy] = []
var bullets: Array[Dictionary] = []
var crates: Array[Dictionary] = []
var exits: Array[Dictionary] = []
var spawns: Array[Vector2] = []
var tokens := 0
var time_left := 300.0
var alarm := 0.0
var alarm_step := 0
var quiet_t := 0.0
var over := false
var over_t := 0.0
var kills := {}
var cam: Camera3D
var cam_at := Vector2.ZERO
var shake := Vector2.ZERO
var texts: Array[Dictionary] = []
var pings: Array[Dictionary] = []
var debris: Array[Dictionary] = []
var idle: Array[MeshInstance3D] = []
var glow: OmniLight3D
var shade: MeshInstance3D
var shade_t := 0.0
var hud: Hud
var log_hits := {"core": 0, "plate": 0, "body": 0, "part": 0}
var dmg_log: Array[Vector2] = []
var hurt_log := {}
var clock := 0.0
var headless := false
var toast := ""
var toast_t := 0.0
## 다른 레이더(AI)가 들어올 시각과 자리. 플레이어가 고르지 않은 시작점에서 들어온다.
var raider_queue: Array[Dictionary] = []
var raiders_on := true
var raider_log := {"in": 0, "down": 0, "out": 0, "lost": 0}
## 바닥 꾸러미: 가방에 다 넣지 못한 것, 버린 것, 쓰러진 레이더의 가방. {"p", "items", "node", "bag"}
var piles: Array[Dictionary] = []
## 상자 내용물(회복약, 총)은 따로 굴린다. 기계 배치와 다른 검사의 무작위 흐름을 흔들지 않는다.
var loot_rng := RandomNumberGenerator.new()
## 0 이상이면 상자 내용물 무작위를 이 값으로 고정한다(검사용).
static var loot_seed := -1


func setup(m: String) -> void:
	mode = m
	headless = DisplayServer.get_name() == "headless"
	grid = Grid.new("res://data/map_%s.txt" % ("yard" if m == "raid" else "range"))
	time_left = Game.rules.raid.time
	_build_env()
	_build_map()
	player = Player.new()
	player.world = self
	add_child(player)
	# 시작점은 여러 곳 가운데 판마다 하나. 같은 길을 외우지 못하게 한다.
	var starts := grid.find("P")
	player.pos = starts[randi() % starts.size()]
	if loot_seed >= 0:
		loot_rng.seed = loot_seed
	else:
		loot_rng.randomize()
	if m == "raid":
		# 장착한 창고 총과 챙긴 회복약을 꺼낸다. 살아 나오지 못하면 함께 잃는다.
		var out := Game.carry_out()
		for k in out.meds:
			player.meds[k] = int(player.meds.get(k, 0)) + int(out.meds[k])
		player.refresh_quick()
	if m == "raid" and raiders_on:
		# 레이더 일정은 따로 굴린다. 기계 배치와 다른 무작위 흐름을 흔들지 않는다.
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		var R: Dictionary = Game.rules.raiders
		var free := starts.filter(func(q): return q != player.pos)
		for i in mini(int(R.count), free.size()):
			var q: Vector2 = free.pop_at(rng.randi() % free.size())
			raider_queue.append({"t": rng.randf_range(float(R.delay[0]), float(R.delay[1])), "p": q})
	player.add_child(AudioListener3D.new())
	(player.get_child(-1) as AudioListener3D).make_current()
	(player.get_child(-1) as Node3D).rotation.y = CAM_YAW
	cam_at = player.pos
	if m == "raid":
		for mk in grid.marks:
			if MARK.has(mk.c):
				var lead: Enemy = null
				for i in int(Game.foes[MARK[mk.c]].get("pack", 1)):
					var e := spawn(MARK[mk.c], mk.p + Vector2.RIGHT.rotated(i * 2.1) * 0.9 * minf(i, 1))
					if lead == null:
						lead = e
					else:
						e.pack_lead = lead
			match mk.c:
				"L": _crate(mk.p, false)
				"C": _crate(mk.p, false, true)
				"F": _crate(mk.p, true)
				"v": spawns.append(mk.p)
		_exit("lift", _pick_exit("A"))
		_exit("drain", _pick_exit("B"))
		say("고철을 챙겨 빠져나가세요")
	_camera(1.0)


# ---------- 환경 ----------

func _build_env() -> void:
	light(self)
	cam = Camera3D.new()
	cam.fov = 34
	cam.far = 90
	add_child(cam)
	cam.make_current()


## 빛과 색감. 리소스 미리보기도 이것을 쓴다.
static func light(to: Node) -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("10171a")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("8da9b8")
	env.ambient_light_energy = 0.68
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	# OpenGL(호환) 렌더러에서는 빛번짐이 배경 전체를 밝혀 끈다
	env.glow_enabled = RenderingServer.get_current_rendering_method() != "gl_compatibility"
	env.glow_intensity = 0.5
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.1
	var we := WorldEnvironment.new()
	we.environment = env
	to.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color("f5dab0")
	sun.light_energy = 1.42
	sun.rotation = Vector3(-0.85, CAM_YAW + 1.15, 0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 60.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	to.add_child(sun)


func _build_map() -> void:
	var size := Vector2(grid.w, grid.h) * Grid.CELL
	var plane := PlaneMesh.new()
	plane.size = size
	var floor_i := MeshInstance3D.new()
	floor_i.mesh = plane
	floor_i.position = Vector3(size.x / 2, 0, size.y / 2)
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode specular_disabled;
varying vec3 wp;
float h(vec2 p){ return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5); }
float n(vec2 p){ vec2 i=floor(p), f=fract(p); f=f*f*(3.0-2.0*f); return mix(mix(h(i),h(i+vec2(1,0)),f.x),mix(h(i+vec2(0,1)),h(i+vec2(1,1)),f.x),f.y); }
void vertex(){ wp = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz; }
void fragment(){
	vec2 p = wp.xz;
	vec2 g = fract(p / 4.0);
	float seam = step(min(min(g.x, 1.0-g.x), min(g.y, 1.0-g.y)), 0.012);
	float slab = h(floor(p / 4.0));
	float rust = smoothstep(0.52, 0.8, n(p * 0.35) * 0.7 + n(p * 1.7) * 0.3);
	vec3 c = mix(vec3(0.172,0.172,0.166), vec3(0.208,0.206,0.197), slab);
	c = mix(c, vec3(0.254,0.23,0.196), rust * 0.34);
	c *= 1.0 - seam * 0.24;
	c *= 0.94 + 0.12 * n(p * 6.0);
	ALBEDO = c * 0.5;
	ROUGHNESS = 0.95;
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	floor_i.material_override = sm
	add_child(floor_i)

	var walls: Array[Vector2i] = []
	var lows: Array[Vector2i] = []
	for y in grid.h:
		for x in grid.w:
			var k := grid.at(Vector2i(x, y))
			if k == Grid.WALL:
				walls.append(Vector2i(x, y))
			elif k == Grid.LOW:
				lows.append(Vector2i(x, y))
	if not _props(walls, ["wall_a", "wall_b", "wall_c"]):
		_multi(walls, Vector3(2, 2.3, 2), 1.15, ["4a5358", "525c60", "464f55"], 0.0)
		_multi(walls, Vector3(2.04, 0.14, 2.04), 2.36, ["7a4c30", "70452d", "634133"], 0.0)
	# 낮은 엄폐는 세 모양을 섞는다.
	var kinds := [[], [], []]
	for c in lows:
		kinds[absi(c.x * 7 + c.y * 13) % 3].append(c)
	if not _props(kinds[0], ["cover_container"]):
		_multi(kinds[0], Vector3(1.9, 1.05, 1.9), 0.52, ["3f6f68", "4a7a70", "376259"], 0.0)
		_multi(kinds[0], Vector3(1.96, 0.12, 0.3), 1.08, ["c9b27c"], 0.0)
	if not _props(kinds[1], ["cover_crates"]):
		_multi(kinds[1], Vector3(1.75, 0.95, 1.75), 0.47, ["8c5230", "a0603a"], 0.1)
		_multi(kinds[1], Vector3(1.2, 0.3, 1.2), 1.05, ["6f4226"], 0.5)
	if not _props(kinds[2], ["cover_scrap"]):
		_multi(kinds[2], Vector3(1.85, 0.8, 1.85), 0.4, ["6a6f5c", "747a63"], 0.04)
		_multi(kinds[2], Vector3(0.8, 0.35, 1.5), 0.97, ["c8553d", "b34a35"], 0.3)

	var im := ImmediateMesh.new()
	shade = MeshInstance3D.new()
	shade.mesh = im
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shade.material_override = Shapes.mat("060a0c", 0.0, 0.5)
	add_child(shade)


## GLB 소품을 칸마다 깐다. 하나라도 없으면 false를 돌려주고 기존 상자를 쓴다.
func _props(list: Array, names: Array) -> bool:
	var meshes := names.map(func(n): return Art.mesh("props/" + n))
	if meshes.has(null):
		return false
	if headless:
		return true
	for k in meshes.size():
		var at: Array = list.filter(func(c): return absi(c.x * 5 + c.y * 11) % meshes.size() == k)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = meshes[k]
		mm.instance_count = at.size()
		for i in at.size():
			var p := grid.center(at[i])
			# 같은 모양이 반복돼 보이지 않게 90도씩 돌린다.
			var turn := absi(at[i].x * 3 + at[i].y * 7) % 4 * PI / 2
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, turn), Vector3(p.x, 0, p.y)))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		add_child(mi)
	return true


func _multi(list: Array, size: Vector3, y: float, colors: Array, twist: float) -> void:
	if list.is_empty() or headless:
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var bm := BoxMesh.new()
	bm.size = size
	var mt := StandardMaterial3D.new()
	mt.vertex_color_use_as_albedo = true
	mt.vertex_color_is_srgb = true
	mt.roughness = 0.9
	bm.material = mt
	mm.mesh = bm
	mm.instance_count = list.size()
	for i in list.size():
		var c: Vector2i = list[i]
		var p := grid.center(c)
		var r := fmod(absf(sin(c.x * 12.9 + c.y * 78.2) * 437.5), 1.0)
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, (r - 0.5) * 2.0 * twist), Vector3(p.x, y, p.y)))
		mm.set_instance_color(i, Color(colors[int(r * 97) % colors.size()]))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	add_child(mi)


## rich: 좋은 상자. 맵 안쪽, 위험한 곳에 있고 회로와 코어가 더 나온다. 같은 상자 모델 위에 호박색 띠를 얹어 구분한다.
func _crate(p: Vector2, fuse: bool, rich := false) -> void:
	var n := Node3D.new()
	n.position = Vector3(p.x, 0, p.y)
	n.rotation.y = fmod(p.x * 3.7 + p.y, 1.0) - 0.5
	add_child(n)
	if rich:
		Shapes.box(n, Vector3(1.2, 0.05, 0.12), Vector3(0, 0.82, 0), "ffc53d", 1.6)
		Shapes.box(n, Vector3(0.12, 0.05, 0.85), Vector3(0, 0.82, 0), "ffc53d", 1.6)
	var art := Art.model("props/crate_fuse" if fuse else "props/crate")
	if art:
		n.add_child(art)
		crates.append({"p": p, "t": 0.0, "open": false, "fuse": fuse, "rich": rich, "lid": art.get_node("Lid"), "lamp": art.get_node("Lamp")})
		return
	Shapes.box(n, Vector3(1.1, 0.6, 0.75), Vector3(0, 0.3, 0), "b79cff" if fuse else "d9a441")
	Shapes.box(n, Vector3(1.14, 0.12, 0.79), Vector3(0, 0.36, 0), "2f373d")
	var lid := Shapes.box(n, Vector3(1.14, 0.14, 0.8), Vector3(0, 0.67, 0), "2f373d")
	var lamp := Shapes.box(n, Vector3(0.2, 0.08, 0.06), Vector3(0, 0.5, 0.4), "5fe3d0", 2.5)
	crates.append({"p": p, "t": 0.0, "open": false, "fuse": fuse, "rich": rich, "lid": lid, "lamp": lamp})


## 맵에 있는 같은 글자의 탈출구 묶음들. 붙어 있는 칸끼리 하나다.
func exit_spots(ch: String) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var cnt: Array[int] = []
	for p in grid.find(ch):
		var hit := -1
		for i in out.size():
			if out[i].distance_to(p) < 4.0:
				hit = i
				break
		if hit < 0:
			out.append(p)
			cnt.append(1)
		else:
			out[hit] = (out[hit] * cnt[hit] + p) / (cnt[hit] + 1)
			cnt[hit] += 1
	return out


## 이번 판에 열 탈출구 하나. 시작점에서 길로 exit_min 미터 넘게 떨어진 곳 가운데 무작위로 고르고,
## 그런 곳이 없으면 가장 먼 곳을 연다.
func _pick_exit(ch: String) -> Vector2:
	var all := exit_spots(ch)
	var far: Array[Vector2] = []
	var best := all[0]
	var bl := -1.0
	for c in all:
		var l := grid.path_len(player.pos, c)
		if l >= float(Game.rules.raid.exit_min):
			far.append(c)
		if l > bl:
			bl = l
			best = c
	return far[randi() % far.size()] if not far.is_empty() else best


func _exit(id: String, c: Vector2) -> void:
	var n := Node3D.new()
	n.position = Vector3(c.x, 0, c.y)
	add_child(n)
	var hex := "ffc53d" if id == "lift" else "7be08a"
	var art := Art.model("props/exit_" + id)
	if art:
		n.add_child(art)
	else:
		Shapes.box(n, Vector3(4.2, 0.06, 4.2), Vector3(0, 0.03, 0), "39424e")
		for s in [-1, 1]:
			Shapes.box(n, Vector3(4.2, 0.1, 0.14), Vector3(0, 0.06, 2.05 * s), hex, 1.4)
			Shapes.box(n, Vector3(0.14, 0.1, 4.2), Vector3(2.05 * s, 0.06, 0), hex, 1.4)
	Shapes.box(n, Vector3(0.12, 5, 0.12), Vector3(0, 2.5, 0), hex, 1.2, 0.35)
	exits.append({"id": id, "p": c, "t": 0.0, "on": false, "d": Game.rules.extract[id], "ping": 0.0})


func spawn(kind: String, p: Vector2) -> Enemy:
	var e := Enemy.new()
	add_child(e)
	e.setup(self, kind, grid.center(grid.open_cell(p)) if kind != "kite" and grid.at(grid.cell(p)) > 0 else p)
	enemies.append(e)
	return e


## AI 레이더 한 명을 들여보낸다. 총은 규칙의 목록에서 고른다.
func spawn_raider(p: Vector2, gun_id := "") -> Raider:
	var r := Raider.new()
	add_child(r)
	r.setup(self, "raider", p)
	var used := enemies.filter(func(e): return e is Raider).map(func(e): return e.callsign)
	var names := Raider.CALLS.filter(func(n): return not n in used)
	# 총을 정해 주지 않으면(실제 판) 등급까지 굴린다. 쓰러뜨리면 그 총이 떨어진다.
	var it := {}
	if gun_id == "":
		gun_id = String(Game.rules.raiders.guns.pick_random())
		it = Inv.roll_gun(loot_rng, Game.rules.drops.raider.grade, gun_id)
	r.arm(gun_id, names.pick_random() if names.size() > 0 else "레이더", it)
	enemies.append(r)
	raider_log["in"] += 1
	return r


## 살아 있고 아직 지도 안에 있는 레이더.
func raiders() -> Array:
	return enemies.filter(func(e): return e is Raider and e.state != Enemy.S.DEAD and not e.gone)


func alive(kind := "") -> int:
	var n := 0
	for e in enemies:
		if e.state != Enemy.S.DEAD and (kind == "" or e.kind == kind):
			n += 1
	return n


# ---------- 프레임 ----------

func _physics_process(dt: float) -> void:
	clock += dt
	if over:
		over_t += dt
		if over_t > 2.2:
			set_physics_process(false)
			finished.emit(_result())
		_fx(dt)
		_camera(dt)
		return
	if hud:
		hud.fill(player.cmd)
	player.tick(dt)
	for e in enemies:
		e.tick(dt)
	_separate()
	_bullets(dt)
	if mode == "raid":
		_raid(dt)
	_visibility(dt)
	_fx(dt)
	_camera(dt)
	for i in range(enemies.size() - 1, -1, -1):
		if enemies[i].state == Enemy.S.DEAD:
			var e := enemies[i]
			enemies.remove_at(i)
			e.queue_free()


func _separate() -> void:
	for i in enemies.size():
		var a := enemies[i]
		if a.kind == "kite" or a.state == Enemy.S.DEAD:
			continue
		for j in range(i + 1, enemies.size()):
			var b := enemies[j]
			if b.kind == "kite" or b.state == Enemy.S.DEAD:
				continue
			var v := b.pos - a.pos
			var m: float = float(a.d.radius) + float(b.d.radius)
			var l := v.length()
			if l < m and l > 0.001:
				var push := v / l * (m - l) * 0.5
				if a.kind != "stake" and a.kind != "sorter":
					a.pos = grid.move(a.pos, a.d.radius, -push)
				if b.kind != "stake" and b.kind != "sorter":
					b.pos = grid.move(b.pos, b.d.radius, push)
		var pv := player.pos - a.pos
		var pm: float = float(a.d.radius) + 0.4
		if pv.length() < pm and pv.length() > 0.001 and player.dash_t <= 0.0:
			player.pos = grid.move(player.pos, 0.45, pv.normalized() * (pm - pv.length()))


func _raid(dt: float) -> void:
	time_left -= dt
	for q in raider_queue.duplicate():
		q.t -= dt
		if q.t <= 0.0:
			raider_queue.erase(q)
			spawn_raider(q.p)
			say("다른 레이더가 선별장에 들어왔다")
	quiet_t += dt
	if quiet_t > float(Game.rules.raid.alarm_quiet):
		alarm = maxf(0.0, alarm - float(Game.rules.raid.alarm_decay) * dt)
	if time_left <= 0.0 and not player.dead:
		say("선별장이 봉쇄됐다")
		player.hurt(99999.0, player.pos)
	var still: bool = not player.fire_held and player.dash_t <= 0.0
	for c in crates:
		if c.open:
			continue
		# 버튼 대신 가까이 서 있으면 열린다. 버튼 하나를 아낀다.
		if still and player.pos.distance_to(c.p) < 1.8:
			c.t += dt / 1.1
			if c.t >= 1.0:
				_open(c)
		else:
			c.t = 0.0
	for x in exits:
		var inside: bool = player.pos.distance_to(x.p) < 2.6
		var need: String = x.d.need
		if not x.on:
			if inside and (need == "" or player.bag[need] > 0):
				x.on = true
				if need != "":
					player.bag[need] -= 1
				say("%s 작동. 버티세요" % x.d.name if x.d.noise > 0 else "%s 여는 중" % x.d.name)
				Sfx.play("siren" if x.d.noise > 0 else "shell", x.p)
				if x.d.noise > 0:
					_wave(Game.rules.raid.lift_wave)
			continue
		if x.id == "drain" and not inside:
			x.t = maxf(0.0, x.t - dt)
			continue
		x.t = minf(1.0, x.t + dt / float(x.d.time))
		x.ping -= dt
		if x.d.noise > 0 and x.ping <= 0.0:
			x.ping = 3.0
			noise(x.p, x.d.noise, true)
			Sfx.play("beep", x.p)
		if x.t >= 1.0 and inside:
			_finish(true, x.d.name)


func _open(c: Dictionary) -> void:
	c.open = true
	c.lid.rotation.x = -0.9
	c.lid.position += Vector3(0, 0.25, -0.35)
	c.lamp.visible = false
	Sfx.play("crate", c.p)
	var got := []
	if c.fuse:
		got = [_mat("fuse", 1), _mat("chip", 2)]
	elif c.rich:
		got = [_mat("scrap", randi_range(4, 6)), _mat("chip", randi_range(2, 3))]
		if randf() < 0.35:
			got.append(_mat("core", 1))
	else:
		got = [_mat("scrap", randi_range(3, 5))]
		if randf() < 0.6:
			got.append(_mat("chip", randi_range(1, 2)))
	if not c.fuse:
		var D: Dictionary = Game.rules.drops["rich" if c.rich else "crate"]
		if loot_rng.randf() < float(D.med):
			got.append({"t": "med", "k": Inv.pick(loot_rng, Game.rules.drops.med_kind), "n": 1})
		if loot_rng.randf() < float(D.gun):
			got.append({"t": "gun", "item": Inv.roll_gun(loot_rng, D.grade)})
	offer(got, c.p)
	var g := player.gun()
	if not g.uses_heat() and g.mags < int(g.d.mags):
		g.mags += 1


## 레이더가 상자를 연다. 내용물은 그 레이더의 가방으로 들어간다.
func raider_open(c: Dictionary, r: Raider) -> void:
	c.open = true
	c.lid.rotation.x = -0.9
	c.lid.position += Vector3(0, 0.25, -0.35)
	c.lamp.visible = false
	if r.shown:
		Sfx.play("crate", c.p)
	if c.get("drop", {}).size() > 0:
		for k in c.drop:
			r.bag[k] = int(r.bag.get(k, 0)) + int(c.drop[k])
		return
	r.bag.scrap += randi_range(4, 6) if c.rich else randi_range(3, 5)
	r.bag.chip += randi_range(2, 3) if c.rich or c.fuse else (randi_range(1, 2) if randf() < 0.6 else 0)
	if c.rich and randf() < 0.35:
		r.bag.core += 1


## 쓰러진 레이더는 모은 것과 든 총을 가방째 떨어뜨린다. 누가 쓰러뜨렸든 먼저 줍는 사람의 것이다.
func _drop_bag(r: Raider) -> void:
	var items := [_mat("scrap", int(r.bag.scrap) + 2), _mat("chip", int(r.bag.chip) + 1)]
	if int(r.bag.core) > 0:
		items.append(_mat("core", int(r.bag.core)))
	if r.medkits > 0:
		items.append({"t": "med", "k": "medkit", "n": r.medkits})
	if r.gun:
		items.append({"t": "gun", "item": r.gun.item})
	drop_pile(r.pos, items, true)


func on_raider_out(r: Raider) -> void:
	raider_log["out"] += 1
	say("%s 가방을 들고 빠져나갔다" % _josa(r.callsign, "이", "가"))


func _give(k: String, n: int, p: Vector2, _row: int) -> void:
	offer([_mat(k, n)], p)


static func _mat(k: String, n: int) -> Dictionary:
	return {"t": "mat", "k": k, "n": n}


## 상자나 기계에서 나온 것. 무거움 단계(가방 100%)까지는 알아서 줍고,
## 더 넣으면 무거워지는 것과 총은 바닥 꾸러미로 남겨 플레이어가 고르게 한다.
func offer(items: Array, p: Vector2) -> void:
	var left := []
	var row := 0
	for e in items:
		if e.t != "gun":
			var n := player.stow(e, float(Game.rules.inventory.auto))
			if n > 0:
				text(p - Vector2(1, 1) * 0.5 * row, "%s +%d" % [Inv.entry_name(e), n], Inv.entry_color(e))
				row += 1
			if int(e.n) <= 0:
				continue
		left.append(e)
	if left.is_empty():
		return
	var q := drop_pile(p, left)
	# 희귀 이상 총은 화면 위 안내로도 알린다.
	if int(q.g) >= 2:
		var best := pile_best(q.items)
		say("%s 떨어졌다" % _josa(Inv.entry_name(best), "이", "가"))
	var heavy := left.any(func(e): return e.t != "gun")
	text(p + Vector2(0.6, -0.6), "가방이 무겁다" if heavy else Inv.entry_name(left[0]), Color("ffc53d") if heavy else Inv.entry_color(left[0]))


## 바닥에 꾸러미를 둔다. 가까이 있는 꾸러미가 있으면 거기에 합친다.
func drop_pile(p: Vector2, items: Array, bag := false) -> Dictionary:
	for q in piles:
		if q.p.distance_to(p) < 1.2 and q.bag == bag:
			q.items.append_array(items)
			_pile_look(q)
			return q
	var n := Node3D.new()
	n.position = Vector3(p.x, 0, p.y)
	add_child(n)
	var tone := "a0566f" if bag else "6b5b45"
	Shapes.box(n, Vector3(0.62, 0.34, 0.48), Vector3(0, 0.17, 0), tone)
	Shapes.box(n, Vector3(0.66, 0.06, 0.12), Vector3(0, 0.36, 0), "ff7ab6" if bag else "ffc53d", 1.4)
	var q := {"p": p, "items": items, "node": n, "bag": bag, "g": -1}
	piles.append(q)
	_pile_look(q)
	return q


## 꾸러미 안에서 가장 눈에 띌 것. 총은 등급이 높은 것, 없으면 회복약, 부품, 재료 순서다.
static func pile_best(items: Array) -> Dictionary:
	var best := {}
	var rank := -1
	for e in items:
		var r: int = {"gun": 10 + Inv.entry_grade(e), "med": 3, "part": 2, "mat": 1}.get(e.t, 0)
		if r > rank:
			rank = r
			best = e
	return best


## 꾸러미 위 표시: 가장 좋은 물건의 그림이 떠 있고, 고급 이상 총이 있으면 등급 색 빛기둥이 선다.
## 빛기둥은 등급이 높을수록 높고 굵어서 멀리서도 무엇이 떨어졌는지 안다.
func _pile_look(q: Dictionary) -> void:
	var best := pile_best(q.items)
	q.g = Inv.entry_grade(best) if not best.is_empty() and best.t == "gun" else -1
	if headless or best.is_empty():
		return
	var n: Node3D = q.node
	var old := n.get_node_or_null("Look")
	if old:
		n.remove_child(old)
		old.queue_free()
	var look := Node3D.new()
	look.name = "Look"
	n.add_child(look)
	var col := Inv.entry_color(best)
	var tex := Inv.entry_icon(best)
	if tex:
		var sp := Sprite3D.new()
		sp.texture = tex
		sp.modulate = col.lightened(0.25)
		sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sp.no_depth_test = true
		sp.shaded = false
		sp.pixel_size = 0.0034 if best.t == "gun" else 0.0042
		sp.position.y = 1.05
		sp.render_priority = 2
		look.add_child(sp)
		var tw := sp.create_tween().set_loops()
		tw.tween_property(sp, "position:y", 1.2, 0.9).set_trans(Tween.TRANS_SINE)
		tw.tween_property(sp, "position:y", 1.05, 0.9).set_trans(Tween.TRANS_SINE)
	if q.g < 1:
		return
	var h: float = 5.0 + 2.0 * int(q.g)
	for k in [[0.34 + 0.06 * q.g, 0.30], [0.1, 0.75]]:
		var m := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = k[0] * 0.6
		cyl.bottom_radius = k[0]
		cyl.height = h
		cyl.radial_segments = 16
		cyl.rings = 1
		cyl.cap_top = false
		cyl.cap_bottom = false
		m.mesh = cyl
		m.material_override = _beam_mat(col, k[1])
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.position.y = h / 2.0
		look.add_child(m)
		if k[1] < 0.5:
			var tw := m.create_tween().set_loops()
			tw.tween_property(m, "scale", Vector3(1.25, 1, 1.25), 0.7).set_trans(Tween.TRANS_SINE)
			tw.tween_property(m, "scale", Vector3.ONE, 0.7).set_trans(Tween.TRANS_SINE)
	var disk := MeshInstance3D.new()
	var dm := CylinderMesh.new()
	dm.top_radius = 0.9 + 0.15 * q.g
	dm.bottom_radius = dm.top_radius
	dm.height = 0.02
	disk.mesh = dm
	var flat := StandardMaterial3D.new()
	flat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	flat.albedo_color = Color(col, 0.35)
	disk.material_override = flat
	disk.position.y = 0.03
	look.add_child(disk)
	var lamp := OmniLight3D.new()
	lamp.light_color = col
	lamp.light_energy = 1.2 + 0.4 * q.g
	lamp.omni_range = 3.5
	lamp.position.y = 0.8
	look.add_child(lamp)


## 위로 갈수록 옅어지는 빛 재질.
static func _beam_mat(col: Color, a: float) -> StandardMaterial3D:
	var gr := Gradient.new()
	gr.set_color(0, Color(col, 0.0))
	gr.set_color(1, Color(col, a))
	var gt := GradientTexture2D.new()
	gt.gradient = gr
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	gt.width = 4
	gt.height = 64
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_texture = gt
	mat.albedo_color = Color.WHITE
	return mat


## 플레이어 곁(2 m 안)의 꾸러미. 없으면 빈 사전.
func near_pile() -> Dictionary:
	var best := {}
	var bd := 2.0
	for q in piles:
		var d := player.pos.distance_to(q.p)
		if d < bd and not q.items.is_empty():
			best = q
			bd = d
	return best


func _tidy(q: Dictionary) -> void:
	q.items = q.items.filter(func(e): return e.t == "gun" or int(e.n) > 0)
	if q.items.is_empty():
		q.node.queue_free()
		piles.erase(q)
	else:
		_pile_look(q)


## 꾸러미의 i번째를 가방에 넣는다. 과적(150%)까지 넣을 수 있다.
func pick_up(q: Dictionary, i: int) -> bool:
	var e: Dictionary = q.items[i]
	var n := player.stow(e, float(Game.rules.inventory.max))
	if n <= 0:
		text(player.pos, "가방에 자리가 없다" if player.slots_used() >= player.slots_max() else "너무 무겁다", Color("ff8a6a"))
		return false
	if e.t == "gun":
		q.items.remove_at(i)
		say("%s 챙겼다" % _josa(Inv.entry_name(e), "을", "를"))
	Sfx.play("click")
	_tidy(q)
	return true


func pick_all(q: Dictionary) -> int:
	var got := 0
	var i := 0
	while i < q.items.size():
		var e: Dictionary = q.items[i]
		var n := player.stow(e, float(Game.rules.inventory.max))
		got += n
		if e.t == "gun" and n > 0:
			q.items.remove_at(i)
			continue
		i += 1
	if got > 0:
		Sfx.play("click")
	else:
		text(player.pos, "너무 무겁다", Color("ff8a6a"))
	_tidy(q)
	return got


## 꾸러미의 총을 손에 든다. 들고 있던 총은 그 자리에 내려놓는다.
func swap_from(q: Dictionary, i: int) -> void:
	var e: Dictionary = q.items[i]
	q.items[i] = {"t": "gun", "item": player.swap_in(e.item)}
	_pile_look(q)
	say("%s 손에 들었다" % _josa(Inv.entry_name(e), "을", "를"))


## 가방에서 꺼내 발밑에 내려놓는다.
func drop_from_bag(t: String, k: String, n: int) -> void:
	var e := player.remove(t, k, n)
	if not e.is_empty():
		drop_pile(player.pos, [e])
		Sfx.play("click")


func drop_spare(j: int) -> void:
	drop_pile(player.pos, [{"t": "gun", "item": player.spare.pop_at(j)}])
	Sfx.play("click")


# ---------- 소음과 경보 ----------

func noise(p: Vector2, r: float, loud: bool, gain := 0.0) -> void:
	if r <= 0.0:
		return
	var heard := false
	for e in enemies:
		if e.hear(p, r, loud):
			heard = true
		elif e.state == Enemy.S.COMBAT:
			heard = true
	if loud and not headless:
		pings.append({"p": p, "r": r, "t": 0.0})
	if mode == "raid" and gain > 0.0:
		quiet_t = 0.0
		if heard:
			raise_alarm(gain, p)


func raise_alarm(v: float, _p: Vector2) -> void:
	if mode != "raid" or over:
		return
	quiet_t = 0.0
	alarm += v
	var steps: Array = Game.rules.raid.alarm_steps
	if alarm_step < steps.size() and alarm >= float(steps[alarm_step]):
		var w: Dictionary = Game.rules.raid.waves[alarm_step]
		alarm_step += 1
		if w.is_empty():
			say("경보 %d단계. 더 시끄러우면 증원이 온다" % alarm_step)
			Sfx.play("siren", player.pos, -8.0)
		else:
			say("경보 %d단계. 증원이 온다" % alarm_step)
			_wave(w)
	# 증원은 단계마다 한 번뿐이다. 끝없이 몰려오면 빠져나갈 틈이 없다.
	alarm = minf(alarm, 100.0)


func _wave(w: Dictionary) -> void:
	var best := spawns[0]
	var bs := -INF
	for s in spawns:
		var dd := s.distance_to(player.pos)
		var score := -absf(dd - 24.0) - (40.0 if grid.los(s, player.pos) else 0.0)
		if score > bs:
			bs = score
			best = s
	Sfx.play("siren", best)
	for k in w:
		for n in int(w[k]):
			spawn(k, best + Vector2.RIGHT.rotated(randf() * TAU) * 1.2).alert(player.pos)


# ---------- 탄환 ----------

func bullet(p: Vector2, dir: Vector2, speed: float, dist: float, hit: Dictionary, mine: bool, col: Color, pierce: int, from: Vector2, look := "", gun_at := Vector2.INF) -> void:
	var m: MeshInstance3D = null
	var l: Dictionary = Fx.LOOK[look if look != "" else ("longpole" if mine else "foe")]
	if not headless:
		m = _quad(l.kind, l.col)
		m.visible = false
	# 붙어 있는 낮은 엄폐 너머로는 쏠 수 있다.
	bullets.append({"p": p, "d": dir, "v": speed, "left": dist, "max": dist, "h": hit, "mine": mine, "m": m, "look": l, "o": p, "off": Vector2.ZERO if gun_at == Vector2.INF else gun_at - p, "pierce": pierce, "from": from, "seen": []})


func _bullets(dt: float) -> void:
	for i in range(bullets.size() - 1, -1, -1):
		var b := bullets[i]
		var go: float = minf(b.v * dt, b.left)
		var n := maxi(1, ceili(go / 0.35))
		var done := false
		for s in n:
			b.p += b.d * go / n
			b.left -= go / n
			var k := grid.at(grid.cell(b.p))
			if k == Grid.WALL or (k == Grid.LOW and b.p.distance_to(b.from) > 2.6):
				_wall_hit(b)
				done = true
				break
			if b.mine:
				for e in enemies:
					if e.state == Enemy.S.DEAD or e in b.seen:
						continue
					if e.pos.distance_to(b.p) < float(e.d.radius) + 0.12:
						_strike(e, b)
						b.seen.append(e)
						if b.pierce <= 0:
							done = true
							break
						b.pierce -= 1
				if done:
					break
			else:
				# 기계의 탄은 플레이어와 레이더를, 레이더의 탄은 쏜 사람 말고 모두를 맞힌다.
				var src = b.h.get("src")
				# 쏜 기계가 이미 사라졌으면 기계의 탄으로 본다.
				var by_raider: bool = src != null and is_instance_valid(src) and src is Raider
				if not player.dead and not player.guarded() and player.pos.distance_to(b.p) < 0.5:
					var dmg: float = b.h.dmg
					if b.h.has("bio"):
						dmg *= float(b.h.bio) * falloff(b.left, b.max)
					player.hurt(dmg, b.from, b.h.get("by", ""))
					done = true
					break
				for e in enemies:
					if e == src or e.state == Enemy.S.DEAD or e in b.seen:
						continue
					var human := e is Raider
					if not human and not by_raider:
						continue
					if e.pos.distance_to(b.p) < float(e.d.radius) + 0.12:
						if human:
							e.take(b.h, b.d, falloff(b.left, b.max) if b.h.has("bio") else 1.0)
						else:
							_strike(e, b)
						b.seen.append(e)
						if b.pierce <= 0:
							done = true
							break
						b.pierce -= 1
				if done:
					break
		if b.m:
			_place(b)
		if done or b.left <= 0.001:
			if b.m:
				debris.append({"m": b.m, "v": Vector3.ZERO, "t": b.look.stay, "g": 0.0, "spin": 0.0, "fade": b.look.stay})
			bullets.remove_at(i)


## 총구에서 나온 빛줄기가 4 m 안에 실제 탄 궤도로 모인다. 판정은 b.p만 쓴다.
func _place(b: Dictionary) -> void:
	var gone: float = b.max - b.left
	var head := _trace(b, gone)
	var tail := _trace(b, maxf(0.0, gone - float(b.look.len)))
	var l := maxf(head.distance_to(tail), 0.05)
	var m: MeshInstance3D = b.m
	m.visible = gone > 0.05
	_lay(m, (head + tail) * 0.5, head - tail, b.look.w, l, 1.05)


func _trace(b: Dictionary, s: float) -> Vector2:
	return b.o + b.d * s + b.off * maxf(0.0, 1.0 - s / 4.0)


func _wall_hit(b: Dictionary) -> void:
	if headless:
		return
	var p: Vector2 = b.p - b.d * 0.25
	star(p, b.look.col, 0.55 if b.mine else 0.45)
	puff(p, -b.d * 0.7, "9a9488", 0.45)
	spark(p, Color("ffd9a0"), 2, 1.05, -b.d)


## 탄이 실제로 닿는가. 쏘는 쪽에 붙은 낮은 엄폐는 넘기고, 나머지 낮은 엄폐에는 막힌다.
func shot_clear(from: Vector2, to: Vector2) -> bool:
	var l := from.distance_to(to)
	var dir := from.direction_to(to)
	var t := 0.0
	while t < l:
		var k := grid.at(grid.cell(from + dir * t))
		if k == Grid.WALL or (k == Grid.LOW and t > 2.6):
			return false
		t += 0.35
	return true


## 사거리 절반부터 피해가 줄어 최대 사거리에서 절반이 된다.
func falloff(left: float, dist: float) -> float:
	var R: Dictionary = Game.rules.raid
	var t := 1.0 - left / dist
	return lerpf(1.0, R.falloff_end, clampf((t - float(R.falloff_start)) / (1.0 - float(R.falloff_start)), 0.0, 1.0))


func _strike(e: Enemy, b: Dictionary) -> void:
	var power := falloff(b.left, b.max)
	var q := e.part_hit(b.p, b.d, b.from, b.h.get("part", ""), b.h.get("loose", false)) if e.parts.size() > 0 else {}
	var zone := e.take(b.h, b.d, power) if q.is_empty() else e.take_part(q, b.h, b.d, power)
	if b.mine and log_hits.has(zone):
		log_hits[zone] += 1
	var hue: String = {"core": "5fe3d0", "part": "ffc53d", "plate": "f3ead2"}.get(zone, "ff9a3d")
	star(b.p, hue, 1.25 if zone in ["core", "part"] else 0.75)
	if zone == "core":
		pulse(b.p, hue, 1.1)
	# 장갑에 맞으면 불똥이 쏜 쪽으로 튕겨 나온다. 막혔다는 뜻이다.
	spark(b.p, Color(hue), 5 if zone in ["core", "plate"] else 3, 1.05, -b.d if zone == "plate" else b.d)
	Sfx.play({"core": "hit_core", "part": "hit_core", "plate": "hit_plate", "body": "hit_body"}.get(zone, "hit_body"), b.p)
	var chain: int = b.h.get("chain", 0)
	if chain > 0:
		var src := e
		var used := [e]
		for c in chain:
			var best: Enemy = null
			var bd := 4.5
			for o in enemies:
				if o.state != Enemy.S.DEAD and not o in used and o.pos.distance_to(src.pos) < bd:
					bd = o.pos.distance_to(src.pos)
					best = o
			if best == null:
				break
			arc(src.pos, best.pos)
			var h: Dictionary = b.h.duplicate()
			h.chain = 0
			best.take(h, src.pos.direction_to(best.pos), 0.6)
			used.append(best)
			src = best


func boom(p: Vector2, r: float, dmg: float, who: Enemy, foes := true) -> void:
	Sfx.play("boom", p)
	ring(p, r, "ff9a3d")
	spark(p, Color("ffb04d"), 16)
	kick(Vector2.RIGHT.rotated(randf() * TAU), 0.7)
	noise(p, 16.0, true)
	if player.pos.distance_to(p) < r + 0.3 and grid.los(p, player.pos):
		player.hurt(dmg * lerpf(1.0, 0.5, player.pos.distance_to(p) / r), p, who.kind)
	for e in enemies.duplicate():
		# 스스로 뛰어든 폭발은 이웃 기계를 터뜨리지 않는다. 사람은 언제나 다친다.
		if not foes and not (e is Raider):
			continue
		if e != who and e.state != Enemy.S.DEAD and e.pos.distance_to(p) < r + float(e.d.radius):
			e.take({"dmg": 45.0, "core": 1.0, "plate": 60.0, "ap": 3.0, "impact": 40.0, "src": who}, p.direction_to(e.pos))


## 조준 보정. 화면에 보이는 적 가운데 스틱 방향과 가장 가까운 적을 고른다.
func assist(from: Vector2, dir: Vector2, g: Dictionary) -> Enemy:
	var best: Enemy = null
	var bs := INF
	var lim := deg_to_rad(float(g.assist))
	for e in enemies:
		if e.state == Enemy.S.DEAD or not e.shown:
			continue
		var v := e.pos - from
		var l := v.length()
		if l > float(g.range) * 1.05:
			continue
		var a := absf(dir.angle_to(v))
		if a > lim + atan2(float(e.d.radius), l):
			continue
		var score := a / lim + l / float(g.range) * 0.6 - (0.5 if e.venting() else 0.0)
		if score < bs:
			bs = score
			best = e
	return best


## 에임이 올라간 부위를 고른다.
## 마우스는 커서가 부위 위에 있어야 하고, 스틱은 방향이 가장 가까운 부위를 고른다.
func pick_part(from: Vector2, dir: Vector2, g: Dictionary, cursor: Variant, foe: Enemy, now: String) -> Dictionary:
	var best := {}
	var bs := INF
	for e in enemies:
		if e.parts.is_empty() or e.state == Enemy.S.DEAD or not e.shown:
			continue
		if from.distance_to(e.pos) > float(g.range) * 1.05 or (cursor == null and e != foe):
			continue
		for q in e.parts:
			if not e.part_open(q, from):
				continue
			var s := 0.0
			if cursor != null:
				var at := cam.unproject_position(e.part_pos3(q))
				var edge := cam.unproject_position(e.part_pos3(q) + cam.global_basis.x * float(q.r))
				s = at.distance_to(cursor) / maxf(26.0, at.distance_to(edge))
				if s > 1.0:
					continue
			else:
				s = absf(dir.angle_to(e.part_pos(q) - from))
				# 손끝이 조금 흔들려도 잡은 부위를 놓치지 않는다.
				if q.id == now:
					s -= 0.035
			if s < bs:
				bs = s
				best = {"e": e, "q": q}
	return best


# ---------- 시야와 카메라 ----------

func _visibility(dt: float) -> void:
	var sight: float = Game.rules.player.sight
	var view := get_viewport().get_visible_rect().size
	for e in enemies:
		var see := e.pos.distance_to(player.pos) < sight and grid.los(player.pos, e.pos)
		e.hidden_t = 0.0 if see else e.hidden_t + dt
		e.shown = e.hidden_t < 0.35 or mode == "range"
		e.visible = e.shown
		if e.beam and not e.shown:
			e.beam.visible = false
		var on := e.shown
		if on and not headless:
			var sp := cam.unproject_position(e.position)
			on = Rect2(Vector2.ZERO, view).grow(-20).has_point(sp)
		elif headless:
			on = e.shown and e.pos.distance_to(player.pos) < 15.0
		e.off_t = e.off_t + dt if on else 0.0
	if headless:
		return
	shade_t -= dt
	if shade_t <= 0.0:
		shade_t = 0.033
		_shade()


func _shade() -> void:
	var im: ImmediateMesh = shade.mesh
	im.clear_surfaces()
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	const N := 180
	const FAR := 46.0
	var pa := Vector3.ZERO
	var pb := Vector3.ZERO
	for i in N + 1:
		var dir := Vector2.RIGHT.rotated(TAU * i / N)
		var l := grid.ray(player.pos, dir, 30.0) + 0.1
		var a := player.pos + dir * l
		var b := player.pos + dir * FAR
		var va := Vector3(a.x, 0.05, a.y)
		var vb := Vector3(b.x, 0.05, b.y)
		if i > 0:
			for v in [pa, pb, va, va, pb, vb]:
				im.surface_add_vertex(v)
		pa = va
		pb = vb
	im.surface_end()


func _camera(dt: float) -> void:
	var look := 2.2 + float(player.gun().d.range) * 0.09
	var ahead := player.aim * look if player.cmd.aim.length() > 0.1 else player.vel * 0.3
	cam_at = cam_at.lerp(player.pos + ahead, minf(1.0, dt * 5.0))
	shake = shake.lerp(Vector2.ZERO, minf(1.0, dt * 12.0))
	var t := Vector3(cam_at.x + shake.x, 0.6, cam_at.y + shake.y)
	var back := Vector3(sin(CAM_YAW), 0, cos(CAM_YAW))
	cam.position = t + back * 17.0 + Vector3(0, 21.5, 0)
	cam.look_at(t)


## 화면 방향(위쪽이 -y)을 지도 방향으로 바꾼다.
static func screen_to_map(v: Vector2) -> Vector2:
	return v.rotated(-CAM_YAW)


func mouse_aim(sp: Vector2) -> Vector2:
	var o := cam.project_ray_origin(sp)
	var n := cam.project_ray_normal(sp)
	var t := (1.0 - o.y) / n.y
	var hit := o + n * t
	return Vector2(hit.x, hit.z) - player.pos


# ---------- 효과 ----------

func text(p: Vector2, s: String, c: Color, size := 22) -> void:
	texts.append({"p": p, "s": s, "c": c, "t": 0.0, "size": size, "o": randf_range(-14, 14)})


func damage_text(e: Enemy, v: float, zone: String, at := Vector2.INF) -> void:
	dmg_log.append(Vector2(clock, v))
	if headless:
		return
	var c := {"core": Color("5fe3d0"), "plate": Color("a8b0b3"), "part": Color("ffc53d")}.get(zone, Color.WHITE) as Color
	for t in texts:
		if t.get("e") == e and t.t < 0.16 and t.z == zone:
			t.v += v
			t.s = str(roundi(t.v))
			t.t = 0.0
			return
	texts.append({"p": e.pos if at == Vector2.INF else at, "s": str(maxi(1, roundi(v))), "c": c, "t": 0.0, "size": 27 if zone in ["core", "part"] else 20, "o": randf_range(-18, 18), "e": e, "v": v, "z": zone})


## 받침이 있으면 a, 없으면 b를 붙인다 (예: 삵이, 여우가).
static func _josa(w: String, a: String, b: String) -> String:
	if w.is_empty():
		return w
	var c := w.unicode_at(w.length() - 1)
	if c >= 0xAC00 and c <= 0xD7A3 and (c - 0xAC00) % 28 != 0:
		return w + a
	return w + b


func say(s: String) -> void:
	toast = s
	toast_t = 3.2


func kick(dir: Vector2, v: float) -> void:
	shake -= dir * v * 0.35


## 불똥. toward를 주면 그쪽으로 몰려 튄다.
func spark(p: Vector2, c: Color, n: int, y := 1.05, toward := Vector2.ZERO) -> void:
	if headless:
		return
	for i in n:
		var m := _node(Fx.sliver(), Shapes.mat(c.to_html(false), 1.3))
		m.position = Vector3(p.x, y, p.y)
		m.scale = Vector3.ONE * randf_range(0.7, 1.3)
		var a := randf() * TAU if toward == Vector2.ZERO else toward.angle() + randf_range(-0.9, 0.9)
		var v := randf_range(2.0, 5.5) if toward == Vector2.ZERO else randf_range(4.0, 9.0)
		debris.append({"m": m, "v": Vector3(cos(a) * v, randf_range(1, 5), sin(a) * v), "t": randf_range(0.14, 0.32), "g": 14.0, "spin": 0.0, "dart": true})


## 다 쓴 조각을 모아 두었다가 다시 쓴다. 연사할 때 노드를 새로 만들지 않는다.
func _node(mesh: Mesh, mt: Material) -> MeshInstance3D:
	var m: MeshInstance3D
	if idle.is_empty():
		m = MeshInstance3D.new()
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.set_meta("pool", true)
		add_child(m)
	else:
		m = idle.pop_back()
		m.transform = Transform3D.IDENTITY
		m.visible = true
	m.mesh = mesh
	m.material_override = mt
	return m


func _quad(kind: int, hex: String) -> MeshInstance3D:
	var m := _node(Fx.quad(), Fx.mat(kind, hex))
	m.set_instance_shader_parameter("fade", 1.0)
	m.set_instance_shader_parameter("seed", randf() * 10.0)
	return m


func _lay(m: MeshInstance3D, at: Vector2, dir: Vector2, w: float, l: float, y: float) -> void:
	m.position = Vector3(at.x, y, at.y)
	m.rotation = Vector3(0, atan2(-dir.x, -dir.y), 0)
	m.scale = Vector3(w, 1, l)
	m.set_instance_shader_parameter("len", l)


func star(p: Vector2, hex: String, s: float) -> void:
	if headless:
		return
	var m := _quad(Fx.STAR, hex)
	_lay(m, p, Vector2.RIGHT.rotated(randf() * TAU), s, s, 1.25)
	debris.append({"m": m, "v": Vector3.ZERO, "t": 0.09, "g": 0.0, "spin": 0.0, "fade": 0.09})


func pulse(p: Vector2, hex: String, s: float) -> void:
	if headless:
		return
	var m := _quad(Fx.RING, hex)
	_lay(m, p, Vector2.UP, 0.1, 0.1, 1.2)
	debris.append({"m": m, "v": Vector3.ZERO, "t": 0.18, "g": 0.0, "spin": 0.0, "fade": 0.18, "to": s, "life": 0.18})


func puff(p: Vector2, v: Vector2, hex: String, s: float) -> void:
	if headless:
		return
	var m := _quad(Fx.PUFF, hex)
	_lay(m, p, Vector2.RIGHT.rotated(randf() * TAU), s, s, 1.1)
	debris.append({"m": m, "v": Vector3(v.x, 0.7, v.y), "t": 0.4, "g": 0.0, "spin": 0.0, "fade": 0.4, "grow": s * 2.6})


func steam(p: Vector2, y: float) -> void:
	if headless:
		return
	var m := _quad(Fx.PUFF, "bff5ec")
	_lay(m, p + Vector2(randf_range(-0.3, 0.3), randf_range(-0.3, 0.3)), Vector2.RIGHT.rotated(randf() * TAU), 0.7, 0.7, y)
	debris.append({"m": m, "v": Vector3(0, 1.9, 0), "t": 0.6, "g": -1.0, "spin": 0.0, "fade": 0.6, "grow": 2.0})


func muzzle(p: Vector2, dir: Vector2, look: String) -> void:
	if headless:
		return
	var l: Dictionary = Fx.LOOK[look]
	var k := randf_range(0.85, 1.2)
	var m := _quad(Fx.STAR if l.kind == Fx.BOLT else Fx.FLASH, l.col)
	_lay(m, p + dir * float(l.flash[1]) * k * (0.0 if l.kind == Fx.BOLT else 0.46), dir, float(l.flash[0]) * k, float(l.flash[1]) * k, 1.1)
	debris.append({"m": m, "v": Vector3.ZERO, "t": 0.06, "g": 0.0, "spin": 0.0, "fade": 0.06})
	for i in int(l.smoke):
		puff(p + dir * (0.2 + 0.3 * i), dir * randf_range(0.6, 1.6), "a8a49a", 0.28 + 0.1 * int(l.smoke))
	if l.kind == Fx.BEAM:
		pulse(p + dir * 0.4, l.col, 1.5)
	if float(l.light) > 0.0:
		if glow == null:
			glow = OmniLight3D.new()
			glow.omni_range = 5.0
			add_child(glow)
		glow.light_color = Color(l.col)
		glow.light_energy = l.light
		glow.position = Vector3(p.x + dir.x * 0.4, 1.5, p.y + dir.y * 0.4)


func ring(p: Vector2, r: float, hex: String) -> void:
	if headless:
		return
	var m := Shapes.disc(self, 1.0, hex, 0.45)
	m.position = Vector3(p.x, 0.12, p.y)
	debris.append({"m": m, "v": Vector3.ZERO, "t": 0.28, "g": 0.0, "spin": 0.0, "to": r, "life": 0.28})


func arc(a: Vector2, b: Vector2) -> void:
	if headless:
		return
	var m := _quad(Fx.BOLT, Fx.LOOK.spark.col)
	_lay(m, (a + b) * 0.5, b - a, 1.1, a.distance_to(b), 1.2)
	debris.append({"m": m, "v": Vector3.ZERO, "t": 0.12, "g": 0.0, "spin": 0.0, "fade": 0.12})


func plate_break(e: Enemy, dir: Vector2) -> void:
	Sfx.play("break", e.pos)
	text(e.pos, "장갑 파괴", Color("ffe3a3"), 24)
	if headless:
		return
	for i in 5:
		var m := Shapes.box(self, Vector3(0.5, 0.06, 0.4), Vector3(e.pos.x, 1.1, e.pos.y), "ddd6c4")
		var v := dir.rotated(randf_range(-1.4, 1.4)) * randf_range(2, 6)
		debris.append({"m": m, "v": Vector3(v.x, randf_range(3, 6), v.y), "t": 0.9, "g": 14.0, "spin": randf_range(-12, 12)})


func part_break(e: Enemy, q: Dictionary) -> void:
	var p := e.part_pos(q)
	Sfx.play("break", p)
	Sfx.play("boom", p, -8.0)
	kick(Vector2.RIGHT.rotated(randf() * TAU), 1.0)
	text(p, q.name + " 파괴", Color("ffc53d"), 26)
	spark(p, Color("ffb04d"), 14, float(q.at[1]))
	if mode == "raid":
		_give("scrap", 4, p, 1)
		_give("chip", 1, p, 2)
	if headless:
		return
	for i in 6:
		var m := Shapes.box(self, Vector3(0.4, 0.2, 0.35), Vector3(p.x, float(q.at[1]), p.y), ["7f8784", "ddd6c4", "34393b"][i % 3])
		var v := e.pos.direction_to(p).rotated(randf_range(-1.2, 1.2)) * randf_range(2, 6)
		debris.append({"m": m, "v": Vector3(v.x, randf_range(3, 7), v.y), "t": 1.0, "g": 14.0, "spin": randf_range(-12, 12)})


func _fx(dt: float) -> void:
	toast_t -= dt
	if glow:
		glow.light_energy = move_toward(glow.light_energy, 0.0, dt * 45.0)
		glow.visible = glow.light_energy > 0.01
	for i in range(debris.size() - 1, -1, -1):
		var q := debris[i]
		q.t -= dt
		q.v.y -= q.g * dt
		q.m.position += q.v * dt
		if q.m.position.y < 0.06 and q.g > 0:
			q.m.position.y = 0.06
			q.v = Vector3(q.v.x * 0.5, -q.v.y * 0.3, q.v.z * 0.5)
		if q.spin != 0.0:
			q.m.rotation += Vector3(q.spin, q.spin * 0.7, 0) * dt
		if q.has("dart") and q.v.length() > 0.1:
			var s: Vector3 = q.m.scale
			q.m.basis = Basis.looking_at(q.v, Vector3.RIGHT if absf(q.v.normalized().y) > 0.95 else Vector3.UP).scaled_local(s)
		if q.has("fade"):
			q.m.set_instance_shader_parameter("fade", clampf(q.t / maxf(q.fade, 0.001), 0.0, 1.0))
		if q.has("grow"):
			q.m.scale += Vector3.ONE * q.grow * dt
		if q.has("to"):
			var s: float = q.to * sqrt(clampf(1.0 - q.t / q.life, 0.05, 1.0))
			q.m.scale = Vector3(s, 1, s)
		if q.t <= 0.0:
			if q.m.has_meta("pool"):
				q.m.visible = false
				idle.append(q.m)
			else:
				q.m.queue_free()
			debris.remove_at(i)
	for i in range(texts.size() - 1, -1, -1):
		texts[i].t += dt
		if texts[i].t > 0.9:
			texts.remove_at(i)
	for i in range(pings.size() - 1, -1, -1):
		pings[i].t += dt
		if pings[i].t > 0.5:
			pings.remove_at(i)


# ---------- 사건 ----------

func on_enemy_dead(e: Enemy, quiet: bool) -> void:
	if e is Raider:
		if e.by_player:
			kills["raider"] = int(kills.get("raider", 0)) + 1
			raider_log["down"] += 1
			say("%s 쓰러뜨렸다. 가방을 챙기세요" % _josa(e.callsign, "을", "를"))
		else:
			raider_log["lost"] += 1
			if e.shown:
				say("%s 기계에게 당했다" % _josa(e.callsign, "이", "가"))
		Sfx.play("die", e.pos)
		if mode == "raid":
			_drop_bag(e)
		return
	kills[e.kind] = int(kills.get(e.kind, 0)) + 1
	if not quiet:
		Sfx.play("die", e.pos)
	spark(e.pos, Color("ff9a3d"), 10)
	if mode != "raid":
		return
	var n := int(e.d.loot)
	var got := []
	if e.kind == "sorter":
		got = [_mat("core", 2), _mat("chip", 6)]
	elif e.kind == "bulwark":
		got = [_mat("core", 1)]
	elif n >= 3 and randf() < 0.45:
		got = [_mat("chip", 1)]
	got.push_front(_mat("scrap", maxi(1, n - randi_range(0, 1))))
	# 해체한 기계의 부품. 무게가 있어 거점 꾸미기 재료와 가방 사이에서 고르게 한다.
	if Game.rules.parts.has(e.kind):
		got.append({"t": "part", "k": e.kind, "n": 1})
	if e.kind == "sorter":
		got.append({"t": "gun", "item": Inv.roll_gun(loot_rng, Game.rules.drops.boss.grade)})
	offer(got, e.pos)


func on_player_hurt(dmg: float, by: String) -> void:
	hurt_log[by] = float(hurt_log.get(by, 0.0)) + dmg
	kick(Vector2.RIGHT.rotated(randf() * TAU), 0.5)


func on_player_dead() -> void:
	if mode == "range":
		return
	_finish(false, "")


func _finish(ok: bool, way: String) -> void:
	if over:
		return
	over = true
	set_meta("ok", ok)
	set_meta("way", way)
	say("탈출 성공" if ok else "작동 정지")
	Sfx.play("win" if ok else "lose")


func _result() -> Dictionary:
	var arms := []
	for g in player.guns:
		if not g.item.get("free", false):
			arms.append(g.item)
	for it in player.spare:
		if not it.get("free", false):
			arms.append(it)
	return {"ok": get_meta("ok", false), "way": get_meta("way", ""), "bag": player.bag.duplicate(), "kills": kills, "arms": arms,
		"meds": player.meds.duplicate(), "issued": player.issued, "parts": player.parts.duplicate(), "loadout": player.guns.map(func(g): return g.item), "time": float(Game.rules.raid.time) - time_left, "hits": log_hits, "alarm": alarm_step, "hp": player.hp, "hurt": hurt_log, "raiders": raider_log}
