class_name Hud
extends Control
## 전투 화면. 왼손 이동 스틱, 오른손 조준 겸 발사 스틱, 버튼 네 개.
## PC에서는 WASD와 마우스로도 조작한다.

const INK := Ui.INK
const CREAM := Ui.IVORY
const AMBER := Color("ffc53d")
const TEAL := Ui.TEAL
const GREEN := Ui.GREEN
const RED := Ui.RED
const GREY := Ui.STONE
const STICK := 86.0
const HEIGHTS := {"tick": 1.1, "sentry": 2.2, "bulwark": 2.4, "kite": 2.6, "stake": 2.1, "mender": 1.7, "sorter": 3.6, "raider": 2.1}
## 다른 레이더의 표시 색. 기계의 붉은색과 겹치지 않게 한다.
const RIVAL := Color("ff7ab6")
const CLASS_COL := {"대인": Color("ff7ab6"), "범용": Color("f3ead2"), "대기계": Color("5fe3d0")}

signal quit

var world: World
var left_id := -1
var right_id := -1
var left_o := Vector2.ZERO
var right_o := Vector2.ZERO
var left_v := Vector2.ZERO
var right_v := Vector2.ZERO
var touch := false
var mouse_down := false
var taps := {}
var held_btn := {}
var mini: Control
var map_tex: ImageTexture
var pause: PanelContainer
## 테스트 봇이 조작 중이면 입력을 읽지 않고 스틱 그림만 봇의 명령을 따라간다.
var demo := false
var plates := {}
var boss_on := false
var bagp: BagPanel


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	touch = OS.has_feature("mobile")
	mini = Control.new()
	mini.clip_contents = true
	mini.size = Vector2(168, 168)
	mini.texture_filter = TEXTURE_FILTER_NEAREST
	mini.mouse_filter = MOUSE_FILTER_IGNORE
	mini.draw.connect(_draw_mini)
	add_child(mini)
	mini.visible = world.mode == "raid"
	var img := Image.create(world.grid.w, world.grid.h, false, Image.FORMAT_RGBA8)
	for y in world.grid.h:
		for x in world.grid.w:
			var k := world.grid.at(Vector2i(x, y))
			img.set_pixel(x, y, Color("8fa09a") if k == Grid.WALL else (Color("57655f") if k == Grid.LOW else Color("232d30")))
	map_tex = ImageTexture.create_from_image(img)
	if world.mode == "raid":
		bagp = BagPanel.new()
		bagp.world = world
		add_child(bagp)
	_build_pause()


func _build_pause() -> void:
	pause = PanelContainer.new()
	pause.add_theme_stylebox_override("panel", Ui.panel(Color(Ui.PLATE, 0.98), 22, 28))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	pause.add_child(v)
	v.add_child(Ui.label("잠시 멈춤", 30, CREAM, true))
	v.add_child(Ui.label("포기하면 들고 온 총과 가방 안의 물건을 모두 잃습니다.", 18, GREY))
	var a := Ui.button("계속하기", Ui.MUSTARD)
	a.pressed.connect(func(): _pause(false))
	v.add_child(a)
	var b := Ui.button("레이드 포기", Color("8a3d2c"))
	b.pressed.connect(func(): quit.emit())
	v.add_child(b)
	add_child(pause)
	pause.process_mode = Node.PROCESS_MODE_ALWAYS
	pause.visible = false


func _pause(on: bool) -> void:
	get_tree().paused = on
	pause.visible = on
	if on:
		pause.position = (size - pause.get_combined_minimum_size()) / 2
	left_id = -1
	right_id = -1
	left_v = Vector2.ZERO
	right_v = Vector2.ZERO
	mouse_down = false


func stick_home() -> Vector2:
	return Vector2(size.x - 186, size.y - 164)


func left_home() -> Vector2:
	return Vector2(178, size.y - 164)


func buttons() -> Dictionary:
	var c := stick_home()
	var out := {}
	for b in [["dash", 172, 46], ["reload", 205, 34], ["heal", 232, 32], ["heal2", 257, 32], ["swap", 284, 40]]:
		out[b[0]] = [c + Vector2.RIGHT.rotated(deg_to_rad(b[1])) * 178.0, float(b[2])]
	out["pause"] = [Vector2(size.x - 214, 38), 22.0]
	if world.mode == "raid":
		out["bag"] = [Vector2(size.x - 268, 38), 22.0]
	return out


func _hit_button(p: Vector2) -> String:
	var bs := buttons()
	for k in bs:
		if p.distance_to(bs[k][0]) < bs[k][1] + 8.0:
			return k
	return ""


func _press(k: String) -> void:
	held_btn[k] = 0.15
	if k == "pause":
		if world.mode == "raid":
			_pause(true)
		else:
			quit.emit()
	elif k == "bag":
		if bagp:
			bagp.toggle_bag()
	elif k == "take":
		if bagp:
			bagp.take_all()
	else:
		taps[k] = true


func _input(e: InputEvent) -> void:
	if demo or get_tree().paused or world.over:
		return
	# 가방 창 위를 누르면 창의 단추만 눌리고 조준이나 발사는 하지 않는다.
	if bagp and bagp.visible and (e is InputEventMouseButton or e is InputEventScreenTouch) and e.pressed and bagp.get_global_rect().has_point(e.position):
		return
	if e is InputEventScreenTouch:
		touch = true
		_touch(e)
	elif e is InputEventScreenDrag:
		if e.index == left_id:
			left_v = ((e.position - left_o) / STICK).limit_length(1.0)
		elif e.index == right_id:
			right_v = ((e.position - right_o) / STICK).limit_length(1.0)
	elif e.device == InputEvent.DEVICE_ID_EMULATION or left_id >= 0 or right_id >= 0:
		# 화면을 만지는 동안에는 마우스와 키보드가 조작을 빼앗지 않는다.
		return
	elif e is InputEventMouseButton:
		touch = false
		if e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				var k := _hit_button(e.position)
				if k != "":
					_press(k)
					return
			mouse_down = e.pressed and not (world.mode == "range" and e.position.x < 270 and e.position.y < 500)
	elif e is InputEventMouseMotion:
		if e.relative.length() > 2.0:
			touch = false
	elif e is InputEventKey and e.pressed and not e.echo:
		touch = false
		match e.physical_keycode:
			KEY_SPACE: _press("dash")
			KEY_R: _press("reload")
			KEY_Q: _press("swap")
			KEY_F: _press("heal")
			KEY_G: _press("heal2")
			KEY_TAB, KEY_I: _press("bag")
			KEY_E: _press("take")
			KEY_ESCAPE: _press("pause")


func _touch(e: InputEventScreenTouch) -> void:
	if e.pressed:
		var k := _hit_button(e.position)
		if k != "":
			_press(k)
		elif e.position.x < size.x * 0.45:
			if left_id < 0 and e.position.y > size.y * 0.3:
				left_id = e.index
				left_o = e.position
				left_v = Vector2.ZERO
		elif right_id < 0 and e.position.y > size.y * 0.3:
			right_id = e.index
			right_o = e.position if e.position.distance_to(stick_home()) > STICK else stick_home()
			right_v = (e.position - right_o) / STICK
	elif e.index == left_id:
		left_id = -1
		left_v = Vector2.ZERO
	elif e.index == right_id:
		right_id = -1
		right_v = Vector2.ZERO


func fill(cmd: Dictionary) -> void:
	for k in taps:
		cmd[k] = true
	taps.clear()
	if demo:
		return
	if touch:
		# 절반 이하로 밀면 조용히 걷는다.
		cmd.move = World.screen_to_map(left_v) if left_v.length() > 0.15 else Vector2.ZERO
		cmd.cursor = null
		cmd.aim = World.screen_to_map(right_v) if right_v.length() > 0.25 else Vector2.ZERO
		cmd.fire = right_v.length() > 0.6
	else:
		var m := Vector2(
			float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
			float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
		cmd.move = World.screen_to_map(m.normalized()) * (0.5 if Input.is_physical_key_pressed(KEY_SHIFT) else 1.0)
		cmd.cursor = get_viewport().get_mouse_position()
		cmd.aim = world.mouse_aim(cmd.cursor)
		cmd.fire = mouse_down


func _process(dt: float) -> void:
	for k in held_btn:
		held_btn[k] = maxf(0.0, held_btn[k] - dt)
	mini.position = Vector2(size.x - 184, 16)
	queue_redraw()
	mini.queue_redraw()


# ---------- 그리기 ----------

func _plate(r: Rect2, tag := Color.TRANSPARENT, a := 0.8, cut := 12) -> void:
	var k := [tag, a, cut]
	if not plates.has(k):
		var s := Ui.panel(Color(Ui.PLATE, a), cut, 0)
		if tag.a > 0.0:
			s.border_width_left = 5
			s.border_color = tag
		plates[k] = s
	draw_style_box(plates[k], r)


func _bold(p: Vector2, s: String, sz: int, c: Color, align := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0) -> void:
	draw_string(Game.bold, p, s, align, w, sz, c)


func _text(p: Vector2, s: String, sz: int, c: Color, align := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0, outline := 5) -> void:
	if outline > 0:
		draw_string_outline(Game.font, p, s, align, w, sz, outline, Color(INK, 0.85 * c.a))
	draw_string(Game.font, p, s, align, w, sz, c)


func _ctext(p: Vector2, s: String, sz: int, c: Color, outline := 5) -> void:
	_text(p - Vector2(380, 0), s, sz, c, HORIZONTAL_ALIGNMENT_CENTER, 760.0, outline)


## 아이콘이 있으면 그리고 true, 없으면 false. at은 가운데다.
func _pic(id: String, at: Vector2, sz: float, c: Color) -> bool:
	var t := Art.tex("ui/" + id)
	if t:
		draw_texture_rect(t, Rect2(at - Vector2(sz, sz) / 2, Vector2(sz, sz)), false, c)
	return t != null


func _bar(r: Rect2, v: float, c: Color, bg := Color(0.06, 0.09, 0.1, 0.8)) -> void:
	draw_rect(r.grow(2), bg)
	draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(v, 0, 1), r.size.y)), c)


func _ring(p: Vector2, r: float, v: float, c: Color, w: float) -> void:
	draw_arc(p, r, 0, TAU, 40, Color(INK, 0.7), w + 3, true)
	if v > 0.0:
		draw_arc(p, r, -PI / 2, -PI / 2 + TAU * v, 40, c, w, true)


func _arrow(p: Vector2, a: float, r: float, c: Color) -> void:
	draw_colored_polygon(PackedVector2Array([p + Vector2(r, 0).rotated(a), p + Vector2(-r * 0.7, r * 0.75).rotated(a), p + Vector2(-r * 0.7, -r * 0.75).rotated(a)]), c)


func _sp(p: Vector2, y: float) -> Vector2:
	return world.cam.unproject_position(Vector3(p.x, y, p.y))


func _edge(to: Vector2, box: Rect2) -> Vector2:
	var v := (to - world.player.pos).rotated(World.CAM_YAW).normalized()
	return (size / 2 + v * 900.0).clamp(box.position, box.end)


## 엄지와 미니맵이 가리는 곳에는 표시를 두지 않는다.
func _clear_of_thumbs(q: Vector2) -> Vector2:
	if q.y > size.y - 410:
		if q.x > size.x - 430:
			q.y = size.y - 425
		elif q.x > size.x - 520:
			q.x = size.x - 520
	if q.x < 380 and q.y > size.y - 270:
		q.x = 380
	if q.x > size.x - 340 and q.y < 220:
		q.y = 220
	if q.x < 420 and q.y < 150:
		q.y = 150
	return _clear_of_top(q)


## 가운데 위의 시간과 보스 정보 아래로 내린다.
func _clear_of_top(q: Vector2) -> Vector2:
	if absf(q.x - size.x / 2) < 340 and q.y < 170 and boss_on:
		q.y = 172
	# 알림 글자가 떠 있는 동안에는 그 아래로 내린다.
	var ty := 186.0 if boss_on else 140.0
	if world.toast_t > 0.0 and absf(q.x - size.x / 2) < 300 and absf(q.y - ty) < 30:
		q.y = ty + 34
	return q


## 보스 정보 판에 가리는 글자를 판 바로 아래로 내린다.
func _below_boss(p: Vector2, y: float) -> Vector2:
	return Vector2(p.x, maxf(p.y, y)) if boss_on and absf(p.x - size.x / 2) < 300 else p


func _draw() -> void:
	if world == null or world.player == null or size.x < 100.0:
		return
	var pl := world.player
	boss_on = world.enemies.any(func(e): return e.kind == "sorter" and e.shown and e.state == Enemy.S.COMBAT)
	_pings()
	_objects()
	_foes()
	for t in world.texts:
		var a := clampf((0.9 - t.t) * 3.0, 0, 1)
		_ctext(_below_boss(_sp(t.p, 2.2) + Vector2(t.o, -46.0 * sqrt(t.t)), 172.0), t.s, t.size, Color(t.c, a))
	_player_marks(pl)
	var low := pl.hp < pl.hp_max * 0.3
	if pl.hurt_t > 0.0 or low:
		var a := maxf(pl.hurt_t * 0.6, 0.12 if low else 0.0)
		for i in 6:
			draw_rect(Rect2(Vector2.ZERO, size).grow(-i * 9.0), Color(RED, a * (1.0 - i / 6.0)), false, 9.0)
	_status(pl)
	for e in world.enemies:
		if e.kind == "sorter" and e.shown and e.state == Enemy.S.COMBAT:
			_boss_bar(e)
	_controls(pl)
	if world.toast_t > 0.0:
		_ctext(Vector2(size.x / 2, 186 if boss_on else 140), world.toast, 26, Color(CREAM, minf(1.0, world.toast_t)), 8)


func _pings() -> void:
	for g in world.pings:
		var t: float = g.t / 0.5
		var pts := PackedVector2Array()
		for i in 49:
			pts.append(_sp(g.p + Vector2.RIGHT.rotated(TAU * i / 48) * g.r * sqrt(t), 0.1))
		draw_polyline(pts, Color(CREAM, 0.22 * (1.0 - t)), 2.0, true)


func _objects() -> void:
	for c in world.crates:
		if not c.open and c.t > 0.0:
			_ring(_sp(c.p, 1.2), 24, c.t, AMBER, 6)
	var last := Vector2(-999, -999)
	for x in world.exits:
		var p := _sp(x.p, 2.8)
		var col := AMBER if x.id == "lift" else GREEN
		if Rect2(Vector2.ZERO, size).grow(-30).has_point(p):
			if x.on:
				_ring(p, 30, x.t, col, 8)
			_pic("hud_" + x.id, p, 30, col)
			_ctext(p + Vector2(0, -44), x.d.name, 20, col)
			if not x.on:
				var msg := "올라서면 작동"
				if x.d.need != "":
					msg = "퓨즈로 작동" if world.player.bag.fuse > 0 else "퓨즈 필요"
				_ctext(p + Vector2(0, -20), msg, 16, CREAM)
		else:
			var q := _clear_of_thumbs(_edge(x.p, Rect2(Vector2(106, 140), size - Vector2(212, 280))))
			# 두 탈출구가 같은 쪽에 있으면 위아래로 벌린다.
			if absf(q.x - last.x) < 190.0 and absf(q.y - last.y) < 42.0:
				q = last + Vector2(0, -42.0 if last.y > 260.0 else 42.0)
			last = q
			var s := "%s  %dm" % [x.d.name, roundi(world.player.pos.distance_to(x.p))]
			var ex := 22.0 if Art.tex("ui/hud_" + x.id) else 0.0
			var w := Game.font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 46.0 + ex
			_plate(Rect2(q - Vector2(w / 2, 16), Vector2(w, 32)), Color.TRANSPARENT, 0.82, 9)
			_arrow(q + Vector2(18 - w / 2, 0), (x.p - world.player.pos).rotated(World.CAM_YAW).angle(), 8, col)
			_pic("hud_" + x.id, q + Vector2(43 - w / 2, 0), 20, col)
			_text(q + Vector2(34 + ex - w / 2, 5), s, 15, CREAM, HORIZONTAL_ALIGNMENT_LEFT, -1, 0)


func _foes() -> void:
	for e in world.enemies:
		var p := _sp(e.pos, HEIGHTS[e.kind])
		var on := Rect2(Vector2.ZERO, size).grow(-24).has_point(p)
		if e.shown and on:
			if e is Raider:
				_rival_tag(e, p)
			if e.kind != "sorter":
				_foe_bar(e, p)
			if e.state == Enemy.S.SUSPECT or (e.notice > 0.05 and e.state == Enemy.S.PATROL):
				_ctext(p - Vector2(0, 22), "?", 30, AMBER)
			elif e.state == Enemy.S.COMBAT and e.state_t < 0.8:
				_ctext(p - Vector2(0, 22), "!", 34, RED)
		elif e.state == Enemy.S.COMBAT and not on and e.pos.distance_to(world.player.pos) < 26.0:
			var a := (e.pos - world.player.pos).rotated(World.CAM_YAW).angle()
			_arrow(_edge(e.pos, Rect2(Vector2(30, 40), size - Vector2(60, 70))), a, 13, Color(RED, 0.85))


## 보스 정보는 판 위에 그려 피해 숫자에 가리지 않게 한다.
func _boss_bar(e: Enemy) -> void:
	var hot := e.venting()
	var r := Rect2(size.x / 2 - 270, 82, 540, 64)
	_plate(r, TEAL if hot else Ui.VERMILION, 0.88, 14)
	var ix := 26.0 if _pic("foe_sorter", r.position + Vector2(29, 19), 26, TEAL if hot else CREAM) else 0.0
	_bold(r.position + Vector2(20 + ix, 24), "과열! 코어 노출" if hot else "제7 선별기", 17, TEAL if hot else CREAM)
	Gauge.paint(self, Rect2(r.position + Vector2(148 + ix, 12), Vector2(376 - ix, 13)), e.hp / float(e.d.hp), 20, TEAL if hot else RED)
	# 부위 상태. 부서진 부위는 이름을 흐리게 하고 줄을 긋는다.
	var pl := world.player
	var list := e.parts.filter(func(q): return q.id != "core")
	for i in list.size():
		var q: Dictionary = list[i]
		var v: float = e.plate / float(e.d.plate) if q.id == "shield" else q.left / float(q.hp)
		var x := r.position.x + 20 + 102 * i
		var on: bool = pl.aim_target == e and pl.aim_part == q.id
		var c := AMBER if on else (CREAM if v > 0.0 else Color(GREY, 0.6))
		var px := 19.0 if _pic("hud_" + ("gun" if q.id.begins_with("gun") else q.id), Vector2(x + 8, 121), 17, c) else 0.0
		_text(Vector2(x + px, 126), q.name, 13, c, HORIZONTAL_ALIGNMENT_LEFT, 96, 0)
		Gauge.paint(self, Rect2(x, 133, 94, 5), v, 5, AMBER if on else Ui.PAINT, 2.0)
		if v <= 0.0:
			draw_line(Vector2(x + px, 122), Vector2(x + px + Game.font.get_string_size(q.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x, 122), RED, 2.0)


## 노릴 수 있는 부위를 점으로 보여 주고, 에임한 부위에는 조준 표시와 남은 내구도를 그린다.
func _part_marks(pl: Player) -> void:
	for e in world.enemies:
		if e.parts.is_empty() or not e.shown or e.state == Enemy.S.DEAD or pl.pos.distance_to(e.pos) > 16.0:
			continue
		for q in e.parts:
			if not e.part_open(q, pl.pos):
				continue
			var p := world.cam.unproject_position(e.part_pos3(q))
			var c := TEAL if q.id == "core" else AMBER
			if pl.aim_target == e and pl.aim_part == q.id:
				var v: float = 1.0 if q.id == "core" else (e.plate / float(e.d.plate) if q.id == "shield" else q.left / float(q.hp))
				for i in 4:
					draw_arc(p, 27, PI / 4 + i * PI / 2 - 0.4, PI / 4 + i * PI / 2 + 0.4, 8, c, 4, true)
				# 보스가 화면 위쪽에 있으면 이름을 부위 아래에 적는다.
				_ctext(p + Vector2(0, -38 if p.y > 240 or not boss_on else 58), q.name, 16, c)
				_bar(Rect2(p + Vector2(-28, 34), Vector2(56, 5)), v, c)
			else:
				draw_circle(p, 6, Color(INK, 0.7))
				draw_circle(p, 4, Color(c, 0.9))


## 레이더 이름표: 이름과 든 총. 총의 분류(대인, 범용, 대기계)를 색으로 보여 붙을지 피할지 읽게 한다.
func _rival_tag(e: Raider, p: Vector2) -> void:
	var c: Color = CLASS_COL.get(e.cls(), CREAM)
	# 이름은 레이더 색, 총 이름은 등급 색. 떨어뜨릴 총이 무엇인지 미리 보인다.
	var a := "%s · " % e.callsign
	var gn := Inv.gun_name(e.gun.item) if int(e.gun.item.get("g", 0)) > 0 else String(e.gun.d.name)
	var aw := Game.font.get_string_size(a, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	var w := aw + Game.font.get_string_size(gn, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + Game.font.get_string_size(e.cls(), HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 30.0
	var r := Rect2(p - Vector2(w / 2, 46), Vector2(w, 24))
	_plate(r, Color.TRANSPARENT, 0.78, 7)
	_text(r.position + Vector2(10, 17), a, 14, RIVAL, HORIZONTAL_ALIGNMENT_LEFT, -1, 0)
	_text(r.position + Vector2(10 + aw, 17), gn, 14, Inv.grade_color(e.gun.item) if int(e.gun.item.get("g", 0)) > 0 else CREAM, HORIZONTAL_ALIGNMENT_LEFT, -1, 0)
	var cw := Game.font.get_string_size(e.cls(), HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	_text(r.position + Vector2(w - 10 - cw, 17), e.cls(), 12, c, HORIZONTAL_ALIGNMENT_LEFT, -1, 0)


func _foe_bar(e: Enemy, p: Vector2) -> void:
	var full: float = e.d.hp
	var pf: float = e.d.plate
	if e.hp >= full and e.plate >= pf and e.state != Enemy.S.COMBAT:
		return
	var w := 34.0 + full * 0.14
	var r := Rect2(p - Vector2(w / 2, 10), Vector2(w, 5))
	_bar(r, e.hp / full, TEAL if e.venting() else RED)
	if e.plate > 0.0:
		_bar(Rect2(r.position - Vector2(0, 7), Vector2(w, 4)), e.plate / pf, Ui.PAINT)


func _player_marks(pl: Player) -> void:
	var g := pl.gun()
	if pl.cmd.aim.length() > 0.1 and not pl.dead:
		var l := world.grid.ray(pl.pos, pl.aim, g.d.range)
		var half := deg_to_rad((g.spread + float(g.d.cone)) * 0.5) + 0.01
		var pts := PackedVector2Array([_sp(pl.pos + pl.aim * 0.8, 0.1)])
		for i in 7:
			pts.append(_sp(pl.pos + pl.aim.rotated(lerpf(-half, half, i / 6.0)) * maxf(l, 1.0), 0.1))
		draw_colored_polygon(pts, Color(CREAM, 0.09))
	_part_marks(pl)
	if pl.aim_target and is_instance_valid(pl.aim_target) and pl.aim_target.state != Enemy.S.DEAD and pl.aim_part == "":
		var q := _sp(pl.aim_target.pos, pl.aim_target.body.position.y + 0.9)
		var c := TEAL if pl.aim_target.zone_of(pl.aim) == "core" else CREAM
		if not world.shot_clear(pl.pos, pl.aim_target.pos):
			c = Color(RED, 0.7)
			_ctext(q + Vector2(0, 52), "막힘", 16, RED)
		var r := 22.0 + float(pl.aim_target.d.radius) * 14.0
		for i in 4:
			draw_arc(q, r, PI / 4 + i * PI / 2 - 0.35, PI / 4 + i * PI / 2 + 0.35, 8, c, 3, true)
	var v := -1.0
	var rc := AMBER
	if g.reload_t > 0.0:
		v = 1.0 - g.reload_t / float(g.d.reload)
	elif pl.heal_t > 0.0:
		v = 1.0 - pl.heal_t / pl.heal_total
		rc = GREEN
	elif g.charge > 0.0:
		v = g.charge
		rc = Color("b79cff")
	elif g.uses_heat() and g.heat > 0.02:
		v = g.heat
		rc = RED if g.overheated else Color("7fd8ff")
	if v >= 0.0:
		_ring(_sp(pl.pos, 0.1) + Vector2(0, 8), 40, v, rc, 4)


func _status(pl: Player) -> void:
	if world.mode == "range":
		return
	var low := pl.hp < pl.hp_max * 0.3
	_plate(Rect2(16, 16, 320, 92), RED if low else GREEN, 0.82, 14)
	_bold(Vector2(32, 47), "%d" % ceili(pl.hp), 28, RED if low else CREAM)
	if not _pic("hud_hp", Vector2(104, 40), 22, GREY):
		_text(Vector2(90, 46), "체력", 13, GREY, HORIZONTAL_ALIGNMENT_LEFT, -1, 0)
	Gauge.paint(self, Rect2(122, 33, 200, 14), pl.hp / pl.hp_max, ceili(pl.hp_max / 25.0), RED if low else GREEN)
	var r := pl.ratio()
	var tr := pl.tier()
	var bc: Color = [CREAM, CREAM, AMBER, RED][tr]
	if not _pic("hud_bag", Vector2(104, 65), 20, GREY if tr <= 1 else bc):
		_text(Vector2(90, 70), "가방", 13, GREY, HORIZONTAL_ALIGNMENT_LEFT, -1, 0)
	Gauge.paint(self, Rect2(122, 62, 150, 7), r / float(Game.rules.inventory.max), 12, bc)
	_text(Vector2(280, 70), pl.tier_d().name, 12, bc if tr >= 2 else GREY, HORIZONTAL_ALIGNMENT_LEFT, -1, 0)
	var x := 32.0
	for k in ["scrap", "chip", "core", "fuse"]:
		if k == "fuse" and pl.bag.fuse <= 0:
			continue
		var ic := Art.tex("ui/res_" + k)
		if ic:
			draw_texture_rect(ic, Rect2(x, 78, 22, 22), false, CREAM)
			_bold(Vector2(x + 27, 95), str(pl.bag[k]), 17, CREAM)
			x += 66.0
		else:
			_text(Vector2(x, 95), Ui.RES[k], 14, GREY, HORIZONTAL_ALIGNMENT_LEFT, -1, 0)
			_bold(Vector2(x + 31, 95), str(pl.bag[k]), 17, CREAM)
			x += 70.0
	if tr >= 2:
		_text(Vector2(20, 128), "과적: 느리고 발소리가 크다. 달릴 수 없다" if tr == 3 else "무거움: 느려지고 구르기가 짧다", 15, bc)
	var t := maxi(0, ceili(world.time_left))
	var mid := size.x / 2
	_plate(Rect2(mid - 84, 12, 168, 64), Color.TRANSPARENT, 0.82, 12)
	_bold(Vector2(mid - 84, 43), "%d:%02d" % [t / 60, t % 60], 30, RED if t < 60 else CREAM, HORIZONTAL_ALIGNMENT_CENTER, 168)
	var ac := RED if world.alarm_step > 0 else GREY
	if not _pic("hud_alarm", Vector2(mid - 55, 60), 20, ac):
		_text(Vector2(mid - 70, 65), "경보", 13, ac, HORIZONTAL_ALIGNMENT_LEFT, -1, 0)
	var steps: Array = Game.rules.raid.alarm_steps
	for i in 3:
		var lo := 0.0 if i == 0 else float(steps[i - 1])
		var v := 1.0 if i < world.alarm_step else clampf((world.alarm - lo) / (float(steps[i]) - lo), 0, 1)
		Gauge.paint(self, Rect2(mid - 36 + i * 36, 56, 32, 7), v, 1, RED if i < world.alarm_step else AMBER)


func _controls(pl: Player) -> void:
	var g := pl.gun()
	var lo := left_o if left_id >= 0 else left_home()
	var lv := left_v
	var rv := right_v
	if demo:
		lv = pl.cmd.move.rotated(World.CAM_YAW)
		rv = pl.cmd.aim.normalized().rotated(World.CAM_YAW) * (0.85 if pl.cmd.fire else 0.0)
	draw_circle(lo, STICK, Color(INK, 0.22))
	draw_arc(lo, STICK, 0, TAU, 48, Color(CREAM, 0.35), 2.5, true)
	draw_circle(lo + lv * STICK, 34, Color(CREAM, 0.5 if lv.length() > 0.1 else 0.24))

	var ro := right_o if right_id >= 0 else stick_home()
	var gc := Color(g.d.color)
	var left := 1.0 - g.heat if g.uses_heat() else float(g.ammo) / float(g.d.mag)
	draw_circle(ro, STICK, Color(INK, 0.22))
	draw_arc(ro, STICK * 0.6, 0, TAU, 48, Color(CREAM, 0.16), 2, true)
	_ring(ro, STICK, left, gc if left > 0.25 else RED, 6)
	draw_circle(ro + rv * STICK, 36, Color(gc, 0.8 if rv.length() > 0.1 else 0.4))

	var bs := buttons()
	var other := pl.guns[1 - pl.cur]
	var q0 := pl.quick_kind(0)
	var q1 := pl.quick_kind(1)
	var names := {"dash": "구르기", "reload": "장전", "heal": Game.rules.meds[q0].name if q0 != "" else "치료", "heal2": Game.rules.meds[q1].name if q1 != "" else "치료",
		"swap": Inv.gun_name(other.item) if int(other.item.get("g", 0)) > 0 else other.d.name}
	var keys := {"dash": "Space", "reload": "R", "heal": "F", "heal2": "G", "swap": "Q"}
	var pc_keys := not touch and not demo
	for k in names:
		var c: Vector2 = bs[k][0]
		var r: float = bs[k][1]
		var dim: bool = (k == "dash" and pl.dash_cd > 0) or (k == "heal" and q0 == "") or (k == "heal2" and q1 == "") or (k == "reload" and g.uses_heat())
		var ink := Color(CREAM, 0.4 if dim else 1.0)
		draw_circle(c, r, Color(Ui.PLATE, 0.8))
		draw_arc(c, r, 0, TAU, 48, AMBER if held_btn.get(k, 0.0) > 0.0 else Color(CREAM, 0.25 if dim else 0.65), 2.5, true)
		if k == "dash" and pl.dash_cd > 0.0:
			draw_arc(c, r, -PI / 2, -PI / 2 + TAU * (1.0 - pl.dash_cd / float(Game.rules.player.dash_cd)), 48, CREAM, 4, true)
		var ic := Art.tex("ui/gun_" + other.id if k == "swap" else "ui/btn_" + ("heal" if k == "heal2" else k))
		# 치료 버튼은 빠른 칸에 건 회복약의 그림을 쓴다.
		if k == "heal" or k == "heal2":
			var qk := q0 if k == "heal" else q1
			if qk != "" and Art.tex("ui/med_" + qk):
				ic = Art.tex("ui/med_" + qk)
		if ic:
			var sz := Vector2(r * 1.7, r * 0.85) if k == "swap" else Vector2(r * 1.1, r * 1.1)
			draw_texture_rect(ic, Rect2(c - sz / 2, sz), false, ink)
			_ctext(c + Vector2(0, r + 16), (keys[k] + "  " if pc_keys else "") + names[k], 13, Color(CREAM, 0.85), 4)
		else:
			_ctext(c + Vector2(0, 6), names[k], 16, ink, 0)
			if pc_keys:
				_ctext(c + Vector2(0, r + 16), keys[k], 13, Color(CREAM, 0.7), 4)
		if k == "heal" or k == "heal2":
			# 빠른 칸에 건 회복약의 남은 수는 버튼 모서리에 따로 붙인다.
			var qk := q0 if k == "heal" else q1
			var cnt := int(pl.meds.get(qk, 0)) if qk != "" else 0
			var n := c + Vector2(r * 0.72, -r * 0.72)
			draw_circle(n, 12, CREAM if cnt > 0 else GREY)
			_bold(n + Vector2(-12, 6), str(cnt), 16, INK, HORIZONTAL_ALIGNMENT_CENTER, 24)
	var pc: Vector2 = bs.pause[0]
	draw_circle(pc, 22, Color(Ui.PLATE, 0.8))
	for s in [-1, 1]:
		draw_rect(Rect2(pc + Vector2(s * 6 - 2.5, -8), Vector2(5, 16)), CREAM)
	if bs.has("bag"):
		var bc: Vector2 = bs.bag[0]
		var open := bagp and bagp.bag_open
		draw_circle(bc, 22, Color(Ui.IVORY if open else Ui.PLATE, 0.85))
		if not _pic("hud_bag", bc, 24, INK if open else CREAM):
			_ctext(bc + Vector2(0, 6), "가방", 13, INK if open else CREAM, 0)
		if pc_keys:
			_ctext(bc + Vector2(0, 40), "Tab", 12, Color(CREAM, 0.7), 4)

	# 들고 있는 총. 아래 막대가 탄창이나 열을 보여 준다.
	var box := Rect2(size.x / 2 - 150, size.y - 82, 300, 66)
	_plate(box, gc, 0.86, 14)
	var pic := Art.tex("ui/gun_" + g.id)
	var tx := 20.0
	if pic:
		draw_texture_rect(pic, Rect2(box.position + Vector2(16, 7), Vector2(84, 42)), false, CREAM)
		tx = 108.0
	var gr := Inv.grade(g.item)
	_bold(box.position + Vector2(tx, 27), g.d.name, 18, Color(gr.color) if int(g.item.get("g", 0)) > 0 else CREAM)
	_text(box.position + Vector2(tx, 45), "%s · %s · %s" % [gr.name, g.d.get("class", ""), g.d.role], 13, GREY, HORIZONTAL_ALIGNMENT_LEFT, -1, 0)
	var am := str(g.ammo)
	if g.uses_heat():
		am = "과열" if g.overheated else "%d%%" % roundi(g.heat * 100)
	_bold(box.position + Vector2(160, 42), am, 30, CREAM if left > 0.25 else RED, HORIZONTAL_ALIGNMENT_RIGHT, 90 if not g.uses_heat() else 126)
	if not g.uses_heat():
		_text(box.position + Vector2(256, 41), "× %d" % g.mags, 15, GREY, HORIZONTAL_ALIGNMENT_LEFT, -1, 0)
	Gauge.paint(self, Rect2(box.position + Vector2(18, 54), Vector2(264, 5)), left, 1 if g.uses_heat() else mini_count(int(g.d.mag)), gc if left > 0.25 else RED, 2.0)


## 탄이 많은 총은 한 칸에 여러 발을 묶는다.
func mini_count(mag: int) -> int:
	return mag if mag <= 15 else ceili(mag / 4.0)


func _draw_mini() -> void:
	var c := mini.size / 2
	var s := 2.3
	var pl := world.player
	mini.draw_rect(Rect2(Vector2.ZERO, mini.size), Color(Ui.PLATE, 0.85))
	mini.draw_set_transform(c, World.CAM_YAW, Vector2(s, s))
	mini.draw_texture_rect(map_tex, Rect2(-pl.pos, Vector2(world.grid.w, world.grid.h) * Grid.CELL), false, Color(1, 1, 1, 0.75))
	mini.draw_set_transform(Vector2.ZERO)
	for q in world.crates:
		if not q.open:
			mini.draw_rect(Rect2(c + (q.p - pl.pos).rotated(World.CAM_YAW) * s - Vector2(2.5, 2.5), Vector2(5, 5)), RIVAL if q.get("bag", false) else (Color("b79cff") if q.fuse else (Color("ffc53d") if q.get("rich", false) else Color("d9a441"))))
	for q in world.piles:
		var at: Vector2 = c + (q.p - pl.pos).rotated(World.CAM_YAW) * s
		# 고급 이상 총이 든 꾸러미는 등급 색으로 채워 그린다.
		if int(q.get("g", -1)) >= 1:
			mini.draw_rect(Rect2(at - Vector2(4, 4), Vector2(8, 8)), Inv.grade_color({"g": q.g}))
		mini.draw_rect(Rect2(at - Vector2(3, 3), Vector2(6, 6)), RIVAL if q.bag else AMBER, false, 1.5)
	for e in world.enemies:
		if e.shown:
			mini.draw_circle(c + (e.pos - pl.pos).rotated(World.CAM_YAW) * s, 4.0 if e is Raider else 3.5, RIVAL if e is Raider else RED)
	for x in world.exits:
		var v: Vector2 = (x.p - pl.pos).rotated(World.CAM_YAW) * s
		mini.draw_circle((c + v).clamp(Vector2(9, 9), mini.size - Vector2(9, 9)), 6, AMBER if x.id == "lift" else GREEN)
	mini.draw_circle(c, 4.5, CREAM)
	mini.draw_rect(Rect2(Vector2.ZERO, mini.size), Color(CREAM, 0.35), false, 2)
