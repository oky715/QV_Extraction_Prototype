class_name Gauge
extends Control
## 칸으로 나뉜 막대. 전투 화면, 총기 정보, 시설 단계가 함께 쓴다.

var value := 0.0
var count := 10
var color := Ui.IVORY


static func make(v: float, n: int, c: Color, sz: Vector2) -> Gauge:
	var g := Gauge.new()
	g.value = v
	g.count = n
	g.color = c
	g.custom_minimum_size = sz
	g.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return g


func _draw() -> void:
	paint(self, Rect2(Vector2.ZERO, size), value, count, color)


static func paint(on: CanvasItem, r: Rect2, v: float, n: int, c: Color, gap := 3.0) -> void:
	var w := (r.size.x - gap * (n - 1)) / n
	for i in n:
		var b := Rect2(r.position.x + i * (w + gap), r.position.y, w, r.size.y)
		on.draw_rect(b, Color(Ui.STONE, 0.2))
		var f := clampf(v * n - i, 0.0, 1.0)
		if f > 0.0:
			on.draw_rect(Rect2(b.position, Vector2(w * f, r.size.y)), c)
