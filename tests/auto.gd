extends Node
## 실행: godot --headless --path . -- --test | --ttk | --bot [판수]
##       godot --path . -- --shots [폴더]

const DT := 1.0 / 60.0
var main: Node
var job := ""
var args: PackedStringArray
var fails := 0
var checks := 0


func _ready() -> void:
	seed(7)
	# 플레이어의 저장 기록과 상관없이 같은 조건에서 검사한다. 저장 파일에는 쓰지 않는다.
	Game.save.merge({"scrap": 10, "chip": 0, "core": 0, "bench": 0, "armory": 0, "garden": 0, "store": 0, "loadout": ["longpole", "sparrow"], "raids": 0, "escapes": 0, "layout": Housing.repair([]), "stash": {}, "parts": {}}, true)
	await get_tree().process_frame
	match job:
		"test": _test()
		"ttk": _ttk()
		"bot": await _bot(int(args[1]) if args.size() > 1 else 10)
		"pace": await _pace(int(args[1]) if args.size() > 1 else 12)
		"touch": await _touch()
		"shots": await _shots(args[1] if args.size() > 1 else "user://")
		"models": await _models(args[1] if args.size() > 1 else "user://")
	get_tree().quit(1 if fails > 0 else 0)


func ok(c: bool, what: String) -> void:
	checks += 1
	if not c:
		fails += 1
		print("  실패: ", what)


func near(a: float, b: float, e := 0.01) -> bool:
	return absf(a - b) <= e


func run(w: World, sec: float) -> void:
	for i in int(sec / DT):
		w._physics_process(DT)


func fresh(mode: String) -> World:
	var w: World = main.start(mode)
	w.set_physics_process(false)
	return w


func _test() -> void:
	var w := fresh("raid")
	var g := w.grid
	ok(g.w == 50 and g.h == 34, "지도 크기 %dx%d" % [g.w, g.h])
	ok(g.find("P").size() == 1 and g.find("X").size() == 1 and g.find("F").size() == 1, "시작, 보스, 퓨즈는 하나씩")
	for c in w.crates:
		ok(g.path_len(w.player.pos, c.p) < INF, "상자까지 길 없음 %s" % g.cell(c.p))
	for x in w.exits:
		ok(g.path_len(w.player.pos, x.p) < INF, "탈출구까지 길 없음 " + x.id)
	for e in w.enemies:
		ok(g.path_len(w.player.pos, e.pos) < INF, "적까지 길 없음 %s %s" % [e.kind, g.cell(e.pos)])
		ok(g.at(g.cell(e.pos)) == 0, "벽 속의 적 " + e.kind)
		ok(e.pos.distance_to(w.player.pos) > 12.0 or not g.los(e.pos, w.player.pos), "시작하자마자 보이는 적 " + e.kind)
	print("지도: 상자 %d, 적 %d" % [w.crates.size(), w.enemies.size()])

	# 벽은 뚫리지 않는다
	var p := w.player.pos
	for i in 400:
		p = g.move(p, 0.45, Vector2.RIGHT.rotated(randf() * TAU) * randf_range(0, 3))
		if g.at(g.cell(p)) != 0:
			ok(false, "벽 관통")
			break

	# 총기
	for id in Game.GUN_ORDER:
		var gun := Gun.new(id)
		var n := 0
		for i in int(12.0 / DT):
			var held := true
			if gun.d.trigger == "release" and gun.charge >= 1.0:
				held = false
			if gun.tick(held, DT):
				n += 1
		ok(n > 0, id + " 발사 안 됨")
		var cap: float = float(gun.d.rps) * 12.0 + 1
		ok(n <= cap, id + " 연사 초과")
		if not gun.uses_heat():
			ok(n > int(gun.d.mag) or id == "sparrow", id + " 재장전 안 됨")

	# 판정 부위와 피해
	w = fresh("range")
	var e := w.spawn("sentry", Vector2(26, 11))
	e.ai = false
	e.face = Vector2(0, 1)
	ok(e.zone_of(Vector2(0, -1)) == "plate", "정면은 장갑판")
	ok(e.zone_of(Vector2(0, 1)) == "core", "등 뒤는 코어")
	ok(e.zone_of(Vector2(1, 0)) == "body", "옆은 몸체")
	e.vent_t = 1.0
	ok(e.zone_of(Vector2(0, -1)) == "core", "배기 중에는 정면도 코어")
	e.vent_t = 0.0
	var hp := e.hp
	e.take({"dmg": 10.0, "core": 2.0}, Vector2(0, 1))
	ok(near(hp - e.hp, 20.0), "코어 배율")
	hp = e.hp
	e.take({"dmg": 10.0, "plate": 5.0, "ap": 0.0}, Vector2(0, -1))
	ok(near(hp - e.hp, 10.0 * 2.0 / 7.0), "장갑 감쇠")
	ok(near(e.plate, 29.0), "장갑판 내구도")
	ok(near(w.falloff(10, 10), 1.0) and near(w.falloff(5, 10), 1.0) and near(w.falloff(0, 10), 0.5), "거리 감쇠")

	# 엄폐: 붙어 있으면 넘겨 쏘고, 멀면 막힌다
	var low := Vector2.ZERO
	for y in w.grid.h:
		for x in w.grid.w:
			if w.grid.at(Vector2i(x, y)) == Grid.LOW and low == Vector2.ZERO:
				low = w.grid.center(Vector2i(x, y))
	for near_cover in [true, false]:
		w.bullets.clear()
		var from := low + Vector2(-1.6 if near_cover else -5.0, 0)
		w.bullet(from, Vector2.RIGHT, 40, 8, {"dmg": 1.0}, true, Color.WHITE, 0, from)
		for i in 8:
			w._bullets(DT)
		ok(w.bullets.is_empty() != near_cover, "낮은 엄폐 규칙 " + str(near_cover))

	# 소리: 들리는 거리 안에서만 반응
	for spec in [[6.0, true], [40.0, false]]:
		w = fresh("range")
		var s := w.spawn("sentry", Vector2(26, 7))
		s.state = Enemy.S.PATROL
		ok(s.hear(s.pos + Vector2(spec[0], 0), 12.0, true) == spec[1], "소음 감지 %s" % spec[0])

	# 적별 공격 주기가 끝까지 도는지, 배기가 실제로 열리는지
	for k in Game.FOE_ORDER:
		w = fresh("range")
		w.player.god = false
		w.player.hp_max = 1e6
		w.player.hp = 1e6
		var f := w.spawn(k, Vector2(27, 11))
		f.alert(w.player.pos)
		var acts := {}
		var vents := 0
		for i in int(25.0 / DT):
			w._physics_process(DT)
			if not is_instance_valid(f) or f.state == Enemy.S.DEAD:
				break
			acts[f.act] = true
			if f.venting():
				vents += 1
		var need: Dictionary = {"tick": ["arm", "leap"], "sentry": ["windup", "burst", "vent"], "bulwark": ["windup", "charge"], "kite": ["flee"], "stake": ["windup", "vent"], "mender": [], "sorter": ["wait", "vent"]}
		for a in need[k]:
			ok(acts.has(a), "%s 행동 없음: %s %s" % [k, a, acts.keys()])
		if float(Game.foes[k].vent) > 0:
			ok(vents > 0, k + " 배기 없음")
		if k != "kite" and k != "mender":
			ok(w.player.hp < 1e6, k + " 피해를 못 줌")
		print("  %s: 피해 %.0f / 25초, 배기 %.0f%%" % [Game.foes[k].name, 1e6 - w.player.hp, vents / (25.0 / DT) * 100])

	# 말뚝포: 한 방향으로만 달리면 맞고, 조준이 고정된 뒤 방향을 바꾸면 피한다
	for turn in [false, true]:
		w = fresh("range")
		w.player.god = false
		w.player.hp_max = 1e6
		w.player.hp = 1e6
		w.player.pos = Vector2(12, 20)
		var f := w.spawn("stake", Vector2(26, 9))
		f.alert(w.player.pos)
		var dir := 1.0
		for i in int(6.0 / DT):
			if turn and f.act == "windup" and f.act_t < float(f.d.aim_lock) - 0.1:
				dir = -1.0
			w.player.cmd.move = Vector2(dir, 0)
			w._physics_process(DT)
			if f.act == "vent":
				break
		run(w, 0.5)
		ok((w.player.hp < 1e6) != turn, "말뚝포 예측 조준 %s" % turn)

	# 수리공이 식혀 주면 배기가 일찍 끝나고, 감전되면 수리를 멈춘다
	var open := []
	for m in [0, 1, 2]:
		w = fresh("range")
		var f := w.spawn("sentry", Vector2(26, 9))
		f.state = Enemy.S.COMBAT
		f._vent()
		if m > 0:
			w.spawn("mender", Vector2(26, 7)).state = Enemy.S.COMBAT
		var t := 0.0
		while f.venting() and t < 3.0:
			if m == 2:
				w.enemies[1].shock_t = 1.0
			w._physics_process(DT)
			t += DT
		open.append(t)
	ok(near(open[0], 1.7, 0.05) and open[1] < 0.8 and near(open[2], 1.7, 0.05), "수리공 냉각 %s" % [open])

	_test_parts()

	# 동시 사격 제한
	w = fresh("range")
	w.player.hp = 1e6
	for i in 6:
		w.spawn("sentry", Vector2(16 + i * 4, 8)).alert(w.player.pos)
	var top := 0
	for i in int(12.0 / DT):
		w._physics_process(DT)
		top = maxi(top, w.tokens)
		var real := 0
		for x in w.enemies:
			if x.token:
				real += 1
		if real != w.tokens:
			ok(false, "사격권 수 불일치 %d/%d" % [real, w.tokens])
			break
	ok(top <= 2 and top > 0, "동시 사격 %d" % top)

	# 탈출
	for id in [0, 1]:
		w = fresh("raid")
		w.player.god = true
		w.player.bag.fuse = 1
		for x in w.enemies:
			x.ai = false
		w.player.pos = w.exits[id].p
		run(w, 18.0)
		ok(w.over and w.get_meta("ok", false), "탈출 안 됨 " + w.exits[id].id)
	w = fresh("raid")
	w.player.pos = w.exits[1].p
	w.player.god = true
	run(w, 6.0)
	ok(not w.over, "퓨즈 없이 배수로가 열림")

	# 거점
	Game.save.scrap = 999
	Game.save.chip = 99
	Game.save.core = 9
	for f in Game.rules.facilities:
		for i in int(Game.rules.facilities[f].max):
			ok(Game.build(f), f + " 건설")
		ok(not Game.build(f), f + " 한도 초과 건설")
	for id in Game.GUN_ORDER:
		ok(Game.unlocked(id), id + " 해금")
	_test_housing()
	print("검사 %d개, 실패 %d개" % [checks, fails])


## 거점 격자: 칸 검사, 붙였을 때의 효과, 재료와 부품, 저장 복구.
func _test_housing() -> void:
	var s: Dictionary = Game.save
	s.merge({"scrap": 200, "chip": 30, "core": 5, "bench": 0, "armory": 0, "garden": 0, "store": 0, "stash": {}, "parts": {}, "layout": Housing.repair([])}, true)
	var lay: Array = s.layout
	ok(lay.size() == 4, "시작 배치는 시설 넷 %d" % lay.size())
	for p in lay:
		ok(Housing.fits(p, lay.filter(func(q): return q != p)), "시작 배치 겹침 " + p.id)
	ok(not Housing.fits({"id": "sandbag", "x": 5, "y": 5, "r": 0}, lay), "난로 위에는 못 놓음")
	ok(not Housing.fits({"id": "sandbag", "x": 12, "y": 0, "r": 0}, lay), "격자 밖에는 못 놓음")
	ok(not Housing.fits({"id": "sandbag", "x": 2, "y": 2, "r": 0}, lay), "시설 위에는 못 놓음")
	ok(Housing.size_of({"id": "shelf", "x": 0, "y": 0, "r": 1}) == Vector2i(2, 1), "돌리면 가로세로가 바뀜")
	# 창고는 (8,8)~(10,10). 왼쪽 (7,8)에 세운 선반은 붙고, (6,8)은 떨어진다.
	var hp0 := Game.max_hp()
	var bag0 := Game.bag()
	lay.append({"id": "shelf", "x": 6, "y": 8, "r": 0})
	ok(Game.bag() == bag0, "떨어진 선반은 효과 없음")
	lay[4].x = 7
	ok(near(Game.bag(), bag0 + 2.0), "창고에 붙은 선반 가방 +2: %.0f" % (Game.bag() - bag0))
	ok(not Housing.touching({"id": "sandbag", "x": 7, "y": 7, "r": 0}, {"id": "store", "x": 8, "y": 8, "r": 0}), "모서리만 닿으면 안 붙음")
	for y in [10, 11]:
		lay.append({"id": "shelf", "x": 7 if y == 10 else 8, "y": y if y == 10 else 11, "r": 0 if y == 10 else 1})
	lay.append({"id": "shelf", "x": 11, "y": 8, "r": 0})
	ok(near(Game.bag(), bag0 + 6.0), "선반은 세 개까지만: %.0f" % (Game.bag() - bag0))
	# 크레인은 부품이 있어야 만든다
	ok(not Housing.can_make("crane"), "수리공 부품 없이 크레인 불가")
	Game.bring_parts({"mender": 2, "sorter": 1, "tick": 4})
	ok(Housing.can_make("crane"), "수리공 부품으로 크레인")
	var sc: int = s.scrap
	Housing.spend("crane")
	ok(s.scrap == sc - 8 and int(s.parts.mender) == 1, "크레인 재료 소모")
	lay.append({"id": "crane", "x": 8, "y": 4, "r": 0})
	ok(near(Game.max_hp(), hp0 + 10.0), "정비소에 붙은 크레인 체력 +10")
	# 발전기는 붙은 시설의 고철 비용을 줄인다
	var c0: int = Game.cost_of("bench")[0]
	lay.append({"id": "dynamo", "x": 4, "y": 1, "r": 0})
	ok(Game.cost_of("bench")[0] == int(ceilf(c0 * 0.75)), "발전기 할인 %d → %d" % [c0, Game.cost_of("bench")[0]])
	ok(Game.cost_of("armory")[0] == int(Game.rules.facilities.armory.cost[0][0]), "떨어진 시설은 할인 없음")
	# 깨진 저장은 고쳐진다
	var bad := Housing.repair([{"id": "bench", "x": 1, "y": 1, "r": 0}, {"id": "lamp", "x": 2, "y": 2, "r": 0}, {"id": "nope", "x": 0, "y": 0}, "x"])
	ok(bad.size() == 4 and Housing.placed("lamp", bad) == 0, "겹친 물건과 모르는 물건은 빠지고 시설은 채워짐")
	# 화면: 꾸미기에서 집고 놓고 보관한다
	s.layout = Housing.repair([])
	var h: Home = main.home({})
	h.set_edit(true)
	h._take("sandbag")
	ok(h.held_src == "make" and not h.held.is_empty(), "목록에서 집기")
	h.held.x = 0
	h.held.y = 11
	sc = s.scrap
	ok(h._drop(), "빈칸에 놓기")
	ok(s.scrap == sc - 2 and Housing.placed("sandbag", s.layout) == 1, "놓을 때 재료 소모")
	h._pick_at(Vector2i(0, 11))
	ok(h.moving >= 0, "놓인 물건 집기")
	h._stash()
	ok(Housing.placed("sandbag", s.layout) == 0 and int(s.stash.sandbag) == 1, "보관")
	h._take("sandbag")
	ok(h.held_src == "stash", "보관한 물건 꺼내기")
	h.held.x = 11
	h.held.y = 0
	sc = s.scrap
	ok(h._drop() and s.scrap == sc and int(s.stash.sandbag) == 0, "보관품은 재료 없이 놓기")
	h._pick_at(Vector2i(2, 2))
	ok(h.held.id == "bench", "시설 집기")
	h._stash()
	ok(Housing.placed("bench", s.layout) == 1, "시설은 보관되지 않음")
	h.held.x = 5
	h.held.y = 4
	ok(not h._drop(), "겹치는 곳에 시설 못 놓음")
	h._cancel()
	ok(Housing.placed("bench", s.layout) == 1 and h.held.is_empty(), "취소하면 제자리")
	h.set_edit(false)


## 부위 규칙: 에임을 올린 부위에 피해가 들어가고, 부서지면 그 공격이 사라진다.
func _test_parts() -> void:
	for side in [[Vector2(0, 7), ["shield", "gun_l", "gun_r"]], [Vector2(0, -7), ["press", "hatch", "gun_l", "gun_r"]]]:
		for id in side[1]:
			for how in ["cursor", "stick"]:
				var w := fresh("range")
				var p := w.player
				p.set_gun(0, "sparrow")
				var e := w.spawn("sorter", Vector2(26, 12))
				e.ai = false
				e.face = Vector2(0, 1)
				p.pos = e.pos + side[0]
				w.cam_at = p.pos
				run(w, 0.5)
				var q := e.part(id)
				for i in 90:
					p.cmd.cursor = w.cam.unproject_position(e.part_pos3(q)) if how == "cursor" else null
					p.cmd.aim = e.part_pos(q) - p.pos
					p.cmd.fire = i >= 20 and i < 50
					w._physics_process(DT)
				ok(p.aim_part == id, "%s 에임 %s -> %s" % [how, id, p.aim_part])
				var lost: Array = e.parts.filter(func(x): return x.id != "core" and (float(e.plate) < float(e.d.plate) if x.id == "shield" else x.left < float(x.get("hp", 0)))).map(func(x): return x.id)
				ok(lost == [id], "%s 피해 부위 %s -> %s" % [how, id, lost])
	# 커서가 부위 밖이면 몸체에 약한 피해만 준다
	var w := fresh("range")
	var e := w.spawn("sorter", Vector2(26, 12))
	e.ai = false
	e.face = Vector2(0, 1)
	var hp := e.hp
	e.take({"dmg": 10.0}, Vector2(1, 0))
	ok(near(hp - e.hp, 4.0), "몸체 피해 %s" % (hp - e.hp))
	# 방패가 있으면 코어를 노릴 수 없고, 부서지거나 과열되면 노릴 수 있다
	var front := e.pos + Vector2(0, 6)
	ok(not e.part_open(e.part("core"), front), "방패 뒤 코어")
	e.vent_t = 1.0
	ok(e.part_open(e.part("core"), front) and e.part_open(e.part("core"), e.pos - Vector2(0, 6)), "과열 중 코어")
	e.vent_t = 0.0
	e.plate = 0.0
	ok(e.part_open(e.part("core"), front) and not e.part_open(e.part("core"), e.pos - Vector2(0, 6)), "방패 파괴 뒤 코어")
	# 부서진 부위의 공격은 나오지 않는다
	for gone in [["press"], ["hatch"], ["gun_l", "gun_r"], ["press", "hatch", "gun_l", "gun_r"]]:
		w = fresh("range")
		w.player.pos = Vector2(26, 19)
		e = w.spawn("sorter", Vector2(26, 11))
		e.alert(w.player.pos)
		for id in gone:
			e.part(id).broken = true
		var acts := {}
		for i in int(40.0 / DT):
			w._physics_process(DT)
			acts[e.act] = true
		for id in gone:
			ok(not acts.has(e.part(id).use) , "%s 파괴 뒤 %s" % [gone, acts.keys()])
		ok(acts.has("vent"), "과열은 계속 온다 %s" % [gone])
	# 산탄총은 한 부위를 고르지 못하지만, 정면 방패를 두 발에 부순다
	w = fresh("range")
	w.player.set_gun(0, "hammer")
	var b := w.spawn("bulwark", Vector2(26, 12))
	b.ai = false
	b.face = Vector2(0, 1)
	w.player.pos = b.pos + Vector2(0, 3)
	for i in int(1.2 / DT):
		w.player.cmd.aim = Vector2(0, -1)
		w.player.cmd.fire = w.player.shots < 2
		w._physics_process(DT)
	ok(w.player.shots == 2 and b.plate <= 0.0, "산탄총 두 발에 방패 %d발 %s" % [w.player.shots, b.plate])


func _kill_time(gun: String, foe: String, back: bool) -> float:
	var w := fresh("range")
	var p := w.player
	p.set_gun(0, gun)
	p.gun().mags = 99
	var e := w.spawn(foe, w.grid.find("S")[0])
	e.ai = false
	var d: float = maxf(float(e.d.radius) + 2.0, minf(float(p.gun().d.range) * 0.45, 7.0))
	p.pos = e.pos + Vector2(0, d)
	e.face = Vector2(0, -1) if back else Vector2(0, 1)
	var t0 := -1.0
	for i in int(40.0 / DT):
		p.cmd.aim = p.pos.direction_to(e.pos)
		p.cmd.fire = p.gun().charge < 1.0
		w._physics_process(DT)
		if t0 < 0.0 and p.shots > 0:
			t0 = w.clock
		if w.enemies.is_empty():
			return w.clock - t0
		if e.state == Enemy.S.STUN and back == false:
			pass
	return 40.0


func _ttk() -> void:
	var out := []
	for back in [false, true]:
		print("--- ", "등 뒤(코어)" if back else "정면")
		print("총기\t", "\t".join(Game.FOE_ORDER.map(func(k): return Game.foes[k].name)))
		for gun in Game.GUN_ORDER:
			var row := []
			for foe in Game.FOE_ORDER:
				var sum := 0.0
				for i in 6:
					sum += _kill_time(gun, foe, back)
				row.append(snappedf(sum / 6.0, 0.1))
				out.append({"gun": gun, "foe": foe, "back": back, "t": snappedf(sum / 6.0, 0.01)})
			print(Game.guns[gun].name, "\t", "\t".join(row.map(func(v): return str(v))))
	var f := FileAccess.open("res://tests/ttk.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(out, " "))


func _bot(n: int) -> void:
	var sets := [["longpole", "sparrow"], ["swarm", "longpole"], ["hammer", "swarm"], ["awl", "spark"]]
	var all := []
	for job_i in sets.size() * 2:
		var s: Array = sets[job_i / 2]
		var patient := job_i % 2 == 1
		Game.save.loadout = s
		var win := 0
		var sum := {"t": 0.0, "scrap": 0, "hp": 0.0, "alarm": 0, "core": 0, "hits": 0, "kills": 0, "shots": 0, "hurt": {}}
		for i in n:
			seed(1000 + i)
			var w := fresh("raid")
			w.finished.disconnect(main._done)
			var b := Bot.new(w)
			b.patient = patient
			var res := {}
			w.finished.connect(func(r): res.merge(r))
			while res.is_empty():
				b.tick(DT)
				w._physics_process(DT)
			if res.ok:
				win += 1
				sum.scrap += res.bag.scrap
			sum.shots += w.player.shots
			sum.t += res.time
			sum.hp += res.hp
			sum.alarm += res.alarm
			for k in res.hurt:
				sum.hurt[k] = roundf(float(sum.hurt.get(k, 0.0)) + res.hurt[k] / n)
			sum.core += res.hits.core
			sum.hits += res.hits.core + res.hits.plate + res.hits.body + res.hits.part
			for k in res.kills:
				sum.kills += res.kills[k]
			await get_tree().process_frame
		print(("[노림] " if patient else "[난사] ") + "%s+%s  탈출 %d/%d  평균 %.0f초  경보 %.1f  처치 %.1f  약점 %.0f%%  고철 %.0f  처치당 %.1f발" % [Game.guns[s[0]].name, Game.guns[s[1]].name, win, n, sum.t / n, float(sum.alarm) / n, float(sum.kills) / n, 100.0 * sum.core / maxi(1, sum.hits), float(sum.scrap) / maxi(1, win), float(sum.shots) / maxi(1, sum.kills)])
		print("    받은 피해 ", sum.hurt)
		all.append({"set": s, "patient": patient, "shots_per_kill": float(sum.shots) / maxi(1, sum.kills), "hurt": sum.hurt, "win": win, "n": n, "t": sum.t / n, "alarm": float(sum.alarm) / n, "core": float(sum.core) / maxi(1, sum.hits), "scrap": float(sum.scrap) / maxi(1, win)})
	FileAccess.open("res://tests/bot.json", FileAccess.WRITE).store_string(JSON.stringify(all, " "))


## 싸움의 간격. 사람처럼 반응이 늦고 빗맞히는 봇이 천천히 돌며 얼마나 자주, 몇과 싸우는지 잰다.
func _pace(n: int) -> void:
	for s in [["longpole", "sparrow"], ["swarm", "longpole"]]:
		Game.save.loadout = s
		var sum := {"win": 0, "time": 0.0, "busy": 0.0, "fights": 0, "peak": 0, "crowd": 0, "gap": 0.0, "gaps": 0, "waves": 0, "kills": 0, "first": 0.0, "hp": 0.0}
		for i in n:
			seed(5000 + i)
			var w := fresh("raid")
			w.finished.disconnect(main._done)
			var b := Bot.new(w)
			var novice := args.size() > 2 and args[2] == "novice"
			b.react = 1.0 if novice else 0.6
			b.miss = 10.0 if novice else 6.0
			b.dodge = 0.3 if novice else 0.75
			b.stroll = 0.8
			b.want_crates = 10
			var res := {}
			w.finished.connect(func(r): res.merge(r))
			var start := w.enemies.size()
			var born := {}
			var calm := 99.0
			var since := 0.0
			var fights := 0
			var peak := 0
			while res.is_empty():
				b.tick(DT)
				w._physics_process(DT)
				var now_n := 0
				for e in w.enemies:
					born[e.get_instance_id()] = true
					if e.state == Enemy.S.COMBAT and e.pos.distance_to(w.player.pos) < 30.0:
						now_n += 1
				peak = maxi(peak, now_n)
				if now_n > 0:
					if calm > 3.0:
						if fights > 0:
							sum.gap += calm
							sum.gaps += 1
						else:
							sum.first += since
						fights += 1
					calm = 0.0
					sum.busy += DT
				else:
					calm += DT
				since += DT
			sum.fights += fights
			sum.peak += peak
			sum.crowd += 1 if peak >= 5 else 0
			sum.waves += born.size() - start
			sum.time += res.time
			sum.win += 1 if res.ok else 0
			sum.hp += maxf(0.0, res.hp)
			for k in res.kills:
				sum.kills += res.kills[k]
			await get_tree().process_frame
		print("%s+%s  탈출 %d/%d  %.0f초  교전 중 %.0f%%  교전 %.1f회  한 번에 최대 %.1f기  5기 이상 몰린 판 %d  싸움 사이 %.0f초  첫 교전 %.0f초  늘어난 적 %.1f  처치 %.1f  남은 체력 %.0f" % [Game.guns[s[0]].name, Game.guns[s[1]].name, sum.win, n, sum.time / n, 100.0 * sum.busy / sum.time, float(sum.fights) / n, float(sum.peak) / n, sum.crowd, sum.gap / maxf(1, sum.gaps), sum.first / n, float(sum.waves) / n, float(sum.kills) / n, sum.hp / n])


# ---------- 터치 입력 ----------

func _finger(i: int, p: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.position = p
	e.pressed = down
	Input.parse_input_event(e)


func _drag(i: int, p: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = i
	e.position = p
	Input.parse_input_event(e)


func _touch() -> void:
	var w: World = main.start("range")
	await _wait(0.4)
	var pl := w.player
	var h := w.hud
	ok(h.size.x >= 1280, "HUD 크기 %s" % h.size)
	var a := pl.pos
	_finger(0, Vector2(200, 560), true)
	_drag(0, Vector2(286, 560))
	await _wait(0.5)
	var v := (pl.pos - a).rotated(World.CAM_YAW)
	ok(v.x > 1.0 and absf(v.y) < 0.5, "왼쪽 스틱 오른쪽으로 이동 %s" % v)
	# 동시에 오른손으로 위쪽을 조준해 발사
	var c := h.stick_home()
	_finger(1, c, true)
	_drag(1, c + Vector2(0, -80))
	# 만지는 중에 마우스가 움직여도 터치가 끊기면 안 된다
	var mm := InputEventMouseMotion.new()
	mm.position = Vector2(640, 300)
	mm.relative = Vector2(3, 0)
	Input.parse_input_event(mm)
	await _wait(0.6)
	var n := pl.shots
	ok(n > 2, "오른쪽 스틱 발사 %d" % n)
	ok(v.length() > 0 and pl.vel.length() > 1.0, "두 손가락 동시 조작")
	_drag(1, c + Vector2(0, -30))
	await _wait(0.4)
	var n2 := pl.shots
	await _wait(0.4)
	ok(pl.shots == n2, "살짝 밀면 조준만")
	_finger(1, c, false)
	_finger(0, Vector2(286, 560), false)
	await _wait(0.3)
	ok(pl.vel.length() < 0.3, "손을 떼면 멈춤")
	var b: Dictionary = h.buttons()
	var g0 := pl.cur
	_finger(2, b.swap[0], true)
	_finger(2, b.swap[0], false)
	await _wait(0.1)
	ok(pl.cur != g0, "교체 버튼")
	_finger(2, b.dash[0], true)
	_finger(2, b.dash[0], false)
	await _wait(0.1)
	ok(pl.dash_cd > 0.0, "구르기 버튼")
	# 레일건은 손을 떼는 순간 발사된다
	pl.set_gun(pl.cur, "awl")
	await _wait(0.5)
	n = pl.shots
	_finger(1, c, true)
	_drag(1, c + Vector2(0, -80))
	await _wait(0.9)
	ok(pl.shots == n, "누르는 동안은 충전만")
	_finger(1, c, false)
	await _wait(0.1)
	ok(pl.shots == n + 1, "떼는 순간 발사")
	await _touch_home()
	print("터치 검사 %d개, 실패 %d개" % [checks, fails])


## 거점 꾸미기를 손가락으로: 목록에서 집고, 바닥을 눌러 놓고, 놓인 것을 눌러 다시 집는다.
func _touch_home() -> void:
	Game.save.merge({"scrap": 50, "stash": {}, "parts": {}, "layout": Housing.repair([])}, true)
	var h: Home = main.home({})
	await _wait(0.3)
	h.set_edit(true)
	await _wait(1.5)
	var card: Button = h.shop.get_child(Game.house.order.find("sandbag"))
	ok(card.get_global_rect().end.x > 0, "꾸미기 목록 보임")
	h._take("sandbag")
	await _wait(0.1)
	var spot := {"id": "sandbag", "x": 2, "y": 6, "r": 0}
	var p := h.cam.unproject_position(Home.center_of(spot))
	_finger(3, p, true)
	_finger(3, p, false)
	await _wait(0.2)
	ok(Housing.at(Vector2i(2, 6), Game.save.layout) >= 0, "바닥을 눌러 놓기 %s" % p)
	_finger(3, p, true)
	_finger(3, p, false)
	await _wait(0.2)
	ok(h.moving >= 0 and h.held.id == "sandbag", "놓인 것을 눌러 집기")
	var q := h.cam.unproject_position(Home.center_of({"id": "sandbag", "x": 3, "y": 6, "r": 0}))
	_finger(3, q, true)
	_finger(3, q, false)
	await _wait(0.2)
	ok(Housing.at(Vector2i(3, 6), Game.save.layout) >= 0 and Housing.at(Vector2i(2, 6), Game.save.layout) < 0, "옮겨 놓기")
	h.set_edit(false)


# ---------- 화면 캡처 ----------

## 기획서용 적 모델 그림. 배경은 투명하고, 앞(3/4)과 뒤 두 방향을 찍는다.
##   godot --path . --resolution 1280x720 -- --models 폴더
func _models(dir: String) -> void:
	var w := fresh("range")
	w.process_mode = Node.PROCESS_MODE_DISABLED
	var vp := SubViewport.new()
	vp.size = Vector2i(900, 900)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	World.light(vp)
	for c in vp.get_children():
		if c is WorldEnvironment:
			c.environment.background_mode = Environment.BG_CLEAR_COLOR
			c.environment.glow_enabled = false
			c.environment.ambient_light_energy = 0.95
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	vp.add_child(cam)
	cam.current = true
	var frame := {"tick": [1.7, 0.4], "sentry": [2.5, 0.95], "bulwark": [3.4, 0.9], "kite": [2.3, 1.85], "stake": [3.4, 1.0], "mender": [2.2, 0.75]}
	for k in frame:
		var e := Enemy.new()
		e.setup(w, k, Vector2.ZERO)
		e.face = Vector2(0, -1)
		e.pos = Vector2.ZERO
		e.sync()
		vp.add_child(e)
		cam.size = frame[k][0]
		var cy: float = frame[k][1]
		for view in [["front", 0.55, 0.62], ["back", 0.55, 3.75]]:
			var d := Vector3(sin(view[2]), tan(view[1]), -cos(view[2])).normalized()
			cam.position = Vector3(0, cy, 0) + d * 20.0
			cam.look_at(Vector3(0, cy, 0))
			for i in 6:
				await get_tree().process_frame
			vp.get_texture().get_image().save_png(dir.path_join("foe_%s_%s.png" % [k, view[0]]))
		e.queue_free()
		await get_tree().process_frame
	vp.queue_free()
	w.queue_free()
	# 적마다 대표 행동이 보이는 순간. 플레이어는 쏘지 않고 서 있다.
	var scenes := [
		["tick", Vector2(50, 42), [["tick", Vector2(44, 36)], ["tick", Vector2(46, 34.5)], ["tick", Vector2(48, 35)]], 0.6],
		["kite", Vector2(50, 42), [["kite", Vector2(54, 36)]], 0.6],
		["mender", Vector2(50, 44), [["sentry", Vector2(50, 34)], ["mender", Vector2(53, 31)]], 0.4],
		["stake", Vector2(48, 41), [["stake", Vector2(46, 28)]], 0.4],
		["bulwark", Vector2(48, 40), [["bulwark", Vector2(48, 31)]], 0.3],
		["sentry", Vector2(50, 42), [["sentry", Vector2(52, 34)]], 0.4]]
	for sc in scenes:
		seed(3)
		var r: World = main.start("raid")
		r.hud.demo = true
		r.player.god = true
		for e in r.enemies:
			e._die(true)
		r.player.pos = sc[1]
		r.kills.clear()
		r.texts.clear()
		r.cam_at = sc[1]
		var made := []
		for f in sc[2]:
			var e := r.spawn(f[0], f[1])
			e.face = f[1].direction_to(sc[1])
			e.alert(sc[1])
			made.append(e)
		if sc[0] == "mender":
			made[0].hp = 25.0
			made[0].plate = 0.0
			made[0]._plates()
		r.toast_t = 0
		var t := 0.0
		var k := 0
		while k < 10:
			r.player.cmd.fire = false
			await get_tree().physics_frame
			t += get_physics_process_delta_time()
			if t > float(sc[3]) + k * 0.3:
				await _snap(dir, "act_%s_%d" % [sc[0], k])
				k += 1
	print("적 모델 저장 ", dir)


func _snap(dir: String, name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join(name + ".png"))
	print("저장 ", name)


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _shots(dir: String) -> void:
	Game.save.merge({"scrap": 46, "chip": 7, "core": 1, "bench": 2, "armory": 1, "garden": 1, "store": 2, "raids": 9, "escapes": 6}, true)
	Game.save.parts = {"tick": 5, "sentry": 3, "kite": 1, "mender": 0, "stake": 1, "bulwark": 0, "sorter": 0}
	Game.save.stash = {}
	Game.save.layout = Housing.repair([])
	Game.save.layout.append_array([
		{"id": "shelf", "x": 7, "y": 8, "r": 0}, {"id": "shelf", "x": 11, "y": 8, "r": 0},
		{"id": "crane", "x": 8, "y": 4, "r": 0}, {"id": "fan", "x": 4, "y": 9, "r": 0},
		{"id": "dynamo", "x": 4, "y": 1, "r": 0}, {"id": "lamp", "x": 0, "y": 5, "r": 0},
		{"id": "lamp", "x": 11, "y": 0, "r": 0}, {"id": "shield", "x": 0, "y": 0, "r": 0},
		{"id": "pot", "x": 7, "y": 6, "r": 0}, {"id": "mast", "x": 11, "y": 6, "r": 0},
		{"id": "sandbag", "x": 0, "y": 6, "r": 0}, {"id": "sandbag", "x": 0, "y": 7, "r": 0}])
	var hm: Home = main.home({})
	await _wait(0.8)
	await _snap(dir, "1_home")
	hm.set_edit(true)
	await _wait(1.2)
	await _snap(dir, "1_home_edit")
	hm._take("shelf")
	hm.held.x = 7
	hm.held.y = 10
	hm._after_held()
	await _wait(0.3)
	await _snap(dir, "1_home_hold")
	hm.held.x = 5
	hm.held.y = 4
	hm._after_held()
	await _wait(0.2)
	await _snap(dir, "1_home_bad")
	hm._cancel()
	if args.size() > 2 and args[2] == "home":
		return
	main.home({"ok": true, "way": "배수로", "time": 284.0, "bag": {"scrap": 31, "chip": 6, "core": 1}, "kills": {"tick": 9, "sentry": 4, "bulwark": 1, "kite": 1}, "hits": {"core": 88, "plate": 51, "body": 63}})
	await _wait(0.6)
	await _snap(dir, "2_result")
	main.home({"ok": false, "way": "", "time": 97.0, "bag": {"scrap": 12, "chip": 1, "core": 0}, "kills": {"tick": 3}, "hits": {"core": 4, "plate": 20, "body": 31}})
	await _wait(0.6)
	await _snap(dir, "2_result_fail")
	main.start("range")
	await _wait(0.8)
	await _snap(dir, "3_range")
	# 장면별로 적을 배치해 실제 전투를 찍는다.
	var scenes := [
		["4_sentry", ["longpole", "sparrow"], Vector2(50, 42), [["sentry", Vector2(52, 33)], ["sentry", Vector2(44, 34)]], 0.75],
		["5_bulwark", ["hammer", "swarm"], Vector2(48, 38), [["bulwark", Vector2(48, 29)]], 0.6],
		["6_ticks", ["swarm", "hammer"], Vector2(47, 40), [["tick", Vector2(40, 33)], ["tick", Vector2(43, 31)], ["tick", Vector2(51, 31)], ["tick", Vector2(54, 34)]], 0.5],
		["7_stake", ["awl", "spark"], Vector2(46, 41), [["stake", Vector2(46, 27)], ["mender", Vector2(50, 27)]], 0.5],
		["8_kite", ["spark", "awl"], Vector2(50, 40), [["kite", Vector2(53, 34)], ["sentry", Vector2(45, 32)]], 0.6],
		["9_boss", ["longpole", "sparrow"], Vector2(52, 38), [], 1.6]]
	for s in scenes:
		seed(3)
		Game.save.loadout = s[1]
		var w: World = main.start("raid")
		w.hud.demo = true
		w.player.god = true
		for e in w.enemies:
			if e.kind != "sorter" or s[3].size() > 0:
				e._die(true)
		w.player.pos = s[2]
		w.player.bag = {"scrap": 9, "chip": 2, "core": 0, "fuse": 0}
		w.kills.clear()
		w.texts.clear()
		w.debris.map(func(q): q.t = 0.0)
		w.cam_at = s[2]
		for f in s[3]:
			var e := w.spawn(f[0], f[1])
			e.face = f[1].direction_to(s[2])
			e.alert(s[2])
		w.toast_t = 0
		var b := Bot.new(w)
		b.boss = true
		var t := 0.0
		var k := 0
		while t < float(s[4]) + 3.0:
			b.tick(get_physics_process_delta_time())
			if t < float(s[5] if s.size() > 5 else 0.0):
				w.player.cmd.fire = false
			await get_tree().physics_frame
			t += get_physics_process_delta_time()
			if t > float(s[4]) + k * 0.4 and k < 7:
				await _snap(dir, s[0] + "_" + str(k))
				k += 1
	# 이동 장면과 일시정지
	var w: World = main.start("raid")
	w.hud.demo = true
	await _wait(1.2)
	await _snap(dir, "10_start")
	w.hud._pause(true)
	await _wait(0.2)
	await _snap(dir, "11_pause")
	w.hud._pause(false)
