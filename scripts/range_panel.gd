class_name RangePanel
extends PanelContainer
## 사격장. 총기와 적을 바로 골라 수치를 확인한다.

var world: World
var stat: Label
var ai := false
var ai_btn: Button
var last_kind := "sentry"
var gun_btns := {}
var foe_btns := {}


func _ready() -> void:
	add_theme_stylebox_override("panel", Ui.panel(Color(Ui.PLATE, 0.92), 14, 12))
	position = Vector2(16, 16)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	add_child(v)
	v.add_child(Ui.label("총기", 15, Ui.STONE))
	var g := GridContainer.new()
	g.columns = 3
	v.add_child(g)
	for id in Game.GUN_ORDER:
		gun_btns[id] = _cell(g, Game.guns[id].name, pick.bind(id))
	v.add_child(Ui.label("표적", 15, Ui.STONE))
	var f := GridContainer.new()
	f.columns = 3
	v.add_child(f)
	for id in Game.FOE_ORDER:
		if id != "sorter":
			foe_btns[id] = _cell(f, Game.foes[id].name, foe.bind(id), "foe_" + id)
	foe_btns["sorter"] = _cell(v, Game.foes.sorter.name, foe.bind("sorter"), "foe_sorter")
	v.add_child(Ui.label("행동과 결과", 15, Ui.STONE))
	ai_btn = Ui.button("", Ui.SLATE, 15)
	ai_btn.pressed.connect(_toggle_ai)
	v.add_child(ai_btn)
	stat = Ui.label("", 15)
	stat.custom_minimum_size = Vector2(212, 46)
	v.add_child(stat)
	_ai_text()
	pick(world.player.gun().id)
	foe("sentry")


func _cell(to: Control, t: String, f: Callable, pic := "") -> Button:
	var b := Ui.button(t, Ui.SLATE, 15)
	b.icon = Art.tex("ui/" + pic) if pic != "" else null
	if b.icon:
		b.add_theme_constant_override("icon_max_width", 24)
		b.add_theme_constant_override("h_separation", 3)
		b.add_theme_font_size_override("font_size", 14)
	b.custom_minimum_size = Vector2(76, 36)
	b.pressed.connect(f)
	to.add_child(b)
	return b


func _toggle_ai() -> void:
	ai = not ai
	for e in world.enemies:
		e.ai = ai
	_ai_text()


func _ai_text() -> void:
	ai_btn.text = "적 행동 켜짐" if ai else "적 행동 꺼짐"
	Ui.paint(ai_btn, Ui.MUSTARD if ai else Ui.SLATE)


func pick(id: String) -> void:
	world.player.set_gun(world.player.cur, id)
	world.player.gun().mags = 99
	for k in gun_btns:
		Ui.paint(gun_btns[k], Ui.IVORY if k == id else Ui.SLATE, Color(Game.guns[k].color))


func foe(id: String) -> void:
	last_kind = id
	for k in foe_btns:
		Ui.paint(foe_btns[k], Ui.IVORY if k == id else Ui.SLATE)
	for e in world.enemies:
		e._die(true)
	var e := world.spawn(id, world.grid.find("S")[0])
	e.ai = ai
	e.face = Vector2(0, 1)
	e.sync()


func _process(_dt: float) -> void:
	if world.enemies.is_empty():
		foe(last_kind)
	var sum := 0.0
	for d in world.dmg_log:
		if world.clock - d.x < 3.0:
			sum += d.y
	var h: Dictionary = world.log_hits
	stat.text = "최근 3초 초당 피해 %d\n약점 %d · 부위 %d · 장갑 %d · 몸체 %d" % [roundi(sum / 3.0), h.core, h.part, h.plate, h.body]
