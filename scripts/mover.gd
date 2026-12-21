class_name Mover
extends RefCounted
## 길찾기 추종기. 적과 테스트 봇이 함께 쓴다.

var grid: Grid
var pts := PackedVector2Array()
var goal := Vector2.INF
var idx := 0
var timer := 0.0


func _init(g: Grid) -> void:
	grid = g


func dir_to(p: Vector2, to: Vector2, r: float, dt: float) -> Vector2:
	timer -= dt
	if p.distance_to(to) < 0.25:
		return Vector2.ZERO
	if grid.clear(p, to, r * 0.95):
		pts.clear()
		return p.direction_to(to)
	if pts.is_empty() or (timer <= 0.0 and goal.distance_to(to) > 1.2) or timer < -1.5:
		pts = grid.path(p, to)
		goal = to
		idx = 0
		timer = 0.3 + randf() * 0.15
	if pts.is_empty():
		return Vector2.ZERO
	for k in range(mini(idx + 5, pts.size() - 1), idx, -1):
		if grid.clear(p, pts[k], r * 0.95):
			idx = k
			break
	if p.distance_to(pts[idx]) < 0.35 and idx < pts.size() - 1:
		idx += 1
	return p.direction_to(pts[idx])
