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
		var t := Inv.entry_text(e)
		if e.t != "gun":
			t += "  %.1f" % (Inv.unit_weight(e) * int(e.n))
		g.add_child(_row_button(t, Inv.entry_color(e), _tap_pile.bind(i), 168, i == sel))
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
		var t := "%s  %.1f" % [Inv.entry_text(e), Inv.unit_weight(e) * int(e.n)]
		if e.t == "med" and pl.quick.has(e.k):
			t += "  [%d]" % (pl.quick.find(e.k) + 1)
		g.add_child(_row_button(t, Inv.entry_color(e), _tap_bag.bind(i), 190, i == sel))
	for j in pl.spare.size():
		var it: Dictionary = pl.spare[j]
		g.add_child(_row_button(Inv.gun_name(it), Inv.grade_color(it), _tap_bag.bind(list.size() + j), 190, list.size() + j == sel))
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
