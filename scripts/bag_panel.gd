class_name BagPanel
extends PanelContainer
## 레이드 중의 가방 창과 바닥 꾸러미 창. 게임은 멈추지 않는다.
## 꾸러미 곁에 서면 꾸러미 창이 저절로 뜨고, 가방 단추(Tab)로 가방 창을 연다.

var world: World
## "" 닫힘, "pile" 꾸러미, "bag" 가방
var mode := ""
var pile := {}
var sel := -1
var sig := ""
var box: VBoxContainer
var bag_open := false


func _ready() -> void:
	add_theme_stylebox_override("panel", Ui.panel(Color(Ui.PLATE, 0.93), 16, 14))
	box = VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	add_child(box)
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP


func toggle_bag() -> void:
	bag_open = not bag_open
	sel = -1
	sig = ""


func _process(_dt: float) -> void:
	if world.over or world.player.dead:
		visible = false
		return
	var q := world.near_pile()
	var want := "bag" if bag_open else ("pile" if not q.is_empty() else "")
	if want != mode or (want == "pile" and not is_same(q, pile)):
		sel = -1
	mode = want
	pile = q if want == "pile" else {}
	visible = mode != ""
	if not visible:
		return
	var s := _signature()
	if s != sig:
		sig = s
		_build()
	var view := get_viewport_rect().size
	reset_size()
	# 꾸러미 창은 두 스틱 사이 빈 곳에 둬서 단추를 가리지 않는다.
	if mode == "bag":
		position = Vector2(24, 176)
	else:
		position = Vector2(clampf(view.x / 2 - size.x / 2 - 60, 280, view.x), view.y - 92 - size.y)


func _signature() -> String:
	var pl := world.player
	var s := "%s|%d|%s|%s|%s|%s|%s|%d|%s" % [mode, sel, pl.bag, pl.meds, pl.parts, pl.spare.size(), pl.quick, pl.cur, pl.gun().item]
	if mode == "pile":
		s += str(pile.items)
	return s


func _clear() -> void:
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()


func _head(t: String) -> void:
	var pl := world.player
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	h.add_child(Ui.label(t, 19, Ui.IVORY, true))
	var tr := pl.tier()
	var col: Color = [Ui.STONE, Ui.IVORY, Ui.MUSTARD, Ui.RED][tr]
	h.add_child(Ui.label("%s  %.1f / %.0f" % [pl.tier_d().name, pl.bag_weight(), Game.bag()], 15, col))
	h.add_child(Ui.label("칸 %d / %d" % [pl.slots_used(), pl.slots_max()], 15, Ui.STONE))
	box.add_child(h)


func _build() -> void:
	_clear()
	if mode == "pile":
		_build_pile()
	else:
		_build_bag()


func _row_button(t: String, c: Color, on: Callable, w := 0.0, hi := false) -> Button:
	var b := Ui.button(t, Ui.SLATE, 15)
	Ui.paint(b, Ui.IVORY if hi else Ui.SLATE, c)
	b.custom_minimum_size = Vector2(w, 38)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(on)
	return b


## 아이템 한 칸: 왼쪽에 그림, 오른쪽에 이름과 개수·무게. 총은 등급 색으로 바탕을 칠하고 희귀부터 빛이 번진다.
static func item_tile(e: Dictionary, sub: String, w: float, hi: bool, on: Callable) -> Button:
	var c := Inv.entry_color(e)
	var gr := Inv.entry_grade(e)
	var gun: bool = e.t == "gun"
	var bg := Ui.SLATE.lerp(c, 0.26) if gr > 0 else Ui.SLATE
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(w, 48)
	for st in [["normal", bg], ["hover", bg.lightened(0.08)], ["pressed", bg.darkened(0.12)]]:
		var p := Ui.panel(st[1], 10, 6)
		p.border_width_left = 5
		if hi or gr > 0:
			p.border_width_top = 3 if hi else 2
			p.border_width_right = p.border_width_top
			p.border_width_bottom = p.border_width_top
		p.border_color = Ui.IVORY if hi else c
		if gr >= 2:
			p.shadow_color = Color(c, 0.5)
			p.shadow_size = 6
		b.add_theme_stylebox_override(st[0], p)
	b.pressed.connect(on)
	var h := HBoxContainer.new()
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 11
	h.offset_right = -6
	h.add_theme_constant_override("separation", 7)
	b.add_child(h)
	var tex := Inv.entry_icon(e)
	if tex:
		var q := TextureRect.new()
		q.texture = tex
		q.modulate = c.lightened(0.2) if gun else c
		q.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		q.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		q.custom_minimum_size = Vector2(44, 30) if gun else Vector2(30, 30)
		q.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(q)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", -3)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	v.add_child(Ui.label(Inv.entry_name(e), 14, c.lightened(0.35) if gr > 0 else Ui.IVORY, true))
	v.add_child(Ui.label(sub, 12, Ui.STONE))
	Ui.see_through(h)
	return b


static func sub_text(e: Dictionary) -> String:
	if e.t == "gun":
		var n: int = e.item.get("tr", []).size()
		return "무게 %.1f%s" % [Inv.unit_weight(e), " · 특성 %d" % n if n > 0 else ""]
	return "×%d · %.1f" % [int(e.n), Inv.unit_weight(e) * int(e.n)]


# ---------- 바닥 꾸러미 ----------

func _build_pile() -> void:
	_head("레이더의 가방" if pile.bag else "바닥 꾸러미")
	var g := GridContainer.new()
	g.columns = 3
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 6)
	box.add_child(g)
	for i in pile.items.size():
		var e: Dictionary = pile.items[i]
		g.add_child(item_tile(e, sub_text(e), 168, i == sel, _tap_pile.bind(i)))
	if sel >= 0 and sel < pile.items.size() and pile.items[sel].t == "gun":
		_gun_actions(pile.items[sel].item, true)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	box.add_child(row)
	var a := Ui.button("모두 챙기기  E", Ui.MUSTARD, 16)
	a.custom_minimum_size = Vector2(0, 42)
	a.focus_mode = Control.FOCUS_NONE
	a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	a.pressed.connect(take_all)
	row.add_child(a)


func take_all() -> void:
	if mode == "pile" and not pile.is_empty():
		world.pick_all(pile)
		sel = -1


func _tap_pile(i: int) -> void:
	var e: Dictionary = pile.items[i]
	if e.t == "gun":
		sel = -1 if sel == i else i
		return
	world.pick_up(pile, i)
	sel = -1


## 총을 고르면 성능을 비교하고, 바꿔 들기와 가방에 넣기를 보여 준다.
func _gun_actions(it: Dictionary, on_ground: bool) -> void:
	var pl := world.player
	var d := Inv.stats(it)
	var now := pl.gun().d
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	box.add_child(v)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	top.add_child(Ui.label(Inv.gun_name(it), 18, Inv.grade_color(it), true))
	top.add_child(Ui.label("%s · %s · 무게 %.1f" % [d.get("class", ""), d.role, float(d.w)], 14, Ui.STONE))
	v.add_child(top)
	if it.id == pl.gun().id:
		var diff := float(d.dmg) / float(now.dmg) - 1.0
		v.add_child(Ui.label("손에 든 %s보다 피해 %+d%%" % [Inv.gun_name(pl.gun().item), roundi(diff * 100)], 14, Ui.GREEN if diff > 0.001 else (Ui.RED if diff < -0.001 else Ui.STONE)))
	for t in it.get("tr", []):
		v.add_child(Ui.label("· %s: %s" % [Game.rules.traits[t].name, Game.rules.traits[t].desc], 14, Ui.IVORY))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	box.add_child(row)
	if on_ground:
		row.add_child(_row_button("바꿔 들기 (%s 내려놓기)" % Game.guns[pl.gun().id].name, Ui.MUSTARD, _swap.bind(sel), 0))
		row.add_child(_row_button("가방에 넣기", Ui.STONE, _stow.bind(sel), 0))
	else:
		row.add_child(_row_button("손에 들기", Ui.MUSTARD, _equip.bind(sel - _spare_base()), 0))
		row.add_child(_row_button("버리기", Ui.VERMILION, _drop_spare.bind(sel - _spare_base()), 0))


func _swap(i: int) -> void:
	world.swap_from(pile, i)
	sel = -1


func _stow(i: int) -> void:
	world.pick_up(pile, i)
	sel = -1


# ---------- 가방 ----------

## 가방 칸 목록: 재료, 회복약, 부품, 예비 총 순서.
func _entries() -> Array:
	var pl := world.player
	var out := []
	for k in ["scrap", "chip", "core", "fuse"]:
		if int(pl.bag.get(k, 0)) > 0:
			out.append({"t": "mat", "k": k, "n": int(pl.bag[k])})
	for k in Player.MED_ORDER:
		if int(pl.meds.get(k, 0)) > 0:
			out.append({"t": "med", "k": k, "n": int(pl.meds[k])})
	for k in Game.FOE_ORDER:
		if int(pl.parts.get(k, 0)) > 0:
			out.append({"t": "part", "k": k, "n": int(pl.parts[k])})
	return out


func _spare_base() -> int:
	return _entries().size()


func _build_bag() -> void:
	_head("가방")
	var pl := world.player
	var list := _entries()
	var g := GridContainer.new()
	g.columns = 3
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 6)
	box.add_child(g)
	for i in list.size():
		var e: Dictionary = list[i]
		var t := sub_text(e)
		if e.t == "med" and pl.quick.has(e.k):
			t += " · 빠른 칸 %d" % (pl.quick.find(e.k) + 1)
		g.add_child(item_tile(e, t, 190, i == sel, _tap_bag.bind(i)))
	for j in pl.spare.size():
		var ge := {"t": "gun", "item": pl.spare[j]}
		g.add_child(item_tile(ge, sub_text(ge), 190, list.size() + j == sel, _tap_bag.bind(list.size() + j)))
	if list.is_empty() and pl.spare.is_empty():
		box.add_child(Ui.label("비어 있다", 15, Ui.STONE))
	if sel >= 0 and sel < list.size():
		var e: Dictionary = list[sel]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		box.add_child(row)
		if e.t == "med":
			row.add_child(_row_button("빠른 칸 1에", Ui.GREEN, _quick.bind(0, e.k), 0))
			row.add_child(_row_button("빠른 칸 2에", Ui.GREEN, _quick.bind(1, e.k), 0))
		row.add_child(_row_button("1개 버리기", Ui.STONE, _drop.bind(e.t, e.k, 1), 0))
		if int(e.n) > 1:
			row.add_child(_row_button("모두 버리기", Ui.VERMILION, _drop.bind(e.t, e.k, int(e.n)), 0))
	elif sel >= list.size() and sel - list.size() < pl.spare.size():
		_gun_actions(pl.spare[sel - list.size()], false)
	var c := Ui.button("닫기  Tab", Ui.SLATE, 15)
	c.custom_minimum_size = Vector2(0, 38)
	c.focus_mode = Control.FOCUS_NONE
	c.pressed.connect(toggle_bag)
	box.add_child(c)


func _tap_bag(i: int) -> void:
	sel = -1 if sel == i else i


func _quick(i: int, k: String) -> void:
	world.player.set_quick(i, k)
	sel = -1


func _drop(t: String, k: String, n: int) -> void:
	world.drop_from_bag(t, k, n)
	sel = -1


func _equip(j: int) -> void:
	world.player.equip_spare(j)
	Sfx.play("loaded")
	sel = -1


func _drop_spare(j: int) -> void:
	world.drop_spare(j)
	sel = -1
