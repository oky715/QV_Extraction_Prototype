class_name Ui
extends RefCounted
## 화면 전체가 함께 쓰는 색과 부품.
## 옛날 계기판처럼 만든다: 짙은 판, 한쪽만 45도로 깎은 모서리, 칸으로 나뉜 막대, 강조색은 겨자색 하나.
## 청록은 약점, 붉은색은 위험에만 쓴다.

const INK := Color("14191b")
const PLATE := Color("1d2325")
const SLATE := Color("343b3d")
const IVORY := Color("e9e2d0")
const STONE := Color("a9aba3")
const MUSTARD := Color("e3a83a")
const VERMILION := Color("ee6a45")
const TEAL := Color("5fe3d0")
const GREEN := Color("7be08a")
const RED := Color("ff5a45")
const PAINT := Color("d8c48c")
const RES := {"scrap": "고철", "chip": "회로", "core": "코어", "fuse": "퓨즈"}


## 오른쪽 아래 모서리만 깎은 판.
static func panel(c: Color, cut := 12, pad := 14) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.corner_radius_bottom_right = cut
	s.corner_detail = 1
	s.anti_aliasing_size = 0.6
	s.set_content_margin_all(pad)
	return s


static func label(t: String, sz := 18, c := IVORY, bold := false) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_override("font", Game.bold if bold else Game.font)
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", c)
	return l


static func button(t: String, c := SLATE, sz := 20) -> Button:
	var b := Button.new()
	b.text = t
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", Game.bold)
	b.add_theme_font_size_override("font_size", sz)
	paint(b, c)
	b.pressed.connect(func(): Sfx.play("click"))
	return b


static func paint(b: Button, c: Color, tag := Color.TRANSPARENT) -> void:
	var ink := INK if c.get_luminance() > 0.3 else IVORY
	for s in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(s, ink)
		b.add_theme_color_override(s.replace("font", "icon").replace("icon_color", "icon_normal_color"), ink)
	b.add_theme_color_override("font_disabled_color", Color(STONE, 0.8))
	for s in [["normal", c], ["hover", c.lightened(0.08)], ["pressed", c.darkened(0.15)], ["disabled", Color(SLATE, 0.45)]]:
		var p := panel(s[1], 10, 8)
		if tag.a > 0.0:
			p.border_width_left = 5
			p.border_color = tag
		b.add_theme_stylebox_override(s[0], p)


## 버튼 위에 얹은 그림과 글자가 누르기를 가로채지 않게 한다.
static func see_through(n: Node) -> void:
	if n is Control:
		n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for c in n.get_children():
		see_through(c)


## 아이콘 하나. 파일이 없으면 null이다.
static func icon(path: String, sz: float, c := IVORY) -> TextureRect:
	var tex := Art.tex("ui/" + path)
	if tex == null:
		return null
	var t := TextureRect.new()
	t.texture = tex
	t.modulate = c
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2(sz, sz)
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


## 아이콘과 이름. 아이콘이 없으면 이름만 나온다.
static func tagged(path: String, t: String, sz: int, c := IVORY, pic := 0.0) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 5)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ic := icon(path, pic if pic > 0.0 else sz + 6.0, c)
	if ic:
		h.add_child(ic)
	h.add_child(label(t, sz, c))
	return h


## 재료 하나. 아이콘이 있으면 아이콘과 숫자, 없으면 이름과 숫자.
static func amount(k: String, n: int, c := IVORY, sz := 18) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 5)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ic := icon("res_" + k, sz + 5, c)
	if ic:
		h.add_child(ic)
	else:
		h.add_child(label(RES[k], sz - 3, Color(c, 0.75)))
	h.add_child(label(str(n), sz, c, true))
	return h
