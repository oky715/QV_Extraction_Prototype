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
	World.loot_seed = 7
	# 플레이어의 저장 기록과 상관없이 같은 조건에서 검사한다. 저장 파일에는 쓰지 않는다.
	Game.save.merge({"scrap": 10, "chip": 0, "core": 0, "bench": 0, "armory": 0, "garden": 0, "store": 0, "loadout": ["longpole", "sparrow"], "raids": 0, "escapes": 0, "layout": Housing.repair([]), "stash": {}, "parts": {},
		"arms": [], "meds": {}, "take": {}, "uid": 1}, true)
	await get_tree().process_frame
	match job:
		"test": _test()
		"ttk": _ttk()
		"bot": await _bot(int(args[1]) if args.size() > 1 else 10)
		"pace": await _pace(int(args[1]) if args.size() > 1 else 12)
		"stand": await _stand()
		"duel": await _duel()
		"touch": await _touch()
		"shots": await _shots(args[1] if args.size() > 1 else "user://")
		"models": await _models(args[1] if args.size() > 1 else "user://")
	# 미뤄 둔 화면 갱신을 끝낸 뒤에 끈다. 끄는 도중에 화면을 만들면 엔진이 멈춘다.
	await get_tree().process_frame
	await get_tree().process_frame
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
	ok(g.w == 80 and g.h == 50, "지도 크기 %dx%d" % [g.w, g.h])
	ok(g.find("P").size() >= 3, "시작점은 셋 이상")
	# 다른 레이더(AI)는 플레이어가 고르지 않은 시작점에서 들어온다.
	ok(w.raider_queue.size() == int(Game.rules.raiders.count), "레이더 대기 %d" % w.raider_queue.size())
	for q in w.raider_queue:
		ok(q.p != w.player.pos, "레이더는 다른 시작점에서")
	ok(g.find("X").size() == 1 and g.find("F").size() == 1, "보스, 퓨즈는 하나씩")
	ok(w.exit_spots("A").size() >= 3 and w.exit_spots("B").size() >= 2, "탈출구 후보 여럿")
	# 판마다 승강기 하나, 배수로 하나가 열리고, 시작점에서 충분히 멀다.
	ok(w.exits.size() == 2 and w.exits[0].id == "lift" and w.exits[1].id == "drain", "열린 탈출구는 승강기 하나, 배수로 하나")
	for x in w.exits:
		ok(g.path_len(w.player.pos, x.p) >= float(Game.rules.raid.exit_min), "열린 탈출구가 시작점에서 멀다 %s %.0fm" % [x.id, g.path_len(w.player.pos, x.p)])
	for sp in g.find("P"):
		for ch in ["A", "B"]:
			var far := w.exit_spots(ch).filter(func(c): return g.path_len(sp, c) >= float(Game.rules.raid.exit_min))
			ok(not far.is_empty(), "시작점 %s에서 열 수 있는 %s" % [g.cell(sp), ch])
		for e in w.enemies:
			ok(e.pos.distance_to(sp) > 12.0 or not g.los(e.pos, sp), "시작점 %s에서 바로 보이는 적 %s" % [g.cell(sp), e.kind])
	var starts_seen := {}
	for i in 12:
		seed(40 + i)
		var w2 := fresh("raid")
		starts_seen[w2.player.pos] = true
		w2.queue_free()
	ok(starts_seen.size() >= 2, "판마다 시작점이 바뀐다 (%d곳)" % starts_seen.size())
	ok(w.crates.filter(func(c): return c.rich).size() >= 4, "좋은 상자")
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

	# 구르기는 정해진 거리를 가고, 앞부분에만 맞지 않는다
	var rp: Player = w.player
	var RP: Dictionary = Game.rules.player
	var roll_dirs := [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN].filter(func(d): return g.ray(rp.pos, d, RP.roll_dist + 1.0) >= RP.roll_dist + 1.0)
	ok(not roll_dirs.is_empty(), "구르기 시험할 빈 곳")
	if not roll_dirs.is_empty():
		var roll_p0 := rp.pos
		rp.cmd.move = roll_dirs[0]
		rp.cmd.dash = true
		rp.tick(DT)
		rp.cmd.move = Vector2.ZERO
		var roll_t := DT
		var roll_guard_ok := true
		while rp.dash_t > 0.0:
			if absf(roll_t - float(RP.roll_guard)) > DT * 1.5 and (roll_t < float(RP.roll_guard)) != rp.guarded():
				roll_guard_ok = false
			rp.tick(DT)
			roll_t += DT
		var roll_d := rp.pos.distance_to(roll_p0)
		ok(near(roll_d, RP.roll_dist, 0.2), "구르기 거리 %.2f" % roll_d)
		ok(near(roll_t, RP.roll_time, DT * 2), "구르기 시간 %.2f" % roll_t)
		ok(roll_guard_ok, "구르기 무적은 앞 %.2f초만" % RP.roll_guard)
		ok(not rp.guarded() and rp.dash_cd > 0.0, "구르기 뒤 재사용 대기")
		rp.pos = roll_p0
		rp.dash_cd = 0.0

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
	_test_lose()
	_test_inv()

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
	_raider_checks()
	_test_housing()
	print("검사 %d개, 실패 %d개" % [checks, fails])


## 거점 격자: 칸 검사, 붙였을 때의 효과, 재료와 부품, 저장 복구.
## 적이 플레이어를 놓치면 마지막으로 본 곳을 뒤지고, 시간이 지나면 다른 구역으로 옮겨 순찰한다.
func _test_inv() -> void:
	var keep: Dictionary = Game.save.duplicate(true)
	# 등급: 같은 종류라도 피해가 조금 오르고 특성이 붙는다. 종류가 정한 역할은 그대로다.
	var base := Inv.stats(Inv.basic("swarm"))
	var hero := Inv.stats({"id": "swarm", "g": 3, "tr": ["mag", "grip"]})
	ok(near(float(hero.dmg), float(base.dmg) * 1.2) and int(hero.mag) > int(base.mag) and float(hero.spread_max) < float(base.spread_max), "영웅 기관단총 %.1f / %d" % [hero.dmg, hero.mag])
	ok(hero.get("class") == base.get("class") and float(Game.guns.swarm.dmg) == float(base.dmg), "등급은 분류를 바꾸지 않고 원본도 그대로")
	ok(Inv.gun_name({"id": "awl", "g": 2, "tr": []}) == "희귀 " + String(Game.guns.awl.name), "등급 이름")
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var hist := [0, 0, 0, 0]
	for i in 400:
		var it := Inv.roll_gun(rng, Game.rules.drops.crate.grade)
		hist[int(it.g)] += 1
		if it.tr.size() != int(Game.rules.grades[int(it.g)].traits):
			hist = [-1, 0, 0, 0]
			break
	ok(hist[0] > hist[1] and hist[1] > hist[2] and hist[2] > hist[3] and hist[0] > 0, "상자 총 등급 분포 %s" % [hist])
	# 무게와 칸: 상자를 열면 100%까지만 알아서 담고 나머지는 바닥 꾸러미로 남는다.
	var w := fresh("raid")
	for e in w.enemies.duplicate():
		e._die(true)
	w.enemies.clear()
	w.raider_queue.clear()
	var pl := w.player
	# 기계를 치우며 들어온 전리품은 비운다.
	pl.bag = {"scrap": 0, "chip": 0, "core": 0, "fuse": 0}
	pl.parts = {}
	for qq in w.piles.duplicate():
		qq.items.clear()
		w._tidy(qq)
	ok(pl.tier() == 0 and pl.med_total() == Game.medkits() and pl.quick_kind(0) == "medkit", "출발 가방 %d %d %d %s" % [pl.tier(), pl.med_total(), Game.medkits(), pl.quick])
	w.offer([{"t": "mat", "k": "scrap", "n": 200}], pl.pos)
	ok(pl.ratio() <= 1.0001 and pl.ratio() > 0.9 and w.piles.size() == 1, "자동 줍기는 100%%까지 %.4f 꾸러미 %d" % [pl.ratio(), w.piles.size()])
	ok(pl.tier() == 2 and near(pl.weight_factor(), float(Game.rules.inventory.tiers[2].speed)), "무거움 단계")
	var q: Dictionary = w.piles[0]
	pl.pos = q.p
	w.pick_all(q)
	ok(pl.ratio() <= float(Game.rules.inventory.max) + 0.001 and pl.tier() == 3, "직접 주우면 과적까지 %.2f" % pl.ratio())
	pl.cmd.move = Vector2(1, 0)
	w._physics_process(DT)
	ok(not pl.running, "과적이면 달리지 못한다")
	pl.cmd.move = Vector2.ZERO
	w.drop_from_bag("mat", "scrap", int(pl.bag.scrap))
	ok(pl.tier() == 0 and int(pl.bag.scrap) == 0 and not w.near_pile().is_empty(), "버리면 발밑에 남는다 %d %d %d" % [pl.tier(), pl.bag.scrap, w.piles.size()])
	for qq in w.piles.duplicate():
		qq.items.clear()
		w._tidy(qq)
	ok(w.piles.is_empty(), "빈 꾸러미 정리")
	# 칸 수: 재료 종류가 칸을 넘으면 무게가 남아도 넣지 못한다.
	var used := pl.slots_used()
	var free := pl.slots_max() - used
	ok(pl.room("mat", "chip", 1000, 9.0) == free * int(Game.rules.loot.chip.stack), "칸 한도 %d칸 %d" % [free, pl.room("mat", "chip", 1000, 9.0)])
	# 회복약: 빠른 칸 두 개. 각성제는 체력 대신 이동 속도를 올린다.
	pl.meds = {"bandage": 1, "stim": 1}
	pl.refresh_quick()
	var bi: int = pl.quick.find("bandage")
	ok(bi >= 0 and pl.quick.has("stim"), "빠른 칸 채우기 %s" % [pl.quick])
	pl.hp = 30.0
	pl.cmd.heal = bi == 0
	pl.cmd.heal2 = bi == 1
	run(w, float(Game.rules.meds.bandage.time) + 0.2)
	ok(near(pl.hp, 30.0 + float(Game.rules.meds.bandage.heal) + float(Housing.bonus(Game.save.layout).heal), 0.5) and pl.quick_kind(bi) == "", "붕대 %.0f" % pl.hp)
	pl.cmd.heal = pl.quick.find("stim") == 0
	pl.cmd.heal2 = pl.quick.find("stim") == 1
	run(w, float(Game.rules.meds.stim.time) + 0.2)
	ok(pl.boost_t > 0.0 and pl.med_total() == 0, "각성제")
	# 총: 바닥의 총과 바꿔 들면 들던 총이 그 자리에 남는다.
	var it := {"id": "awl", "g": 2, "tr": ["quick"]}
	w.drop_pile(pl.pos, [{"t": "gun", "item": it}])
	var old := pl.gun().item
	w.swap_from(w.piles[-1], 0)
	ok(pl.gun().id == "awl" and is_same(w.piles[-1].items[0].item, old), "바꿔 들기")
	ok(near(float(pl.gun().d.reload), float(Game.guns.awl.reload) * 0.7), "특성 적용")
	w.pick_up(w.piles[-1], 0)
	ok(pl.spare.size() == 1 and w.piles.is_empty(), "예비 총 가방에 넣기")
	# 탈출: 손에 든 희귀 총이 창고에 들어가고 장착 칸을 가리킨다. 기본 지급 총은 쌓이지 않는다.
	pl.parts = {"tick": 2}
	pl.meds = {"medkit": pl.issued + 1}
	var r := w._result()
	r.ok = true
	Game.bring_home(r)
	ok(Game.save.arms.size() == 1 and Game.save.arms[0].id == "awl" and Game.loadout_item(pl.cur).id == "awl", "탈출하면 총이 창고로 %s" % [Game.save.loadout])
	ok(int(Game.save.meds.get("medkit", 0)) == 1 and int(Game.save.parts.get("tick", 0)) >= 2, "기본 구급낭은 빼고 회복약, 부품 보관")
	# 다음 출격: 창고 총을 꺼낸다. 죽으면 잃는다.
	var w2 := fresh("raid")
	ok(Game.save.arms.is_empty() and w2.player.gun().id == "awl" or w2.player.guns.any(func(g): return g.id == "awl"), "창고 총을 들고 출격")
	Game.save.take = {}
	Game._fix_loadout()
	ok(Game.save.loadout.all(func(x): return x is String), "잃은 총은 장착 칸에서 기본 총으로")
	# 출격 규칙: 기본 지급 총(소총, 소음 권총)이 아닌 종류 이름은 장착할 수 없다.
	Game.save.loadout = ["awl", "swarm"]
	Game._fix_loadout()
	ok(Game.save.loadout == Game.BASIC, "기본 지급이 아닌 총은 창고에 있어야 장착 %s" % [Game.save.loadout])
	# 작업대 조립: 재료를 내고 일반 등급 총이 창고에 들어간다. 작업대 단계가 모자라면 못 만든다.
	Game.save.merge({"scrap": 100, "chip": 20, "core": 2, "bench": 0}, true)
	ok(Game.craft("hammer") < 0 and Game.save.arms.is_empty(), "작업대 단계가 모자라면 조립 불가")
	var u := Game.craft("swarm")
	var cc: Array = Game.craft_cost("swarm")
	ok(u > 0 and Game.find_arm(u).id == "swarm" and int(Game.find_arm(u).g) == 0 and Game.save.scrap == 100 - int(cc[0]), "조립하면 창고에 일반 등급 총")
	ok(Game.craft("longpole") < 0, "기본 지급 총은 조립하지 않음")
	Game.save.loadout = [u, "sparrow"]
	Game._fix_loadout()
	ok(int(Game.save.loadout[0]) == u and not Game.loadout_item(0).get("free", false), "조립한 총 장착")
	Game.save.arms.clear()
	# 바닥 표시: 꾸러미에서 가장 좋은 것은 등급 높은 총이다.
	var best := World.pile_best([{"t": "mat", "k": "scrap", "n": 3}, {"t": "gun", "item": {"id": "swarm", "g": 1, "tr": []}}, {"t": "gun", "item": {"id": "awl", "g": 3, "tr": []}}, {"t": "med", "k": "iv", "n": 1}])
	ok(best.t == "gun" and int(best.item.g) == 3, "꾸러미 대표는 가장 높은 등급 총")
	var bq := w2.drop_pile(w2.player.pos + Vector2(3, 0), [{"t": "gun", "item": {"id": "spark", "g": 2, "tr": []}}, {"t": "med", "k": "bandage", "n": 1}])
	ok(int(bq.g) == 2, "빛기둥 등급 %d" % int(bq.g))
	w2.swap_from(bq, 0)
	ok(int(bq.g) == 0 or int(bq.g) == -1 or bq.items[0].t == "gun", "바꿔 들면 꾸러미 표시가 다시 그려진다")
	Game.save = keep


func _test_lose() -> void:
	var w := fresh("raid")
	var g := w.grid
	for e in w.enemies.duplicate():
		e._die(true)
	w.enemies.clear()
	w.player.god = true
	var start := w.player.pos
	# 플레이어 옆 4~6 m의 빈 칸에 파수병을 둔다.
	var near_c := Vector2.ZERO
	var far_c := Vector2.ZERO
	for y in g.h:
		for x in g.w:
			var c := (Vector2(x, y) + Vector2(0.5, 0.5)) * Grid.CELL
			if g.at(Vector2i(x, y)) != 0:
				continue
			var dd := c.distance_to(start)
			if near_c == Vector2.ZERO and dd > 4.0 and dd < 6.0 and g.los(c, start):
				near_c = c
			if far_c == Vector2.ZERO and dd > 34.0 and not g.los(c, start) and g.path_len(start, c) < INF:
				far_c = c
	ok(near_c != Vector2.ZERO and far_c != Vector2.ZERO, "놓침 검사 자리 찾기")
	var s := w.spawn("sentry", near_c)
	var home0 := s.home
	s.face = near_c.direction_to(start)
	s.alert(start)
	ok(s.state == Enemy.S.COMBAT, "발견하면 전투")
	# 플레이어가 멀리 숨는다. 가만히 있으니 발소리도 없다.
	w.player.pos = far_c
	var seen_search := false
	var closest := INF
	var t := 0.0
	while t < 40.0 and not (seen_search and s.state == Enemy.S.PATROL):
		w._physics_process(DT)
		t += DT
		closest = minf(closest, s.pos.distance_to(far_c))
		if s.state == Enemy.S.SEARCH:
			seen_search = true
	ok(seen_search, "놓치면 수색으로 바뀐다")
	ok(s.state == Enemy.S.PATROL, "수색이 끝나면 순찰로 돌아간다 (%.0f초)" % t)
	ok(closest > 12.0, "숨은 곳을 모르고 곧장 오지 않는다 (가장 가까이 %.1f m)" % closest)
	ok(s.home.distance_to(home0) > 5.0, "다른 구역으로 옮겨 순찰한다")
	ok(s.home.distance_to(far_c) >= float(Game.rules.ai.roam_clear) - 0.01, "새 순찰 구역은 플레이어에게서 떨어져 있다")
	# 수색 중 발소리는 그쪽을 뒤지게 할 뿐, 바로 전투로 돌아가지 않는다.
	s._enter(Enemy.S.SEARCH)
	s.hear(s.pos + Vector2(8, 0), 10.0, false)
	ok(s.state == Enemy.S.SEARCH and s.patrol_to.distance_to(s.pos + Vector2(8, 0)) < 3.0, "수색 중 발소리는 그쪽을 뒤진다")
	# 전투 중 시야를 잃으면 먼 발소리로는 위치를 갱신하지 않는다.
	s.alert(start)
	s.sees = false
	var ls := s.last_seen
	s.hear(s.pos + Vector2(9, 0), 12.0, false)
	ok(s.last_seen == ls, "전투 중 먼 발소리는 위치를 알려 주지 않는다")
	s.hear(s.pos + Vector2(9, 0), 30.0, true)
	ok(s.last_seen.distance_to(s.pos + Vector2(9, 0)) < 0.01, "총성은 위치를 알려 준다")


func _test_housing() -> void:
	var s: Dictionary = Game.save
	s.merge({"scrap": 200, "chip": 30, "core": 5, "bench": 0, "armory": 0, "garden": 0, "store": 0, "stash": {}, "parts": {}, "season": 0, "layout": Housing.repair([])}, true)
	var lay: Array = s.layout
	ok(Game.house.grid[0] == 16 and Game.house.grid[1] == 16, "마당 16x16칸")
	ok(lay.size() == 4, "시작 배치는 시설 넷 %d" % lay.size())
	for p in lay:
		ok(Housing.fits(p, lay.filter(func(q): return q != p)), "시작 배치 겹침 " + p.id)
	ok(not Housing.fits({"id": "sandbag", "x": 7, "y": 7, "r": 0}, lay), "난로 위에는 못 놓음")
	ok(not Housing.fits({"id": "sandbag", "x": 16, "y": 0, "r": 0}, lay), "격자 밖에는 못 놓음")
	ok(not Housing.fits({"id": "sandbag", "x": 2, "y": 2, "r": 0}, lay), "시설 위에는 못 놓음")
	ok(Housing.size_of({"id": "shelf", "x": 0, "y": 0, "r": 1}) == Vector2i(2, 1), "돌리면 가로세로가 바뀜")
	# 모양: ㄱ자는 네 방향이 모두 다르고, 네 번 돌리면 제자리다.
	ok(Housing.turned("shelf_l", 0) == [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1)], "ㄱ자 선반 모양")
	ok(Housing.turned("crane_t", 4) == Housing.turned("crane_t", 0), "네 번 돌리면 제자리")
	var seen := {}
	for r in 4:
		var t := Housing.turned("crane_t", r)
		t.sort()
		seen[str(t)] = true
		ok(t.size() == 4, "ㅗ자는 언제나 네 칸")
	ok(seen.size() == 4, "ㅗ자의 네 방향은 모두 다름 %d" % seen.size())
	ok(Housing.size_of({"id": "shelf_i", "x": 0, "y": 0, "r": 1}) == Vector2i(1, 3), "ㅡ자를 돌리면 세로 세 칸")
	ok(not Housing.fits({"id": "shelf_i", "x": 14, "y": 0, "r": 0}, lay), "모양 일부가 격자 밖이면 못 놓음")
	ok(not Housing.touching({"id": "shelf_l", "x": 9, "y": 10, "r": 0}, {"id": "store", "x": 12, "y": 12, "r": 0}), "ㄱ자의 빈 모서리는 닿은 것이 아님")
	# 창고는 (12,12)~(14,14). 왼쪽 (11,12)에 세운 선반은 붙고, (10,12)는 떨어진다.
	var hp0 := Game.max_hp()
	var bag0 := Game.bag()
	lay.append({"id": "shelf", "x": 10, "y": 12, "r": 0})
	ok(Game.bag() == bag0, "떨어진 선반은 효과 없음")
	lay[4].x = 11
	ok(near(Game.bag(), bag0 + 2.0), "창고에 붙은 선반 가방 +2: %.0f" % (Game.bag() - bag0))
	ok(not Housing.touching({"id": "sandbag", "x": 11, "y": 11, "r": 0}, {"id": "store", "x": 12, "y": 12, "r": 0}), "모서리만 닿으면 안 붙음")
	lay.append({"id": "shelf", "x": 11, "y": 14, "r": 0})
	lay.append({"id": "shelf_l", "x": 12, "y": 10, "r": 0})
	lay.append({"id": "shelf", "x": 15, "y": 12, "r": 0})
	ok(near(Game.bag(), bag0 + 6.0), "모양이 달라도 선반은 세 개까지만: %.0f" % (Game.bag() - bag0))
	# 크레인은 부품이 있어야 만든다
	ok(not Housing.can_make("crane"), "수리공 부품 없이 크레인 불가")
	Game.bring_parts({"mender": 2, "sorter": 2, "tick": 4, "bulwark": 1})
	ok(Housing.can_make("crane"), "수리공 부품으로 크레인")
	var sc: int = s.scrap
	Housing.spend("crane")
	ok(s.scrap == sc - 8 and int(s.parts.mender) == 1, "크레인 재료 소모")
	lay.append({"id": "crane", "x": 12, "y": 4, "r": 0})
	ok(near(Game.max_hp(), hp0 + 10.0), "정비소에 붙은 크레인 체력 +10")
	# 발전기는 붙은 시설의 고철 비용을 줄인다
	var c0: int = Game.cost_of("bench")[0]
	lay.append({"id": "dynamo", "x": 4, "y": 1, "r": 0})
	ok(Game.cost_of("bench")[0] == int(ceilf(c0 * 0.75)), "발전기 할인 %d → %d" % [c0, Game.cost_of("bench")[0]])
	ok(Game.cost_of("armory")[0] == int(Game.rules.facilities.armory.cost[0][0]), "떨어진 시설은 할인 없음")

	# 시즌 1 배관: 발전기에서 정비소까지 배관을 이으면 정비소도 할인된다
	var base := Housing.repair([])
	var net := base.duplicate()
	net.append({"id": "dynamo", "x": 4, "y": 1, "r": 0})
	net.append({"id": "pipe_i", "x": 6, "y": 2, "r": 0})
	ok(Housing.discount("armory", net) == 0.0, "배관이 끊겨 있으면 정비소 할인 없음")
	net.append({"id": "pipe_i", "x": 9, "y": 2, "r": 0})
	ok(near(Housing.discount("armory", net), 0.25), "배관으로 이어진 정비소 할인")
	s.season = 1
	ok(Housing.discount("armory", net) == 0.0, "배관 시즌이 아니면 배관은 잇지 않음")
	# 시즌 2 과부하: 발전기에 닿은 선반은 두 배
	var ov := base.duplicate()
	ov.append({"id": "dynamo", "x": 10, "y": 12, "r": 0})
	ov.append({"id": "shelf", "x": 11, "y": 14, "r": 0})
	ok(near(Housing.bonus(ov).bag, 4.0), "과부하 시즌: 발전기에 닿은 선반 가방 +4")
	s.season = 0
	ok(near(Housing.bonus(ov).bag, 2.0), "같은 배치도 시즌 1에는 가방 +2")
	# 시즌 3 정리 정돈: 같은 무리끼리 붙으면 1.5배
	var cl := base.duplicate()
	cl.append({"id": "shelf", "x": 11, "y": 12, "r": 0})
	cl.append({"id": "shelf", "x": 11, "y": 14, "r": 0})
	s.season = 2
	ok(near(Housing.bonus(cl).bag, 6.0), "정리 정돈 시즌: 붙은 선반 둘 가방 +6")
	s.season = 0
	ok(near(Housing.bonus(cl).bag, 4.0), "같은 배치도 시즌 1에는 가방 +4")
	# 시즌마다 만들 수 있는 모양이 다르다. 장식은 언제나 된다.
	ok(not Housing.can_make("shelf_l") and Housing.can_make("pipe_i"), "시즌 1: ㄱ자 선반은 못 만들고 배관은 됨")
	s.season = 1
	ok(Housing.can_make("shelf_l") and not Housing.can_make("pipe_i"), "시즌 2: ㄱ자 선반은 되고 배관은 안 됨")
	ok(Housing.can_make("sandbag"), "장식은 시즌과 상관없음")
	s.season = 0
	# 놓기 전에 효과 변화를 알려 준다
	ok(Housing.gain({"id": "shelf", "x": 11, "y": 12, "r": 0}, base) == "가방 +2", "놓기 전 효과 미리보기: " + Housing.gain({"id": "shelf", "x": 11, "y": 12, "r": 0}, base))
	ok(Housing.gain({"id": "dynamo", "x": 4, "y": 1, "r": 0}, base).contains("작업대 올리기 고철 -25%"), "발전기 미리보기")
	# 깨진 저장은 고쳐진다
	var bad := Housing.repair([{"id": "bench", "x": 1, "y": 1, "r": 0}, {"id": "lamp", "x": 2, "y": 2, "r": 0}, {"id": "nope", "x": 0, "y": 0}, "x"])
	ok(bad.size() == 4 and Housing.placed("lamp", bad) == 0, "겹친 물건과 모르는 물건은 빠지고 시설은 채워짐")
	# 화면: 꾸미기에서 집고 돌리고 놓고 보관한다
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
	h._take("pipe_l")
	for k in 4:
		h._tool("rotate")
	ok(int(h.held.r) == 0, "돌리기 네 번이면 제자리")
	h._tool("rotate")
	ok(int(h.held.r) == 1, "돌리기는 90도씩")
	h._cancel()
	h._pick_at(Vector2i(2, 2))
	ok(h.held.id == "bench", "시설 집기")
	h._stash()
	ok(Housing.placed("bench", s.layout) == 1, "시설은 보관되지 않음")
	h.held.x = 6
	h.held.y = 6
	ok(not h._drop(), "겹치는 곳에 시설 못 놓음")
	h._cancel()
	ok(Housing.placed("bench", s.layout) == 1 and h.held.is_empty(), "취소하면 제자리")
	h._next_season()
	ok(int(s.season) == 1 and s.layout.size() == 5, "시즌을 넘겨도 배치는 그대로")
	s.season = 0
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


## 적이 얼마나 위협적인가. 플레이어가 쏘지 않고 가만히 서 있거나 옆으로 걷기만 할 때
## 체력 100을 잃기까지 몇 초가 걸리는지 잰다(구급낭은 쓰지 않는다). 60초를 넘기면 60으로 적는다.
## 레이더(사람 AI)의 위협도와, 총마다 레이더를 쓰러뜨리는 데 드는 이론 시간.
func _raider_checks() -> void:
	var w := fresh("raid")
	for e in w.enemies.duplicate():
		e._die(true)
	w.enemies.clear()
	w.raider_queue.clear()
	var c := w.player.pos
	var r := w.spawn_raider(c + Vector2(30, 0), "swarm")
	ok(r is Raider and r.gun.id == "swarm" and r.callsign != "", "레이더 생성")
	ok(w.raiders().size() == 1, "레이더 목록")
	# 대인 배율: 같은 탄이라도 사람에게는 총마다 다르게 들어간다.
	var hp0 := r.hp
	r.take(Gun.new("sparrow").hit_data(), Vector2.RIGHT)
	var a := hp0 - r.hp
	hp0 = r.hp
	r.dash_t = 0.0
	r.take(Gun.new("spark").hit_data(), Vector2.RIGHT)
	var b := hp0 - r.hp
	ok(near(a, 16.0 * 1.3, 0.1) and near(b, 7.0 * 0.4, 0.1), "대인 배율 %.1f %.1f" % [a, b])
	# 쓰러지면 가방과 든 총이 바닥 꾸러미로 남는다. 다가가서 골라 줍는다.
	r.bag = {"scrap": 5, "chip": 2, "core": 1}
	var n := w.piles.size()
	r.dash_t = 0.0
	r.take({"dmg": 999.0}, Vector2.RIGHT)
	ok(r.state == Enemy.S.DEAD and w.piles.size() == n + 1 and w.piles[-1].bag, "레이더 가방 떨어짐")
	ok(w.piles[-1].items.any(func(e): return e.t == "gun" and e.item.id == r.gun.id), "레이더 총 떨어짐")
	ok(int(w.kills.get("raider", 0)) == 1 and w.raider_log.down == 1, "레이더 처치 기록")
	var before: int = w.player.bag.scrap
	w.player.pos = w.piles[-1].p
	ok(w.near_pile() == w.piles[-1], "꾸러미 곁")
	w.pick_all(w.piles[-1])
	ok(w.player.bag.scrap == before + 7 and w.player.bag.core >= 1 and w.player.spare.size() == 1, "가방 줍기 %d" % (w.player.bag.scrap - before))
	# 기계는 레이더도 침입자로 본다. 파수병과 레이더를 마주 세우면 서로 쏜다.
	var w2 := fresh("raid")
	for e in w2.enemies.duplicate():
		e._die(true)
	w2.enemies.clear()
	w2.raider_queue.clear()
	var far := w2.player.pos + Vector2(40, 0)
	var spots: Array = []
	for y in w2.grid.h:
		for x in w2.grid.w:
			var q := w2.grid.center(Vector2i(x, y))
			if w2.grid.at(Vector2i(x, y)) == 0 and q.distance_to(w2.player.pos) > 40.0:
				var q2 := q + Vector2(9, 0)
				if w2.grid.at(w2.grid.cell(q2)) == 0 and w2.grid.los(q, q2):
					spots.append(q)
		if spots.size() > 0:
			break
	ok(spots.size() > 0, "맞대결 자리")
	if spots.size() > 0:
		var p0: Vector2 = spots[0]
		var s := w2.spawn("sentry", p0)
		var r2 := w2.spawn_raider(p0 + Vector2(9, 0), "longpole")
		s.face = Vector2.RIGHT
		r2.face = Vector2.LEFT
		w2.player.god = true
		for i in int(20.0 / DT):
			w2._physics_process(DT)
		ok(s.target() == r2 or s.state == Enemy.S.DEAD, "파수병이 레이더를 상대")
		ok(r2.hp < float(r2.d.hp) or r2.state == Enemy.S.DEAD, "파수병 탄이 레이더에게 맞음 s=%s hp=%.0f/%s st=%s d=%.1f" % [s.state, r2.hp, r2.d.hp, r2.state, s.pos.distance_to(r2.pos)])
		ok(s.hp < float(s.d.hp) or s.state == Enemy.S.DEAD, "레이더 탄이 파수병에게 맞음")
	# 레이더는 상자를 열고, 시간이 되면 탈출구로 간다.
	var w3 := fresh("raid")
	for e in w3.enemies.duplicate():
		e._die(true)
	w3.enemies.clear()
	w3.raider_queue.clear()
	w3.player.god = true
	w3.player.pos = Vector2(-50, -50)
	var r3 := w3.spawn_raider(w3.grid.find("P")[1], "sparrow")
	r3.want = 2
	var t := 0.0
	while t < 200.0 and not r3.gone and r3.state != Enemy.S.DEAD:
		w3._physics_process(DT)
		t += DT
	ok(r3.opened >= 2, "레이더가 상자를 엶 %d" % r3.opened)
	ok(r3.gone and w3.raider_log.out == 1, "레이더가 탈출 %.0f초" % t)


func _duel() -> void:
	var out := {"raider": [], "player": []}
	for gid in ["swarm", "sparrow", "longpole", "hammer", "spark", "awl"]:
		var row := {"gun": gid}
		for how in ["stand", "strafe"]:
			var sum := 0.0
			var dead := 0
			for i in 6:
				seed(700 + i)
				var w := fresh("range")
				for e in w.enemies.duplicate():
					e._die(true)
				w.enemies.clear()
				var pl := w.player
				pl.god = false
				var c := pl.pos
				var r := w.spawn_raider(c + Vector2.UP * 10.0, gid)
				r.face = r.pos.direction_to(c)
				var t := 0.0
				while t < 40.0 and not pl.dead:
					pl.cmd.fire = false
					pl.cmd.move = Vector2.ZERO if how == "stand" else Vector2(1, 0).rotated(t * 0.9) * 0.6
					w._physics_process(DT)
					t += DT
				sum += t
				dead += 1 if pl.dead else 0
			row[how] = snappedf(sum / 6.0, 0.1)
		print("레이더(%s)\t가만히 %.1f초\t걷기 %.1f초" % [Game.guns[gid].name, row.stand, row.strafe])
		out.raider.append(row)
		await get_tree().process_frame
	var hp: float = Game.foes.raider.hp
	for gid in Game.guns:
		var g: Dictionary = Game.guns[gid]
		var per: float = float(g.dmg) * float(g.bio) * float(g.pellets)
		var hits := ceili(hp / per)
		var t: float = float(hits - 1) / float(g.rps) + float(g.get("charge", 0.0)) * hits
		print("%s(%s)\t대인 배율 %.2f\t한 발 %.1f\t%d발\t최소 %.2f초" % [g.name, g["class"], float(g.bio), per, hits, t])
		out.player.append({"gun": gid, "class": g["class"], "bio": g.bio, "hits": hits, "t": snappedf(t, 0.01)})
	FileAccess.open("res://tests/duel.json", FileAccess.WRITE).store_string(JSON.stringify(out, " "))


func _stand() -> void:
	var groups := [["sentry"], ["sentry", "sentry"], ["tick", "tick", "tick"], ["bulwark"], ["stake"], ["kite", "sentry"], ["bulwark", "sentry"], ["mender", "sentry", "sentry"], ["sentry", "sentry", "tick", "tick", "tick"]]
	var out := []
	for gset in groups:
		var row := {"group": "+".join(gset)}
		for how in ["stand", "strafe"]:
			var sum := 0.0
			var dmg := 0.0
			for i in 4:
				seed(500 + i)
				var w := fresh("range")
				for e in w.enemies.duplicate():
					e._die(true)
				w.enemies.clear()
				var pl := w.player
				pl.god = false  # 사격장은 원래 무적이다.
				var c := pl.pos
				for k in gset.size():
					var at := c + Vector2.UP.rotated(-0.5 + k * 0.5) * 9.0
					var e := w.spawn(gset[k], at)
					e.face = at.direction_to(c)
					e.alert(c)
				var t := 0.0
				while t < 60.0 and not pl.dead and pl.hp > 0.0:
					pl.cmd.fire = false
					pl.cmd.move = Vector2.ZERO if how == "stand" else Vector2(1, 0).rotated(t * 0.9) * 0.6
					w._physics_process(DT)
					t += DT
				sum += t
				dmg += 100.0 - pl.hp
			row[how] = snappedf(sum / 4.0, 0.1)
			row[how + "_dps"] = snappedf(dmg / maxf(0.1, sum), 0.1)
		print("%s\t가만히 %.1f초 (초당 %.1f)\t걷기 %.1f초 (초당 %.1f)" % [row.group, row.stand, row.stand_dps, row.strafe, row.strafe_dps])
		out.append(row)
		await get_tree().process_frame
	FileAccess.open("res://tests/stand.json", FileAccess.WRITE).store_string(JSON.stringify(out, " "))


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
	_shift(scenes, 1, 2)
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


## 장면 좌표는 옛 맵의 보스 홀 기준이다. 홀이 옮겨 간 만큼 민다.
func _shift(scenes: Array, at: int, foes: int) -> void:
	var o: Vector2 = Grid.new("res://data/map_yard.txt").find("X")[0] - Vector2(53, 29)
	for sc in scenes:
		sc[at] += o
		for f in sc[foes]:
			f[1] += o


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
	Game.save.season = 0
	# 시즌 1(배관) 배치: 발전기에서 배관을 이어 정비소까지 할인, 모양이 다른 선반들이 창고를 감싼다.
	Game.save.layout.append_array([
		{"id": "dynamo", "x": 4, "y": 1, "r": 0}, {"id": "pipe_i", "x": 6, "y": 2, "r": 0}, {"id": "pipe_i", "x": 9, "y": 2, "r": 0},
		{"id": "crane_t", "x": 12, "y": 4, "r": 0}, {"id": "shelf_i", "x": 12, "y": 11, "r": 0}, {"id": "shelf", "x": 11, "y": 14, "r": 0},
		{"id": "shelf_l", "x": 10, "y": 12, "r": 0}, {"id": "fan_i", "x": 4, "y": 13, "r": 0}, {"id": "fan", "x": 2, "y": 11, "r": 0},
		{"id": "lamp", "x": 0, "y": 5, "r": 0}, {"id": "lamp", "x": 15, "y": 0, "r": 0}, {"id": "shield", "x": 6, "y": 15, "r": 0},
		{"id": "pot", "x": 10, "y": 7, "r": 0}, {"id": "mast", "x": 15, "y": 6, "r": 0},
		{"id": "sandbag", "x": 0, "y": 6, "r": 0}, {"id": "sandbag", "x": 0, "y": 7, "r": 0}, {"id": "pipe_l", "x": 5, "y": 9, "r": 1}])
	Game.save.layout = Housing.repair(Game.save.layout)
	var hm: Home = main.home({})
	await _wait(0.8)
	await _snap(dir, "1_home")
	hm.set_edit(true)
	await _wait(1.2)
	await _snap(dir, "1_home_edit")
	hm._take("crane")
	hm.held.x = 10
	hm.held.y = 0
	hm.held.r = 0
	hm._after_held()
	await _wait(0.3)
	await _snap(dir, "1_home_hold")
	hm.held.x = 6
	hm.held.y = 6
	hm._after_held()
	await _wait(0.2)
	await _snap(dir, "1_home_bad")
	hm._cancel()
	# 시즌 2(과부하): 같은 배치에 ㄴ자 배전함을 선반 옆에 대면 그 선반의 효과가 두 배가 된다.
	hm._next_season()
	hm._take("dynamo_l")
	hm.held.x = 12
	hm.held.y = 9
	hm.held.r = 0
	hm._after_held()
	await _wait(0.4)
	await _snap(dir, "1_home_season2")
	hm._cancel()
	Game.save.season = 0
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
	# 구르기를 느리게 돌려 동작을 몇 장 찍는다.
	var rw: World = main.world
	rw.hud.demo = true
	rw.player.cmd.move = World.screen_to_map(Vector2(1, 0))
	await _wait(0.3)
	Engine.time_scale = 0.1
	rw.player.cmd.dash = true
	for k in 5:
		await _wait(0.09)
		await _snap(dir, "3_roll_%d" % k)
	Engine.time_scale = 1.0
	rw.player.cmd.move = Vector2.ZERO
	rw.hud.demo = false
	await _wait(0.5)
	# 장면별로 적을 배치해 실제 전투를 찍는다.
	var scenes := [
		["4_sentry", ["longpole", "sparrow"], Vector2(50, 42), [["sentry", Vector2(52, 33)], ["sentry", Vector2(44, 34)]], 0.75],
		["5_bulwark", ["hammer", "swarm"], Vector2(48, 38), [["bulwark", Vector2(48, 29)]], 0.6],
		["6_ticks", ["swarm", "hammer"], Vector2(47, 40), [["tick", Vector2(40, 33)], ["tick", Vector2(43, 31)], ["tick", Vector2(51, 31)], ["tick", Vector2(54, 34)]], 0.5],
		["7_stake", ["awl", "spark"], Vector2(46, 41), [["stake", Vector2(46, 27)], ["mender", Vector2(50, 27)]], 0.5],
		["8_kite", ["spark", "awl"], Vector2(50, 40), [["kite", Vector2(53, 34)], ["sentry", Vector2(45, 32)]], 0.6],
		["9_boss", ["longpole", "sparrow"], Vector2(52, 38), [], 1.6]]
	_shift(scenes, 2, 3)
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
	# 다른 레이더와 마주친 장면. 파수병이 레이더를 노리는 사이에 끼어든다.
	seed(5)
	Game.save.loadout = ["swarm", "hammer"]
	var rw2: World = main.start("raid")
	rw2.raider_queue.clear()
	rw2.hud.demo = true
	rw2.player.god = true
	for e in rw2.enemies:
		e._die(true)
	var at: Vector2 = scenes[0][2]
	rw2.player.pos = at
	rw2.player.bag = {"scrap": 9, "chip": 2, "core": 0, "fuse": 0}
	rw2.cam_at = at
	rw2.toast_t = 0
	var rv := rw2.spawn_raider(scenes[0][3][1][1], "longpole")
	var sn := rw2.spawn("sentry", scenes[0][3][0][1])
	sn.foe = rv
	sn.face = sn.pos.direction_to(rv.pos)
	sn.alert(rv.pos)
	rv.face = rv.pos.direction_to(sn.pos)
	var rb := Bot.new(rw2)
	var rt := 0.0
	var rk := 0
	while rt < 4.4:
		rb.tick(get_physics_process_delta_time())
		if rt < 1.2:
			rw2.player.cmd.fire = false
		await get_tree().physics_frame
		rt += get_physics_process_delta_time()
		if rt > 0.6 + rk * 0.5 and rk < 7:
			await _snap(dir, "12_raider_" + str(rk))
			rk += 1
	# 이동 장면과 일시정지
	var w: World = main.start("raid")
	w.hud.demo = true
	await _wait(1.2)
	await _snap(dir, "10_start")
	w.hud._pause(true)
	await _wait(0.2)
	await _snap(dir, "11_pause")
	w.hud._pause(false)
	# 인벤토리: 상자에서 나온 꾸러미, 총 비교, 가방 창
	for e in w.enemies.duplicate():
		e._die(true)
	w.raider_queue.clear()
	w.player.god = true
	w.player.bag = {"scrap": 14, "chip": 5, "core": 1, "fuse": 0}
	w.player.parts = {"sentry": 1}
	w.player.meds = {"medkit": 2, "bandage": 3}
	w.player.refresh_quick()
	for q in w.piles.duplicate():
		q.items.clear()
		w._tidy(q)
	w.texts.clear()
	w.drop_pile(w.player.pos + Vector2(0.6, 0.3), [{"t": "gun", "item": {"id": "swarm", "g": 3, "tr": ["mag", "grip"]}},
		{"t": "med", "k": "iv", "n": 1}, {"t": "mat", "k": "scrap", "n": 8}, {"t": "part", "k": "tick", "n": 2},
		{"t": "gun", "item": {"id": "longpole", "g": 1, "tr": ["quick"]}}])
	await _wait(0.4)
	await _snap(dir, "13_pile")
	w.hud.bagp.sel = 0
	await _wait(0.3)
	await _snap(dir, "13_pile_gun")
	w.swap_from(w.piles[-1], 0)
	w.player.spare = [{"id": "awl", "g": 2, "tr": ["barrel"]}]
	w.player.pos += Vector2(6, 0)
	w.cam_at = w.player.pos
	w.hud.bagp.toggle_bag()
	await _wait(0.4)
	await _snap(dir, "14_bag")
	# 바닥의 등급 총: 등급마다 빛기둥 색과 높이가 다르다.
	w.hud.bagp.toggle_bag()
	var bp: Vector2 = w.player.pos
	for k in 4:
		w.drop_pile(bp + Vector2(-4.5 + 3.0 * k, -3.5), [{"t": "gun", "item": {"id": Game.GUN_ORDER[k + 1], "g": k, "tr": []}}])
	w.drop_pile(bp + Vector2(4.0, 2.5), [{"t": "med", "k": "iv", "n": 1}])
	w.drop_pile(bp + Vector2(-4.0, 2.5), [{"t": "part", "k": "sentry", "n": 1}])
	await _wait(0.6)
	await _snap(dir, "13_beams")
	# 거점: 창고에 쌓인 등급 총과 챙길 회복약
	Game.save.arms = [{"id": "swarm", "g": 3, "tr": ["mag", "grip"], "u": 1}, {"id": "awl", "g": 2, "tr": ["barrel"], "u": 2},
		{"id": "longpole", "g": 1, "tr": ["quick"], "u": 3}, {"id": "hammer", "g": 1, "tr": ["light"], "u": 4}]
	Game.save.uid = 5
	Game.save.meds = {"bandage": 4, "iv": 1, "stim": 2}
	Game.save.take = {"bandage": 2}
	Game.save.loadout = [1, "sparrow"]
	var ha: Home = main.home({})
	await _wait(1.0)
	await _snap(dir, "15_home_arms")
	Game.save.bench = 2
	Game.save.scrap = 40
	Game.save.chip = 6
	ha._pick_slot(0)
	ha._pick_gun(2)
	await _wait(0.6)
	await _snap(dir, "16_armory")
	Game.save.arms = []
	Game.save.meds = {}
	Game.save.take = {}
	Game.save.loadout = ["longpole", "sparrow"]
