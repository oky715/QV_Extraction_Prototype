class_name Grid
extends RefCounted
## 글자 지도 하나로 벽, 엄폐, 시야, 길찾기를 모두 처리한다.

const CELL := 2.0
const LOW := 1
const WALL := 2

var w := 0
var h := 0
var cells := PackedByteArray()
var marks: Array[Dictionary] = []
var astar := AStarGrid2D.new()


func _init(path: String) -> void:
	var rows: PackedStringArray = []
	for line in FileAccess.get_file_as_string(path).split("\n"):
		line = line.strip_edges(false, true)
		if line == "" or line.begins_with(";"):
			continue
		rows.append(line)
		w = maxi(w, line.length())
	h = rows.size()
	cells.resize(w * h)
	for y in h:
		for x in w:
			var c := rows[y][x] if x < rows[y].length() else "#"
			cells[y * w + x] = WALL if c == "#" else (LOW if c == "o" else 0)
			if not c in "#o. ":
				marks.append({"c": c, "p": center(Vector2i(x, y))})
	astar.region = Rect2i(0, 0, w, h)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar.update()
	for y in h:
		for x in w:
			if cells[y * w + x] > 0:
				astar.set_point_solid(Vector2i(x, y))


func cell(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / CELL), floori(p.y / CELL))


func center(c: Vector2i) -> Vector2:
	return (Vector2(c) + Vector2(0.5, 0.5)) * CELL


func at(c: Vector2i) -> int:
	if c.x < 0 or c.y < 0 or c.x >= w or c.y >= h:
		return WALL
	return cells[c.y * w + c.x]


func find(ch: String) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for m in marks:
		if m.c == ch:
			out.append(m.p)
	return out


## 원을 벽에서 밀어내며 움직인다.
func move(p: Vector2, r: float, d: Vector2) -> Vector2:
	var n := maxi(1, ceili(d.length() / 0.4))
	for i in n:
		p += d / n
		var c := cell(p)
		for pass_i in 2:
			for oy in range(-1, 2):
				for ox in range(-1, 2):
					var q := c + Vector2i(ox, oy)
					if at(q) == 0:
						continue
					var lo := Vector2(q) * CELL
					var near := p.clamp(lo, lo + Vector2(CELL, CELL))
					var v := p - near
					var l := v.length()
					if l < r:
						if l > 0.0001:
							p = near + v / l * r
						else:
							p += (p - center(q)).normalized() * r
	return p


## 벽까지의 거리. low가 true면 낮은 엄폐도 막힌 것으로 본다.
func ray(a: Vector2, dir: Vector2, dist: float, low := false) -> float:
	var c := cell(a)
	var sx := 1 if dir.x > 0 else -1
	var sy := 1 if dir.y > 0 else -1
	var dx := absf(CELL / dir.x) if absf(dir.x) > 1e-6 else INF
	var dy := absf(CELL / dir.y) if absf(dir.y) > 1e-6 else INF
	var tx := ((c.x + (1 if sx > 0 else 0)) * CELL - a.x) / dir.x if dx < INF else INF
	var ty := ((c.y + (1 if sy > 0 else 0)) * CELL - a.y) / dir.y if dy < INF else INF
	var t := 0.0
	while t < dist:
		if tx < ty:
			t = tx
			tx += dx
			c.x += sx
		else:
			t = ty
			ty += dy
			c.y += sy
		var k := at(c)
		if k == WALL or (low and k == LOW):
			return minf(t, dist)
	return dist


func los(a: Vector2, b: Vector2, low := false) -> bool:
	var d := a.distance_to(b)
	return d < 0.01 or ray(a, (b - a) / d, d, low) >= d - 0.01


func clear(a: Vector2, b: Vector2, r: float) -> bool:
	var d := b - a
	if d.length() < 0.01:
		return true
	var s := d.orthogonal().normalized() * r
	return los(a + s, b + s, true) and los(a - s, b - s, true)


func open_cell(p: Vector2) -> Vector2i:
	var c := cell(p).clamp(Vector2i.ZERO, Vector2i(w - 1, h - 1))
	if at(c) == 0:
		return c
	for r in range(1, 6):
		var best := Vector2i(-1, -1)
		var bd := INF
		for oy in range(-r, r + 1):
			for ox in range(-r, r + 1):
				var q := c + Vector2i(ox, oy)
				if at(q) == 0 and center(q).distance_to(p) < bd:
					bd = center(q).distance_to(p)
					best = q
		if best.x >= 0:
			return best
	return c


func path(a: Vector2, b: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for id in astar.get_id_path(open_cell(a), open_cell(b)):
		out.append(center(id))
	return out


func path_len(a: Vector2, b: Vector2) -> float:
	var p := path(a, b)
	if p.is_empty():
		return INF
	return p.size() * CELL
