class_name Home
extends Node
## 거점. 격자 위에 시설과 가구를 놓고, 오른쪽에서 장비를 고른 뒤 출격한다.
## 꾸미기 모드에서는 해체한 기계의 부품으로 만든 물건을 칸에 맞춰 놓는다.
## 물건은 ㅡ, ㄱ, ㅗ 같은 여러 모양이 있고, 시즌마다 배치 규칙과 만들 수 있는 모양이 바뀐다.

signal go(mode: String)

const SIDE := 428.0
const BAR := 182.0
## 평소에는 마당을 왼쪽에, 꾸미기에서는 격자 전체를 가운데에 둔다. 12칸(14.4 m) 마당 기준이고 view()가 크기에 맞춘다.
const VIEW := {
	"home": [Vector3(17, 16.5, 17), Vector3(3.6, -1.6, -3.6)],
	"edit": [Vector3(18.6, 25.3, 18.6), Vector3(1.3, -0.2, 1.3)]}

var result := {}
var ui: Control
var scene: Node3D
var cam: Camera3D
var cam_now: Array = []
var deco: Node3D
var lines: Node3D
var ghost: Node3D
var marks: Node3D
var nodes: Array[Node3D] = []
var cards: HBoxContainer
var stash_btn: Button
## 창고 화면: 출격에 들고 갈 총을 고르고, 작업대로 총을 조립한다.
var armory: PanelContainer
var armory_box: VBoxContainer
var armory_open := false
var pick = null
var info: VBoxContainer
var res: HBoxContainer
var slot := 0
var slots: HBoxContainer
## 오른쪽 정보 칸에 보여 줄 총(실물 정보).
var show := {}
var meds_row: HFlowContainer
var page := 0
## 쪽이 여럿이면 다섯 칸에 총을 두고 마지막 칸을 쪽 넘기기로 쓴다.
const PER_PAGE := 12
var side: PanelContainer
var deco_btn: Button
var deco_sum: Label
var season_box: VBoxContainer

# 꾸미기
var edit := false
var edit_ui: Control
var shop: HBoxContainer
var parts_row: HBoxContainer
var hint: Label
var tools := {}
## 들고 있는 물건. moving은 원래 놓여 있던 순번이고, 새로 꺼낸 물건이면 -1이다.
var held := {}
var moving := -1
var held_src := ""
var ghost_key := ""


func _ready() -> void:
	cam_now = view("home")
	show = Game.loadout_item(0)
	_build_scene()
	_build_ui()
	refresh()
	if not result.is_empty():
		_show_result()


func _process(dt: float) -> void:
	var want: Array = view("edit" if edit else "home")
	var k := minf(1.0, dt * 6.0)
	cam_now[0] = (cam_now[0] as Vector3).lerp(want[0], k)
	cam_now[1] = (cam_now[1] as Vector3).lerp(want[1], k)
	cam.position = cam_now[0]
	cam.look_at(cam_now[1])


# ---------- 격자 좌표 ----------

## 마당이 넓어지면 카메라도 같은 비율로 물린다.
static func view(k: String) -> Array:
	return [VIEW[k][0] * yard_scale(), VIEW[k][1] * yard_scale()]


## 마당 모델은 12칸(14.4 m) 기준으로 만들어졌다.
static func yard_scale() -> float:
	return float(Game.house.grid[0]) * cell() / 14.4


static func cell() -> float:
	return float(Game.house.cell)


static func origin() -> Vector2:
	var g: Array = Game.house.grid
	return -Vector2(float(g[0]), float(g[1])) * cell() * 0.5


## 배치가 차지하는 칸의 한가운데.
static func center_of(p: Dictionary) -> Vector3:
	var s := Housing.size_of(p)
	var c := origin() + (Vector2(int(p.x), int(p.y)) + Vector2(s) * 0.5) * cell()
	return Vector3(c.x, 0, c.y)


## 화면 위치를 바닥 칸 좌표로 바꾼다. 칸 한가운데가 0.5다.
func floor_at(screen: Vector2) -> Vector2:
	var o := cam.project_ray_origin(screen)
	var n := cam.project_ray_normal(screen)
	if absf(n.y) < 0.001:
		return Vector2(-99, -99)
	var hit := o + n * (-o.y / n.y)
	return (Vector2(hit.x, hit.z) - origin()) / cell()


## 지금 놓여 있는 것들. 들어 올린 물건은 빼고 본다.
func others() -> Array:
	var out: Array = Game.save.layout.duplicate()
	if moving >= 0:
		out.remove_at(moving)
	return out


# ---------- 작업장 ----------

func _build_scene() -> void:
	scene = Node3D.new()
	add_child(scene)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("1a2426")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("8da9b8")
	env.ambient_light_energy = 0.68
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	# OpenGL(호환) 렌더러에서는 빛번짐이 배경 전체를 밝혀 끈다
	env.glow_enabled = RenderingServer.get_current_rendering_method() != "gl_compatibility"
	env.glow_intensity = 0.5
	env.glow_hdr_threshold = 1.1
	var we := WorldEnvironment.new()
	we.environment = env
	scene.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color("f5dab0")
	sun.light_energy = 1.42
	sun.rotation = Vector3(-0.75, 1.9, 0)
	sun.shadow_enabled = true
	scene.add_child(sun)
	cam = Camera3D.new()
	cam.fov = 32
	scene.add_child(cam)
	cam.position = cam_now[0]
	cam.look_at(cam_now[1])
	cam.make_current()
	var yard := Art.model("home/yard")
	var ys := yard_scale()
	if yard:
		yard.scale = Vector3(ys, 1, ys)
		scene.add_child(yard)
	else:
		yard = Node3D.new()
		yard.scale = Vector3(ys, 1, ys)
		scene.add_child(yard)
		Shapes.box(yard, Vector3(15.6, 0.6, 15.6), Vector3(0, -0.3, 0), "5b5f4e")
		Shapes.box(yard, Vector3(16.0, 0.3, 16.0), Vector3(0, -0.62, 0), "3a3f36")
		for i in 8:
			Shapes.box(yard, Vector3(1.75, 1.5 + 0.3 * (i % 3), 0.2), Vector3(-6.9 + i * 1.95, 0.8, -7.55), ["8c5230", "6a6f5c", "4a7a70"][i % 3])
			Shapes.box(yard, Vector3(0.2, 1.4 + 0.3 * (i % 2), 1.75), Vector3(-7.55, 0.8, -6.9 + i * 1.95), ["6a6f5c", "a0603a", "525c60"][i % 3])
	# 가운데 난로는 고정물이라 옮길 수 없다.
	for f in Game.house.fixed:
		var c := origin() + (Vector2(float(f.x), float(f.y)) + Vector2(float(f.w), float(f.h)) * 0.5) * cell()
		var at := Vector3(c.x, 0, c.y)
		Shapes.cyl(scene, 0.8, 0.4, at + Vector3(0, 0.2, 0), "3d4a3a")
		Shapes.cyl(scene, 0.5, 0.1, at + Vector3(0, 0.42, 0), "ff9a3d", 2.5)
		var l := OmniLight3D.new()
		l.light_color = Color("ffb04d")
		l.light_energy = 2.4
		l.omni_range = 7
		l.position = at + Vector3(0, 1.4, 0)
		scene.add_child(l)
	deco = Node3D.new()
	scene.add_child(deco)
	marks = Node3D.new()
	scene.add_child(marks)
	ghost = Node3D.new()
	scene.add_child(ghost)
	lines = Node3D.new()
	lines.visible = false
	scene.add_child(lines)
	var g: Array = Game.house.grid
	var o := origin()
	for i in int(g[0]) + 1:
		Shapes.box(lines, Vector3(0.04, 0.02, float(g[1]) * cell()), Vector3(o.x + i * cell(), 0.03, 0), "e9e2d0", 0.0, 0.28)
	for j in int(g[1]) + 1:
		Shapes.box(lines, Vector3(float(g[0]) * cell(), 0.02, 0.04), Vector3(0, 0.03, o.y + j * cell()), "e9e2d0", 0.0, 0.28)


func _build_pieces() -> void:
	for c in deco.get_children():
		deco.remove_child(c)
		c.queue_free()
	nodes.clear()
	var layout: Array = Game.save.layout
	for i in layout.size():
		var p: Dictionary = layout[i]
		var n := _model(p.id)
		n.position = center_of(p)
		n.rotation.y = PI / 2 * int(p.r)
		n.visible = i != moving
		deco.add_child(n)
		nodes.append(n)


## 물건 하나의 겉모습. 회전하지 않았을 때 가로가 x, 세로가 z다.
func _model(id: String) -> Node3D:
	var n := Node3D.new()
	var art := Art.model("home/" + id + ("_%d" % int(Game.save[id]) if Housing.is_facility(id) else ""))
	_glow(id, n)
	if art:
		n.add_child(art)
		return n
	if Housing.is_facility(id):
		var f := Node3D.new()
		f.scale = Vector3.ONE * (3.4 / 4.6)
		n.add_child(f)
		_facility(id, f)
		return n
	if Housing.item(id).has("cells"):
		_shaped(id, n)
		return n
	match id:
		"shelf":
			for s in [-1, 1]:
				for t in [-1, 1]:
					Shapes.box(n, Vector3(0.08, 1.9, 0.08), Vector3(0.42 * s, 0.95, 1.0 * t), "39424e")
			for h in 3:
				Shapes.box(n, Vector3(0.95, 0.06, 2.2), Vector3(0, 0.35 + h * 0.6, 0), "8c5230")
				for k in 2 + h % 2:
					Shapes.box(n, Vector3(0.5, 0.36, 0.5), Vector3(0.05 * (k % 2), 0.56 + h * 0.6, -0.65 + k * 0.62), ["4a7a70", "c9a25a", "6a6f5c"][(h + k) % 3])
		"crane":
			Shapes.box(n, Vector3(2.0, 0.25, 2.0), Vector3(0, 0.12, 0), "525c60")
			Shapes.cyl(n, 0.22, 2.6, Vector3(-0.6, 1.4, -0.6), "e3a83a")
			Shapes.box(n, Vector3(2.0, 0.22, 0.26), Vector3(0.2, 2.65, -0.6), "e3a83a")
			Shapes.box(n, Vector3(0.05, 1.1, 0.05), Vector3(0.95, 2.05, -0.6), "14181b")
			Shapes.box(n, Vector3(0.36, 0.2, 0.36), Vector3(0.95, 1.45, -0.6), "5fe3d0", 0.8)
			# 수리공의 집게 팔
			Shapes.box(n, Vector3(0.7, 0.5, 0.6), Vector3(0.45, 0.5, 0.5), "39424e")
			for s in [-1, 1]:
				Shapes.box(n, Vector3(0.1, 0.1, 0.5), Vector3(0.45 + 0.18 * s, 0.85, 0.75), "c8ccd2")
		"fan":
			Shapes.box(n, Vector3(1.0, 0.9, 0.5), Vector3(0, 0.45, 0.15), "4a5450")
			Shapes.cyl(n, 0.4, 0.12, Vector3(0, 0.55, -0.14), "2a3032").rotation.x = PI / 2
			var r := Node3D.new()
			r.position = Vector3(0, 0.55, -0.22)
			n.add_child(r)
			for k in 3:
				Shapes.box(r, Vector3(0.12, 0.62, 0.03), Vector3(0, 0, 0), "d8c48c").rotation.z = k * TAU / 3
			Shapes.ball(n, 0.09, Vector3(0, 0.55, -0.26), "ee6a45", 1.2)
		"dynamo":
			Shapes.box(n, Vector3(2.0, 0.3, 2.0), Vector3(0, 0.15, 0), "39424e")
			Shapes.cyl(n, 0.55, 1.2, Vector3(0, 0.9, 0), "2a3032")
			Shapes.cyl(n, 0.4, 1.0, Vector3(0, 1.0, 0), "5fe3d0", 2.0, 0.85)
			Shapes.cyl(n, 0.62, 0.12, Vector3(0, 1.55, 0), "e3a83a")
			for s in [-1, 1]:
				Shapes.box(n, Vector3(0.12, 0.12, 0.9), Vector3(0.75 * s, 0.38, 0.4), "14181b")
		"lamp":
			Shapes.cyl(n, 0.3, 0.12, Vector3(0, 0.06, 0), "39424e")
			Shapes.cyl(n, 0.06, 1.6, Vector3(0, 0.85, 0), "525c60")
			Shapes.box(n, Vector3(0.5, 0.36, 0.42), Vector3(0, 1.75, 0), "6a6f5c")
			Shapes.ball(n, 0.14, Vector3(0, 1.75, -0.22), "ffcf7a", 3.0)
		"shield":
			for k in 3:
				var b := Shapes.box(n, Vector3(0.78, 1.25, 0.16), Vector3(-0.78 + k * 0.78, 0.66, 0.08 * absf(k - 1)), ["c9b27c", "b3642f", "c9b27c"][k])
				b.rotation.y = 0.22 * (k - 1)
			Shapes.box(n, Vector3(2.2, 0.12, 0.5), Vector3(0, 0.06, 0.2), "39424e")
			Shapes.box(n, Vector3(0.5, 0.08, 0.04), Vector3(0, 1.0, -0.06), "14181b")
		"pot":
			for k in 3:
				var a := k * TAU / 3
				var at := Vector3(cos(a) * 0.26, 0.0, sin(a) * 0.26)
				var s := Shapes.ball(n, 0.24, at, "3f5a3a")
				s.scale = Vector3(1, 0.7, 1)
				Shapes.ball(n, 0.13, at + Vector3(0, 0.22, 0), ["6f9a4a", "86b05a", "6f9a4a"][k])
		"mast":
			Shapes.box(n, Vector3(0.7, 0.3, 0.7), Vector3(0, 0.15, 0), "525c60")
			Shapes.cyl(n, 0.12, 2.4, Vector3(0, 1.5, 0), "8c5230")
			for h in 3:
				Shapes.box(n, Vector3(0.7 - h * 0.18, 0.04, 0.04), Vector3(0, 2.0 + h * 0.3, 0), "c8ccd2")
			Shapes.ball(n, 0.07, Vector3(0, 2.78, 0), "ff5a45", 3.0)
		"sandbag":
			for k in 5:
				var at := Vector3(-0.27 + 0.54 * (k % 2), 0.12, -0.18 + 0.36 * int(k / 2)) if k < 4 else Vector3(0, 0.34, 0)
				var b := Shapes.box(n, Vector3(0.5, 0.22, 0.34), at, "b8a37a")
				b.rotation.y = 0.15 * (k - 2)
	return n


## 모양이 있는 물건. 칸마다 그 무리의 부품을 놓고, 이웃한 칸끼리 이어 붙인다.
## 돌리지 않은 모양을 상자 한가운데 기준으로 짓는다. 회전은 배치의 r로 노드를 돌린다.
func _shaped(id: String, n: Node3D) -> void:
	var cs := Housing.shape(id)
	var sz := Vector2i.ZERO
	for c in cs:
		sz = Vector2i(maxi(sz.x, c.x + 1), maxi(sz.y, c.y + 1))
	var k := cell()
	# 이웃이 가장 많은 칸이 기둥이나 코어가 서는 중심 칸이다.
	var hub := cs[0]
	var most := -1
	for c in cs:
		var nb := 0
		for d in Housing.SIDES:
			if (c + d) in cs:
				nb += 1
		if nb > most:
			most = nb
			hub = c
	var fam := Housing.family(id)
	for c in cs:
		var p := Vector3((c.x + 0.5 - sz.x * 0.5) * k, 0, (c.y + 0.5 - sz.y * 0.5) * k)
		for d in Housing.SIDES:
			if (c + d) in cs:
				# 오른쪽, 아래 이웃과의 이음매. 칸 사이 틈을 메워 한 덩어리로 보이게 한다.
				if d == Vector2i.RIGHT or d == Vector2i.DOWN:
					var m := p + Vector3(d.x, 0, d.y) * k * 0.5
					var along := Vector3(0.24, 0, 1.0) if d == Vector2i.RIGHT else Vector3(1.0, 0, 0.24)
					match fam:
						"shelf":
							for h in 3:
								Shapes.box(n, Vector3(along.x, 0.06, along.z), m + Vector3(0, 0.3 + 0.55 * h, 0), "8c5230" if id != "shelf_i" else "c9b27c")
						"fan":
							Shapes.box(n, Vector3(0.24, 0.6, 0.5) if d == Vector2i.RIGHT else Vector3(0.3, 0.3, 0.7), m + Vector3(0, 0.45, 0.15), "39424e")
						"dynamo":
							Shapes.box(n, Vector3(0.6, 0.12, 0.22) if d == Vector2i.RIGHT else Vector3(0.22, 0.12, 0.6), m + Vector3(0, 0.38, 0), "14181b")
		match fam:
			"shelf":
				var plank := "c9b27c" if id == "shelf_i" else "8c5230"
				for s in [-1, 1]:
					for t in [-1, 1]:
						Shapes.box(n, Vector3(0.07, 1.6, 0.07), p + Vector3(0.44 * s, 0.8, 0.44 * t), "39424e")
				for h in 3:
					Shapes.box(n, Vector3(1.0, 0.06, 1.0), p + Vector3(0, 0.3 + 0.55 * h, 0), plank)
					for j in 2:
						var tint: String = ["4a7a70", "c9a25a", "6a6f5c", "ee6a45"][(c.x + c.y + h + j) % 4] if id == "shelf_l" else ["4a7a70", "c9a25a", "6a6f5c"][(c.x + c.y + h + j) % 3]
						Shapes.box(n, Vector3(0.4, 0.28, 0.4), p + Vector3(-0.22 + 0.44 * j, 0.47 + 0.55 * h, 0.05 * (j - 0.5)), tint)
				if id == "shelf_i":
					# 파수병 장갑판의 주황 띠
					Shapes.box(n, Vector3(1.02, 0.08, 0.06), p + Vector3(0, 1.4, -0.5), "ee6a45")
			"crane":
				Shapes.box(n, Vector3(1.12, 0.25, 1.12), p + Vector3(0, 0.12, 0), "525c60")
				if c == hub:
					Shapes.cyl(n, 0.22, 2.6, p + Vector3(0, 1.4, 0), "e3a83a")
					Shapes.box(n, Vector3(0.26, 0.22, 2.0), p + Vector3(0, 2.65, -0.7), "e3a83a")
					Shapes.box(n, Vector3(0.05, 1.1, 0.05), p + Vector3(0, 2.05, -1.55), "14181b")
					Shapes.box(n, Vector3(0.36, 0.2, 0.36), p + Vector3(0, 1.45, -1.55), "5fe3d0", 0.8)
				else:
					# 방패차 차체 장갑
					var b := Shapes.box(n, Vector3(1.0, 0.5, 0.9), p + Vector3(0, 0.5, 0), "c9b27c")
					b.rotation.y = 0.08 * (c.x - c.y)
					Shapes.box(n, Vector3(1.02, 0.1, 0.2), p + Vector3(0, 0.62, 0.3), "b3642f")
					Shapes.box(n, Vector3(0.6, 0.4, 0.5), p + Vector3(0.1, 0.95, -0.1), "39424e")
					for s in [-1, 1]:
						Shapes.box(n, Vector3(0.08, 0.08, 0.45), p + Vector3(0.1 + 0.16 * s, 1.2, 0.2), "c8ccd2")
			"fan":
				Shapes.box(n, Vector3(1.0, 0.9, 0.5), p + Vector3(0, 0.45, 0.15), "4a5450")
				Shapes.cyl(n, 0.4, 0.12, p + Vector3(0, 0.55, -0.14), "2a3032").rotation.x = PI / 2
				var r := Node3D.new()
				r.position = p + Vector3(0, 0.55, -0.22)
				n.add_child(r)
				for j in 3:
					Shapes.box(r, Vector3(0.12, 0.62, 0.03), Vector3.ZERO, "d8c48c").rotation.z = j * TAU / 3 + c.x
				Shapes.ball(n, 0.09, p + Vector3(0, 0.55, -0.26), "ee6a45", 1.2)
			"dynamo":
				Shapes.box(n, Vector3(1.12, 0.3, 1.12), p + Vector3(0, 0.15, 0), "39424e")
				if c == hub:
					Shapes.cyl(n, 0.46, 1.1, p + Vector3(0, 0.85, 0), "2a3032")
					Shapes.cyl(n, 0.33, 0.95, p + Vector3(0, 0.95, 0), "5fe3d0", 2.0, 0.85)
					Shapes.cyl(n, 0.52, 0.12, p + Vector3(0, 1.45, 0), "e3a83a")
				else:
					Shapes.box(n, Vector3(0.9, 0.8, 0.7), p + Vector3(0, 0.7, 0), "525c60")
					Shapes.box(n, Vector3(0.6, 0.07, 0.05), p + Vector3(0, 0.85, -0.36), "5fe3d0", 1.6)
					Shapes.box(n, Vector3(0.92, 0.06, 0.72), p + Vector3(0, 1.12, 0), "e3a83a")
			"pipe":
				Shapes.box(n, Vector3(1.0, 0.08, 1.0), p + Vector3(0, 0.04, 0), "3a3f36")
				Shapes.box(n, Vector3(0.22, 0.36, 0.22), p + Vector3(0, 0.2, 0), "525c60")
				Shapes.ball(n, 0.21, p + Vector3(0, 0.45, 0), "6a6f5c")
				for d in Housing.SIDES:
					var to := Vector3(d.x, 0, d.y)
					if (c + d) in cs:
						var seg := Shapes.cyl(n, 0.15, k * 0.5, p + to * k * 0.25 + Vector3(0, 0.45, 0), "a0603a")
						if d.x != 0:
							seg.rotation.z = PI / 2
						else:
							seg.rotation.x = PI / 2
						var band := Shapes.cyl(n, 0.17, 0.08, p + to * k * 0.48 + Vector3(0, 0.45, 0), "e3a83a")
						if d.x != 0:
							band.rotation.z = PI / 2
						else:
							band.rotation.x = PI / 2


## 불빛은 모델 파일이 있어도 게임이 켠다.
func _glow(id: String, n: Node3D) -> void:
	var d: Array = {"dynamo": ["5fe3d0", 1.2, 3.5, Vector3(0, 1.4, 0)], "dynamo_l": ["5fe3d0", 1.2, 3.5, Vector3(0, 1.4, 0)], "lamp": ["ffcf7a", 1.6, 4.5, Vector3(0, 1.7, -0.4)]}.get(id, [])
	if d.is_empty():
		return
	var l := OmniLight3D.new()
	l.light_color = Color(d[0])
	l.light_energy = d[1]
	l.omni_range = d[2]
	l.position = d[3]
	n.add_child(l)


## 시설은 단계마다 부품이 눈에 보이게 늘어난다.
func _facility(id: String, n: Node3D) -> void:
	var lv := int(Game.save[id])
	Shapes.box(n, Vector3(4.6, 0.12, 4.6), Vector3(0, 0.06, 0), "6f7362" if lv == 0 else "7d7a63")
	match id:
		"bench":
			Shapes.box(n, Vector3(2.6, 0.16, 1.1), Vector3(0, 0.95, 0), "a0603a")
			for s in [-1, 1]:
				Shapes.box(n, Vector3(0.16, 0.9, 1.0), Vector3(1.1 * s, 0.5, 0), "5a4632")
			if lv >= 1:
				Shapes.box(n, Vector3(2.6, 1.3, 0.14), Vector3(0, 1.7, -0.6), "3f6f68")
				var g := Shapes.gun("hammer")
				g.position = Vector3(-0.3, 1.9, -0.45)
				g.rotation.y = PI / 2
				n.add_child(g)
			if lv >= 2:
				Shapes.cyl(n, 0.35, 1.5, Vector3(1.7, 0.8, -1.2), "7fd8ff", 0.8)
			if lv >= 3:
				Shapes.box(n, Vector3(3.6, 0.14, 3.0), Vector3(0, 2.8, -0.4), "b3642f")
				for s in [-1, 1]:
					Shapes.box(n, Vector3(0.14, 2.8, 0.14), Vector3(1.7 * s, 1.4, -1.8), "39424e")
		"armory":
			Shapes.box(n, Vector3(0.2, 1.8, 0.2), Vector3(0, 0.95, 0), "39424e")
			Shapes.box(n, Vector3(1.1, 1.0, 0.5), Vector3(0, 1.6, 0), "4f6f5d" if lv == 0 else "c9b27c")
			for i in lv:
				Shapes.box(n, Vector3(0.9, 1.6, 0.6), Vector3(-1.5 + i * 1.5, 0.85, -1.6), ["8c5230", "c8553d", "5d6a70"][i])
				Shapes.box(n, Vector3(0.5, 0.08, 0.06), Vector3(-1.5 + i * 1.5, 1.2, -1.28), "5fe3d0", 1.6)
		"garden":
			for i in 2 + lv * 2:
				var p := Vector3(-1.3 + (i % 3) * 1.3, 0, -1.0 + (i / 3) * 1.6)
				Shapes.box(n, Vector3(1.1, 0.35, 1.2), p + Vector3(0, 0.2, 0), "5a4632")
				for k in 4:
					Shapes.ball(n, 0.22 + 0.06 * lv, p + Vector3(-0.28 + 0.56 * (k % 2), 0.5 + 0.06 * lv, -0.3 + 0.6 * (k / 2)), ["6f9a4a", "86b05a"][k % 2])
		"store":
			for i in 2 + lv * 3:
				Shapes.box(n, Vector3(1.0, 0.9, 1.0), Vector3(-1.3 + (i % 3) * 1.25, 0.55 + (i / 6) * 0.95, -1.0 + ((i / 3) % 2) * 1.4), ["a0603a", "4a7a70", "c9a25a", "6a6f5c"][i % 4])


## 차지한 칸마다 바닥에 판을 깐다. 놓을 자리, 효과를 받는 시설 표시에 쓴다.
func _plate(p: Dictionary, hex: String, alpha: float, y := 0.05) -> void:
	for c in Housing.cells(p):
		var at := origin() + (Vector2(c) + Vector2(0.5, 0.5)) * cell()
		Shapes.box(marks, Vector3(cell() - 0.08, 0.03, cell() - 0.08), Vector3(at.x, y, at.y), hex, 0.6, alpha)


func _draw_held() -> void:
	for c in marks.get_children():
		marks.remove_child(c)
		c.queue_free()
	var key := "" if held.is_empty() else "%s|%d" % [held.id, int(held.r)]
	if key != ghost_key:
		ghost_key = key
		for c in ghost.get_children():
			ghost.remove_child(c)
			c.queue_free()
		if not held.is_empty():
			var m := _model(held.id)
			ghost.add_child(m)
			for mi in m.find_children("*", "MeshInstance3D", true, false):
				(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			for l in m.find_children("*", "OmniLight3D", true, false):
				l.visible = false
	if held.is_empty():
		return
	ghost.position = center_of(held) + Vector3(0, 0.15, 0)
	ghost.rotation.y = PI / 2 * int(held.r)
	var lay := others()
	var ok := Housing.fits(held, lay)
	# 놓을 수 있으면 흰 그림자, 없으면 붉은 그림자.
	var tint := Shapes.mat("e9e2d0" if ok else "ff7a65", 0.4, 0.55)
	for mi in ghost.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_override = tint
	_plate(held, "7be08a" if ok else "ff5a45", 0.45)
	# 효과를 주는 짝 시설: 닿아 있으면 청록, 아직 떨어져 있으면 흐린 겨자색으로 알려 준다.
	var want: String = Housing.fam(held.id).get("near", "")
	if want != "":
		var on := Housing.partners(held, lay)
		for q in lay:
			if Housing.is_facility(q.id) and (want == "*" or q.id == want):
				_plate(q, "5fe3d0" if q in on else "e3a83a", 0.38 if q in on else 0.16, 0.14)
		# 배관 시즌에는 효과를 잇는 배관 줄도 함께 밝힌다.
		if Housing.rule() == "pipe":
			for q in Housing.pipe_net(held, lay):
				_plate(q, "b79cff", 0.3, 0.12)


# ---------- 화면 ----------

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	ui = Control.new()
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(ui)
	var head := VBoxContainer.new()
	head.position = Vector2(22, 16)
	head.add_theme_constant_override("separation", 8)
	ui.add_child(head)
	var title := HBoxContainer.new()
	title.add_theme_constant_override("separation", 12)
	head.add_child(title)
	var mark: Control = Ui.icon("home_logo", 52, Ui.VERMILION)
	if mark == null:
		mark = ColorRect.new()
		mark.color = Ui.VERMILION
		mark.custom_minimum_size = Vector2(8, 0)
	title.add_child(mark)
	title.add_child(Ui.label("쿼터뷰 익스트랙션 프로토타입", 26, Ui.IVORY, true))
	var plate := PanelContainer.new()
	plate.add_theme_stylebox_override("panel", Ui.panel(Color(Ui.PLATE, 0.92), 12, 10))
	head.add_child(plate)
	res = HBoxContainer.new()
	res.add_theme_constant_override("separation", 20)
	plate.add_child(res)
	var dr := HBoxContainer.new()
	dr.add_theme_constant_override("separation", 12)
	head.add_child(dr)
	deco_btn = Ui.button("거점 꾸미기", Ui.SLATE, 17)
	deco_btn.custom_minimum_size = Vector2(150, 44)
	deco_btn.pressed.connect(set_edit.bind(true))
	dr.add_child(deco_btn)
	var sp := PanelContainer.new()
	sp.add_theme_stylebox_override("panel", Ui.panel(Color(Ui.PLATE, 0.92), 10, 10))
	sp.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dr.add_child(sp)
	deco_sum = Ui.label("", 15, Ui.TEAL)
	sp.add_child(deco_sum)

	cards = HBoxContainer.new()
	cards.add_theme_constant_override("separation", 10)
	cards.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	cards.offset_left = 22
	cards.offset_right = -SIDE - 22
	cards.offset_top = -164
	cards.offset_bottom = -20
	ui.add_child(cards)

	side = PanelContainer.new()
	side.add_theme_stylebox_override("panel", Ui.panel(Color(Ui.PLATE, 0.97), 0, 18))
	side.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	side.offset_left = -SIDE
	ui.add_child(side)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	side.add_child(v)
	slots = HBoxContainer.new()
	slots.add_theme_constant_override("separation", 8)
	v.add_child(slots)
	stash_btn = Ui.button("", Ui.SLATE, 16)
	stash_btn.custom_minimum_size.y = 42
	stash_btn.pressed.connect(_open_armory.bind(true))
	v.add_child(stash_btn)
	meds_row = HFlowContainer.new()
	meds_row.add_theme_constant_override("h_separation", 8)
	meds_row.add_theme_constant_override("v_separation", 6)
	v.add_child(meds_row)
	# 총 정보는 길어질 수 있어 위아래로 민다. 오른쪽 칸이 화면 밖으로 넘치지 않게 한다.
	info = VBoxContainer.new()
	info.add_theme_constant_override("separation", 5)
	info.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(info)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	v.add_child(row)
	var r := Ui.button("사격장", Ui.SLATE, 19)
	r.custom_minimum_size = Vector2(116, 66)
	r.pressed.connect(func(): go.emit("range"))
	row.add_child(r)
	var b := Ui.button("출격", Ui.MUSTARD, 30)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(func(): go.emit("raid"))
	row.add_child(b)
	armory = PanelContainer.new()
	armory.add_theme_stylebox_override("panel", Ui.panel(Color(Ui.PLATE, 0.97), 16, 18))
	armory.set_anchors_preset(Control.PRESET_FULL_RECT)
	armory.offset_left = 22
	armory.offset_top = 16
	armory.offset_right = -SIDE - 22
	armory.offset_bottom = -16
	armory.visible = false
	ui.add_child(armory)
	armory_box = VBoxContainer.new()
	armory_box.add_theme_constant_override("separation", 10)
	armory.add_child(armory_box)
	_build_edit_ui()


## 꾸미기 화면: 아래는 만들 수 있는 물건, 오른쪽 위는 손에 든 물건을 다루는 단추.
func _build_edit_ui() -> void:
	edit_ui = Control.new()
	edit_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	edit_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	edit_ui.visible = false
	ui.add_child(edit_ui)
	var bar := PanelContainer.new()
	bar.add_theme_stylebox_override("panel", Ui.panel(Color(Ui.PLATE, 0.95), 0, 12))
	bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bar.offset_top = -BAR
	edit_ui.add_child(bar)
	var sc := ScrollContainer.new()
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.scroll_deadzone = 12
	bar.add_child(sc)
	shop = HBoxContainer.new()
	shop.add_theme_constant_override("separation", 10)
	shop.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.add_child(shop)

	var top := VBoxContainer.new()
	top.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	top.offset_left = -560
	top.offset_right = -22
	top.offset_top = 16
	top.alignment = BoxContainer.ALIGNMENT_END
	top.add_theme_constant_override("separation", 8)
	edit_ui.add_child(top)
	var btns := HBoxContainer.new()
	btns.alignment = BoxContainer.ALIGNMENT_END
	btns.add_theme_constant_override("separation", 8)
	top.add_child(btns)
	for t in [["rotate", "돌리기", Ui.SLATE], ["stash", "보관", Ui.SLATE], ["cancel", "취소", Ui.SLATE], ["done", "완료", Ui.MUSTARD]]:
		var k := Ui.button(t[1], t[2], 18)
		k.custom_minimum_size = Vector2(104, 52)
		k.pressed.connect(_tool.bind(t[0]))
		btns.add_child(k)
		tools[t[0]] = k
	var hp := PanelContainer.new()
	hp.add_theme_stylebox_override("panel", Ui.panel(Color(Ui.PLATE, 0.92), 12, 10))
	top.add_child(hp)
	hint = Ui.label("", 15, Ui.IVORY)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size.x = 500
	hp.add_child(hint)
	# 왼쪽: 이번 시즌의 규칙. 시험용으로 시즌을 넘겨 볼 수 있다.
	var sb := PanelContainer.new()
	sb.add_theme_stylebox_override("panel", Ui.panel(Color(Ui.PLATE, 0.92), 12, 12))
	sb.position = Vector2(22, 124)
	sb.custom_minimum_size = Vector2(400, 0)
	edit_ui.add_child(sb)
	season_box = VBoxContainer.new()
	season_box.add_theme_constant_override("separation", 6)
	sb.add_child(season_box)
	var pp := PanelContainer.new()
	pp.add_theme_stylebox_override("panel", Ui.panel(Color(Ui.PLATE, 0.92), 12, 8))
	pp.size_flags_horizontal = Control.SIZE_SHRINK_END
	top.add_child(pp)
	parts_row = HBoxContainer.new()
	parts_row.add_theme_constant_override("separation", 12)
	pp.add_child(parts_row)


func set_edit(on: bool) -> void:
	if not on:
		_cancel()
	edit = on
	if on:
		armory_open = false
	side.visible = not on
	cards.visible = not on
	deco_btn.get_parent().visible = not on
	edit_ui.visible = on
	lines.visible = on
	refresh.call_deferred()


func _tool(k: String) -> void:
	match k:
		"rotate":
			if not held.is_empty():
				held.r = (int(held.r) + 1) % 4
				_after_held()
		"stash":
			_stash()
		"cancel":
			_cancel()
		"done":
			set_edit(false)


func _clear(n: Node) -> void:
	for c in n.get_children():
		n.remove_child(c)
		c.queue_free()


func refresh() -> void:
	# 미뤄 둔 갱신이 화면을 닫는 중이나 게임을 끄는 중에 돌면 아무것도 하지 않는다.
	if not is_inside_tree() or is_queued_for_deletion():
		return
	var s: Dictionary = Game.save
	_clear(res)
	for k in ["scrap", "chip", "core"]:
		res.add_child(Ui.amount(k, int(s[k]), Ui.IVORY, 20))
	res.add_child(Ui.label("출격 %d회 중 탈출 %d회" % [s.raids, s.escapes], 15, Ui.STONE))
	_build_pieces()
	_draw_held()
	var sum := Housing.effect_text(Housing.bonus(s.layout))
	deco_sum.text = "%s  ·  배치 효과  %s" % [Housing.season().name, sum if sum != "" else "없음"]
	if edit:
		_edit_refresh()
		return
	_clear(cards)
	for k in ["bench", "armory", "garden", "store"]:
		cards.add_child(_card(k))
	_clear(slots)
	for i in 2:
		var it := Game.loadout_item(i)
		var b := _gun_card(it, ["주무기", "보조 무기"][i], armory_open and i == slot, 92)
		b.pressed.connect(_pick_slot.bind(i))
		slots.add_child(b)
	stash_btn.text = "창고 닫기" if armory_open else "창고에서 고르기  ·  총 %d자루" % s.arms.size()
	Ui.paint(stash_btn, Ui.IVORY if armory_open else Ui.SLATE)
	_meds()
	_info()
	_armory()


static func _same(a, b) -> bool:
	if a is String or b is String:
		return a is String and b is String and a == b
	return int(a) == int(b)


## 출격 때 챙길 회복약. 누를 때마다 하나씩 늘고, 가진 수를 넘으면 0으로 돌아간다.
func _meds() -> void:
	_clear(meds_row)
	var s: Dictionary = Game.save
	meds_row.add_child(Ui.label("회복약 · 기본 %d" % Game.medkits(), 14, Ui.STONE))
	for k in Player.MED_ORDER:
		var have := int(s.meds.get(k, 0))
		if have <= 0:
			continue
		var n := mini(int(s.take.get(k, 0)), have)
		var b := Ui.button("%s %d/%d" % [Game.rules.meds[k].name, n, have], Ui.SLATE, 14)
		Ui.paint(b, Ui.IVORY if n > 0 else Ui.SLATE, Color("7be08a"))
		b.custom_minimum_size = Vector2(84, 30)
		b.pressed.connect(_take_med.bind(k))
		meds_row.add_child(b)


func _take_med(k: String) -> void:
	var have := int(Game.save.meds.get(k, 0))
	var n := int(Game.save.take.get(k, 0)) + 1
	Game.save.take[k] = 0 if n > have else n
	Game.store()
	refresh.call_deferred()


# ---------- 꾸미기 ----------

func _edit_refresh() -> void:
	var s: Dictionary = Game.save
	_clear(shop)
	for id in Game.house.order:
		shop.add_child(_shop_card(id))
	_clear(season_box)
	season_box.add_child(Ui.label(Housing.season().name, 18, Ui.MUSTARD, true))
	var rt := Ui.label(Housing.season().text, 14, Ui.IVORY)
	rt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rt.custom_minimum_size.x = 376
	season_box.add_child(rt)
	var nx := Ui.button("다음 시즌으로 (시험용)", Ui.SLATE, 14)
	nx.custom_minimum_size = Vector2(0, 38)
	nx.pressed.connect(_next_season)
	season_box.add_child(nx)
	_clear(parts_row)
	parts_row.alignment = BoxContainer.ALIGNMENT_END
	parts_row.add_child(Ui.label("가져온 부품", 15, Ui.STONE))
	for k in Game.FOE_ORDER:
		parts_row.add_child(Ui.tagged("foe_" + k, "%d" % int(s.parts.get(k, 0)), 16, Ui.IVORY if int(s.parts.get(k, 0)) > 0 else Color(Ui.STONE, 0.6), 26))
	tools.rotate.disabled = held.is_empty()
	tools.cancel.disabled = held.is_empty()
	tools.stash.disabled = held.is_empty() or Housing.is_facility(held.id)
	_hint()


func _hint() -> void:
	var sum := Housing.effect_text(Housing.bonus(Game.save.layout))
	var t := "배치 효과  " + (sum if sum != "" else "없음")
	if held.is_empty():
		t += "\n아래에서 물건을 고르거나, 놓인 물건을 눌러 옮긴다."
	else:
		var d := Housing.item(held.id)
		var f := Housing.fam(held.id)
		t = "%s  ·  %d칸" % [d.name, Housing.shape(held.id).size()]
		if Housing.is_facility(held.id):
			t += "\n시설은 옮길 수만 있다."
		else:
			t += "\n" + d.desc + ("" if f.is_empty() else ". " + f.rule)
		if not Housing.fits(held, others()):
			t += "\n여기에는 놓을 수 없다."
		elif not f.is_empty() or Housing.is_facility(held.id):
			# 놓기 전에 효과가 어떻게 달라지는지 보여 준다. 옮기는 중이면 원래 자리를 뺀 배치와 비교한다.
			var g := Housing.gain(held, others())
			t += "\n여기에 두면  " + (g if g != "" else "효과 변화 없음")
	hint.text = t


func _shop_card(id: String) -> Button:
	var d := Housing.item(id)
	var s: Dictionary = Game.save
	var have := int(s.stash.get(id, 0))
	var can := have > 0 or Housing.can_make(id)
	var off := have == 0 and not Housing.in_season(id)
	var on: bool = not held.is_empty() and held.id == id and moving < 0
	var b := Ui.button("", Ui.IVORY if on else Ui.SLATE)
	b.custom_minimum_size = Vector2(216, 0)
	b.pressed.connect(_take.bind(id))
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 12
	v.offset_right = -10
	v.offset_top = 8
	v.offset_bottom = -8
	v.add_theme_constant_override("separation", 3)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	var ink := Ui.INK if on else Ui.IVORY
	var h := HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var n := Ui.label(d.name, 17, ink, true)
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(n)
	h.add_child(_shape_icon(id, 9, Color(ink, 0.85)))
	v.add_child(h)
	var f := Housing.fam(id)
	var desc := Ui.label(("[%s] " % f.name if not f.is_empty() else "") + (d.desc if not off else "이번 시즌에는 나오지 않는 모양"), 13, Color(ink, 0.75))
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size = Vector2(190, 52)
	desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(desc)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(row)
	if have > 0:
		row.add_child(Ui.label("보관 %d개 · 바로 놓기" % have, 14, Ui.TEAL if not on else Ui.INK, true))
	else:
		var c: Array = d.get("cost", [0, 0, 0])
		for i in 3:
			if int(c[i]) > 0:
				var k: String = ["scrap", "chip", "core"][i]
				row.add_child(Ui.amount(k, int(c[i]), (ink if s[k] >= c[i] else Ui.VERMILION), 14))
		var parts: Dictionary = d.get("parts", {})
		for k in parts:
			var enough := int(s.parts.get(k, 0)) >= int(parts[k])
			# 부품이 둘 이상이면 이름을 빼고 그림과 개수만 적어 칸에 맞춘다.
			var pt := "%d" % int(parts[k]) if parts.size() > 1 else "%s %d" % [Game.foes[k].name, int(parts[k])]
			row.add_child(Ui.tagged("foe_" + k, pt, 14, ink if enough else Ui.VERMILION, 20))
	b.disabled = not can and not on
	return b


## 모양을 작은 칸 그림으로 보여 준다.
func _shape_icon(id: String, px: int, c: Color) -> Control:
	var box := Control.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sz := Vector2i.ZERO
	for q in Housing.shape(id):
		sz = Vector2i(maxi(sz.x, q.x + 1), maxi(sz.y, q.y + 1))
		var r := ColorRect.new()
		r.color = c
		r.position = Vector2(q) * (px + 2)
		r.size = Vector2(px, px)
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(r)
	box.custom_minimum_size = Vector2(sz) * (px + 2)
	return box


## 시험용: 시즌을 넘긴다. 놓인 물건과 보관품은 그대로 남고 규칙과 만들 수 있는 모양만 바뀐다.
func _next_season() -> void:
	Game.save.season = posmod(int(Game.save.get("season", 0)) + 1, Game.house.seasons.size())
	Game.store()
	Sfx.play("click")
	refresh()


## 아래 목록에서 물건을 집는다. 놓는 순간에 재료가 빠진다.
func _take(id: String) -> void:
	if not held.is_empty() and held.id == id and moving < 0:
		_cancel()
		return
	_cancel()
	var p := Housing.free_spot(id, others())
	if p.is_empty():
		_say("빈자리가 없다. 먼저 하나를 보관한다.")
		return
	held = p
	held_src = "stash" if int(Game.save.stash.get(id, 0)) > 0 else "make"
	_after_held()


func _pick_at(c: Vector2i) -> void:
	var i := Housing.at(c, Game.save.layout)
	if i < 0:
		return
	moving = i
	held = (Game.save.layout[i] as Dictionary).duplicate()
	held_src = "move"
	Sfx.play("click")
	refresh()


func _drop() -> bool:
	if held.is_empty():
		return false
	var lay := others()
	if not Housing.fits(held, lay):
		Sfx.play("empty")
		_say("여기에는 놓을 수 없다.")
		return false
	var s: Dictionary = Game.save
	match held_src:
		"make":
			if not Housing.can_make(held.id):
				_say("재료가 모자라다.")
				return false
			Housing.spend(held.id)
		"stash":
			s.stash[held.id] = int(s.stash.get(held.id, 0)) - 1
	if moving >= 0:
		s.layout[moving] = held.duplicate()
	else:
		s.layout.append(held.duplicate())
	held = {}
	moving = -1
	held_src = ""
	Sfx.play("crate")
	Game.store()
	refresh()
	return true


func _cancel() -> void:
	if held.is_empty():
		return
	held = {}
	moving = -1
	held_src = ""
	refresh()


## 들고 있던 물건을 창고에 넣는다. 다시 꺼내 놓을 때 재료가 들지 않는다.
func _stash() -> void:
	if held.is_empty() or Housing.is_facility(held.id):
		return
	var s: Dictionary = Game.save
	if moving >= 0:
		s.layout.remove_at(moving)
		s.stash[held.id] = int(s.stash.get(held.id, 0)) + 1
		Game.store()
	held = {}
	moving = -1
	held_src = ""
	refresh()


func _after_held() -> void:
	_draw_held()
	if edit:
		_edit_refresh()


func _say(t: String) -> void:
	if hint:
		hint.text = t


func _unhandled_input(e: InputEvent) -> void:
	if not edit:
		return
	if e is InputEventMouseMotion and not held.is_empty():
		_hover(e.position)
	elif e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_LEFT:
			if held.is_empty():
				var f := floor_at(e.position)
				_pick_at(Vector2i(floori(f.x), floori(f.y)))
			else:
				_hover(e.position)
				_drop()
		elif e.button_index == MOUSE_BUTTON_RIGHT:
			_cancel()
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_R: _tool("rotate")
			KEY_ESCAPE: _cancel()


## 손가락이나 마우스가 가리키는 곳에 물건의 한가운데가 오도록 맞춘다.
func _hover(screen: Vector2) -> void:
	var f := floor_at(screen)
	var s := Housing.size_of(held)
	var x := roundi(f.x - s.x * 0.5)
	var y := roundi(f.y - s.y * 0.5)
	if x != int(held.x) or y != int(held.y):
		held.x = x
		held.y = y
		_after_held()


## 장착 칸을 누르면 그 칸에 넣을 총을 창고에서 고른다.
func _pick_slot(i: int) -> void:
	slot = i
	show = Game.loadout_item(i)
	pick = Game.save.loadout[i]
	armory_open = true
	refresh.call_deferred()


func _open_armory(toggle := false) -> void:
	armory_open = not armory_open if toggle else true
	pick = Game.save.loadout[slot]
	show = Game.loadout_item(slot)
	page = 0
	refresh.call_deferred()


## 창고에서 고른 총. 고르기만 하면 오른쪽에 성능이 나오고, 장착은 단추로 한다.
func _pick_gun(ref) -> void:
	pick = ref
	show = Inv.basic(ref) if ref is String else Game.find_arm(ref)
	refresh.call_deferred()


## 고른 총을 지금 칸에 넣는다. 다른 칸에 있던 총이면 두 칸을 맞바꾼다.
func _equip_pick() -> void:
	if pick == null:
		return
	var l: Array = Game.save.loadout
	if _same(l[1 - slot], pick):
		l[1 - slot] = l[slot]
	l[slot] = pick
	Game._fix_loadout()
	Game.store()
	Sfx.play("loaded")
	refresh.call_deferred()


func _craft(id: String) -> void:
	var u := Game.craft(id)
	if u < 0:
		return
	Sfx.play("win")
	_pick_gun(u)


## 창고 화면. 기본 지급 총 둘, 창고의 총(등급 높은 것부터), 작업대 조립 순서로 보여 준다.
## 세로 스크롤 대신 쪽을 넘긴다.
func _armory() -> void:
	_clear(armory_box)
	armory.visible = armory_open and not edit
	if not armory.visible:
		return
	var s: Dictionary = Game.save
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	armory_box.add_child(head)
	head.add_child(Ui.label("창고", 26, Ui.IVORY, true))
	var sub := Ui.label("기본 지급 총이나 창고의 총만 들고 나갈 수 있다", 15, Ui.STONE)
	sub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sub.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(sub)
	for i in 2:
		var t := Ui.button(["주무기 칸", "보조 무기 칸"][i], Ui.SLATE, 15)
		Ui.paint(t, Ui.IVORY if i == slot else Ui.SLATE)
		t.custom_minimum_size = Vector2(112, 38)
		t.pressed.connect(_pick_slot.bind(i))
		head.add_child(t)
	var x := Ui.button("닫기", Ui.SLATE, 15)
	x.custom_minimum_size = Vector2(72, 38)
	x.pressed.connect(_open_armory.bind(true))
	head.add_child(x)

	var arms: Array = s.arms.duplicate()
	arms.sort_custom(func(a, b): return int(a.g) > int(b.g) or (int(a.g) == int(b.g) and Game.GUN_ORDER.find(a.id) < Game.GUN_ORDER.find(b.id)))
	var refs: Array = Game.BASIC.duplicate()
	for a in arms:
		refs.append(int(a.u))
	var per := PER_PAGE - 1 if refs.size() > PER_PAGE else PER_PAGE
	var pages := ceili(refs.size() / float(per))
	page = page % pages
	var g := GridContainer.new()
	g.columns = 4
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 10)
	armory_box.add_child(g)
	for ref in refs.slice(page * per, (page + 1) * per):
		var it: Dictionary = Inv.basic(ref) if ref is String else Game.find_arm(ref)
		var state := ""
		if _same(s.loadout[0], ref):
			state = "주무기"
		elif _same(s.loadout[1], ref):
			state = "보조 무기"
		var b := _gun_card(it, state, pick != null and _same(pick, ref), 100)
		b.pressed.connect(_pick_gun.bind(ref))
		g.add_child(b)
	if pages > 1:
		var nb := _tile("창고 총 %d자루" % arms.size(), "다음 쪽 %d/%d" % [page + 1, pages], 17, Ui.SLATE, Ui.STONE, 100)
		nb.pressed.connect(func():
			page += 1
			refresh.call_deferred())
		g.add_child(nb)

	# 고른 총을 지금 칸에 넣는 줄
	var act := HBoxContainer.new()
	act.add_theme_constant_override("separation", 12)
	armory_box.add_child(act)
	var it: Dictionary = {} if pick == null else (Inv.basic(pick) if pick is String else Game.find_arm(pick))
	var msg := "총을 골라 %s 칸에 넣는다" % ["주무기", "보조 무기"][slot]
	if not it.is_empty():
		msg = "%s · %s" % [Inv.gun_name(it), "기본 지급이라 죽어도 잃지 않는다" if it.get("free", false) else "들고 나가 죽으면 잃는다"]
	var ml := Ui.label(msg, 16, Inv.grade_color(it) if not it.is_empty() else Ui.STONE, true)
	ml.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ml.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	act.add_child(ml)
	var on := pick != null and _same(s.loadout[slot], pick)
	var eb := Ui.button("장착 중" if on else "%s 칸에 장착" % ["주무기", "보조 무기"][slot], Ui.MUSTARD, 17)
	eb.disabled = pick == null or on
	eb.custom_minimum_size = Vector2(190, 44)
	eb.pressed.connect(_equip_pick)
	act.add_child(eb)

	# 작업대 조립: 일반 등급 총을 재료로 만들어 창고에 넣는다.
	armory_box.add_child(Ui.label("작업대 조립 · 일반 등급 총을 만들어 창고에 넣는다 (작업대 %d단계)" % int(s.bench), 15, Ui.STONE))
	var cr := HBoxContainer.new()
	cr.add_theme_constant_override("separation", 10)
	armory_box.add_child(cr)
	for id in Game.rules.craft:
		cr.add_child(_craft_card(id))


## 총 한 자루 카드. 등급 색으로 바탕과 테두리를 칠하고, 희귀부터는 빛이 번진다.
func _gun_card(it: Dictionary, state: String, picked: bool, high: float) -> Button:
	var gc := Inv.grade_color(it)
	var gr := int(it.get("g", 0))
	var bg := Ui.SLATE.lerp(gc, 0.22 if gr > 0 else 0.0)
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size.y = high
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for st in [["normal", bg], ["hover", bg.lightened(0.08)], ["pressed", bg.darkened(0.12)]]:
		var p := Ui.panel(st[1], 12, 8)
		p.set_border_width_all(3 if picked else (2 if gr > 0 else 0))
		p.border_color = Ui.IVORY if picked else gc
		if gr >= 2:
			p.shadow_color = Color(gc, 0.5)
			p.shadow_size = 7
		b.add_theme_stylebox_override(st[0], p)
	b.pressed.connect(func(): Sfx.play("click"))
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 10
	v.offset_right = -8
	v.offset_top = 5
	v.offset_bottom = -5
	v.add_theme_constant_override("separation", 0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(top)
	var gl := Ui.label(Inv.grade(it).name, 13, gc if gr > 0 else Ui.STONE, true)
	gl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(gl)
	if state != "":
		top.add_child(Ui.label(state, 13, Ui.MUSTARD, true))
	var pic := Art.tex("ui/gun_" + it.id)
	if pic:
		var q := TextureRect.new()
		q.texture = pic
		q.modulate = gc.lightened(0.25) if gr > 0 else Ui.IVORY
		q.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		q.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		q.size_flags_vertical = Control.SIZE_EXPAND_FILL
		q.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(q)
	v.add_child(Ui.label(Game.guns[it.id].name, 17, Ui.IVORY, true))
	var trs: Array = it.get("tr", []).map(func(t): return String(Game.rules.traits[t].name))
	var foot := ", ".join(trs) if not trs.is_empty() else ("기본 지급 · 잃지 않음" if it.get("free", false) else "특성 없음")
	v.add_child(Ui.label(foot, 12, gc if not trs.is_empty() else Ui.STONE))
	Ui.see_through(v)
	return b


func _craft_card(id: String) -> Button:
	var open := Game.unlocked(id)
	var can := Game.can_craft(id)
	var b := Ui.button("", Ui.SLATE)
	Ui.paint(b, Ui.SLATE if open else Color(Ui.SLATE, 0.45))
	b.disabled = not can
	b.custom_minimum_size = Vector2(0, 74)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(_craft.bind(id))
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 10
	v.offset_top = 6
	v.add_theme_constant_override("separation", 2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	v.add_child(Ui.label(Game.guns[id].name + " 조립", 16, Ui.IVORY if open else Ui.STONE, true))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(row)
	if open:
		var c := Game.craft_cost(id)
		for i in c.size():
			if int(c[i]) > 0:
				var k: String = ["scrap", "chip", "core"][i]
				row.add_child(Ui.amount(k, int(c[i]), Ui.IVORY if int(Game.save[k]) >= int(c[i]) else Ui.VERMILION, 15))
	else:
		row.add_child(Ui.label("작업대 %d단계" % int(Game.guns[id].tier), 14, Ui.STONE))
	Ui.see_through(v)
	return b


func _upgrade(k: String) -> void:
	if Game.build(k):
		Sfx.play("win")
		refresh.call_deferred()


## 작은 설명 한 줄과 이름 한 줄로 된 버튼. 왼쪽 띠가 총 색이다.
func _tile(top: String, main_text: String, sz: int, c: Color, tag: Color, high: float) -> Button:
	var b := Ui.button("", c)
	Ui.paint(b, c, tag)
	b.custom_minimum_size.y = high
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 15
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", -2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ink := Ui.INK if c == Ui.IVORY else (Ui.IVORY if c.a > 0.5 else Ui.STONE)
	v.add_child(Ui.label(top, 13, Color(ink, 0.72)))
	v.add_child(Ui.label(main_text, sz, ink, true))
	b.add_child(v)
	return b


func _card(k: String) -> PanelContainer:
	var d: Dictionary = Game.rules.facilities[k]
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.add_theme_stylebox_override("panel", Ui.panel(Color(Ui.PLATE, 0.94), 14, 12))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	p.add_child(v)
	var top := HBoxContainer.new()
	v.add_child(top)
	top.add_theme_constant_override("separation", 8)
	var ic := Ui.icon("home_" + k, 28)
	if ic:
		top.add_child(ic)
	var name_l := Ui.label(d.name, 19, Ui.IVORY, true)
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(name_l)
	top.add_child(Gauge.make(float(Game.save[k]) / float(d.max), int(d.max), Ui.IVORY, Vector2(20 * int(d.max), 8)))
	var off := Housing.discount(k, Game.save.layout)
	v.add_child(Ui.label(d.desc + ("  · 발전기 -%d%%" % roundi(off * 100) if off > 0.0 else ""), 14, Ui.TEAL if off > 0.0 else Ui.STONE))
	var cost := Game.cost_of(k)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.size_flags_vertical = Control.SIZE_EXPAND | Control.SIZE_SHRINK_CENTER
	v.add_child(row)
	for i in cost.size():
		if cost[i] > 0:
			var id: String = ["scrap", "chip", "core"][i]
			# 모자란 재료만 붉게 칠해 무엇을 더 모을지 알려 준다.
			row.add_child(Ui.amount(id, int(cost[i]), Ui.IVORY if Game.save[id] >= cost[i] else Ui.VERMILION, 16))
	var can := Game.can_build(k)
	var b := Ui.button("완성" if cost.is_empty() else ("올리기" if can else "재료 부족"), Ui.MUSTARD, 16)
	b.disabled = not can
	b.custom_minimum_size.y = 38
	b.pressed.connect(_upgrade.bind(k))
	v.add_child(b)
	return p


func _info() -> void:
	_clear(info)
	if show.is_empty():
		show = Game.loadout_item(0)
	var d: Dictionary = Inv.stats(show)
	var head := HBoxContainer.new()
	info.add_child(head)
	head.add_theme_constant_override("separation", 10)
	head.add_child(Ui.label(d.name, 26, Inv.grade_color(show) if int(show.g) > 0 else Ui.IVORY, true))
	# 등급, 역할, PvPvE 분류(대인, 범용, 대기계)를 함께 적는다.
	head.add_child(Ui.label("%s · %s · %s" % [Inv.grade(show).name, d.role, d.get("class", "")], 18, Color(d.color).lightened(0.15)))
	var pic := Art.tex("ui/gun_" + show.id)
	if pic:
		var frame := PanelContainer.new()
		frame.add_theme_stylebox_override("panel", Ui.panel(Color(Ui.SLATE, 0.55), 14, 6))
		var q := TextureRect.new()
		q.texture = pic
		q.modulate = Ui.IVORY
		q.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		q.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		q.custom_minimum_size.y = 42
		frame.add_child(q)
		info.add_child(frame)
	var desc := Ui.label(d.desc, 16)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size.x = 380
	info.add_child(desc)
	# 등급이 붙은 총은 피해 배율과 특성을 보여 준다. 기본 지급품은 죽어도 잃지 않는다.
	var g := Inv.grade(show)
	var line := "피해 ×%.2f · 무게 %.1f" % [float(g.dmg), float(d.w)]
	line += " · 기본 지급, 잃지 않음" if show.get("free", false) else " · 들고 나가 죽으면 잃음"
	info.add_child(Ui.label(line, 14, Ui.STONE))
	# 특성은 이름만 한 줄로. 자세한 효과는 레이드 중 꾸러미 창에서 본다.
	var trs: Array = show.get("tr", []).map(func(t): return String(Game.rules.traits[t].name))
	if not trs.is_empty():
		info.add_child(Ui.label("특성 · " + ", ".join(trs), 15, Inv.grade_color(show)))
	var per_sec: float = int(d.pellets) * float(d.rps)
	for b in [["화력", float(d.dmg) * per_sec / 120.0, "power"], ["장갑 파괴", float(d.plate) * per_sec / 120.0, "plate"], ["약점 배율", (float(d.core) - 1.0) / 1.6, "core"], ["사거리", float(d.range) / 30.0, "range"], ["기동", (float(d.move) - 0.6) / 0.4, "move"], ["소음", float(d.noise) / 34.0, "noise"]]:
		var h := HBoxContainer.new()
		var l := Ui.tagged("home_" + b[2], b[0], 15, Ui.STONE, 18)
		l.custom_minimum_size.x = 98
		h.add_child(l)
		# 칸 단위로 끊어 총끼리 눈으로 바로 견준다.
		var v := clampf(roundf(b[1] * 12.0) / 12.0, 1.0 / 12.0, 1.0)
		h.add_child(Gauge.make(v, 12, Ui.VERMILION if b[0] == "소음" else Ui.IVORY, Vector2(284, 10)))
		info.add_child(h)
	info.add_child(_match("잘 푸는 적", d.good, Ui.GREEN))
	info.add_child(_match("고전하는 적", d.bad, Ui.VERMILION))


func _match(t: String, ids: Array, c: Color) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	var l := Ui.label(t, 15, Ui.STONE)
	l.custom_minimum_size.x = 88
	h.add_child(l)
	for k in ids:
		h.add_child(Ui.tagged("foe_" + k, Game.foes[k].name, 17, c, 30))
	return h


func _show_result() -> void:
	var ok: bool = result.ok
	var tone := Ui.GREEN if ok else Ui.RED
	var p := PanelContainer.new()
	var box := Ui.panel(Color(Ui.PLATE, 0.98), 22, 26)
	box.border_width_top = 8
	box.border_color = tone
	p.add_theme_stylebox_override("panel", box)
	var v := VBoxContainer.new()
	v.custom_minimum_size.x = 400
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	v.add_child(Ui.label("탈출 성공" if ok else "돌아오지 못했다", 36, tone, true))
	var sec := int(result.time)
	v.add_child(Ui.label("%d분 %02d초%s" % [sec / 60, sec % 60, " · " + result.way if ok else ""], 17, Ui.STONE))
	var b: Dictionary = result.bag
	var got := HBoxContainer.new()
	got.add_theme_constant_override("separation", 22)
	got.add_child(Ui.label("챙긴 것" if ok else "잃은 것", 17, Ui.STONE))
	for k in ["scrap", "chip", "core"]:
		got.add_child(Ui.amount(k, int(b[k]), Ui.IVORY if ok else Color(Ui.IVORY, 0.6), 22))
	v.add_child(got)
	# 총, 회복약, 부품. 탈출하면 창고로, 죽으면 함께 잃는다.
	var arms: Array = result.get("arms", [])
	if not arms.is_empty():
		var gr := HFlowContainer.new()
		gr.custom_minimum_size.x = 400
		gr.add_theme_constant_override("h_separation", 14)
		gr.add_child(Ui.label("가져온 총" if ok else "잃은 총", 17, Ui.STONE))
		for it in arms:
			gr.add_child(Ui.label(Inv.gun_name(it), 18, Inv.grade_color(it) if ok else Color(Inv.grade_color(it), 0.6), true))
		v.add_child(gr)
	var mm: Dictionary = result.get("meds", {})
	var ml := []
	for k in Player.MED_ORDER:
		if int(mm.get(k, 0)) > 0:
			ml.append("%s %d" % [Game.rules.meds[k].name, int(mm[k])])
	var pp: Dictionary = result.get("parts", {})
	var pl2 := []
	for k in Game.FOE_ORDER:
		if int(pp.get(k, 0)) > 0:
			pl2.append("%s %d" % [Game.foes[k].name, int(pp[k])])
	if not ml.is_empty() and ok:
		v.add_child(Ui.label("회복약 · " + ", ".join(ml), 16, Ui.GREEN))
	if not pl2.is_empty():
		v.add_child(Ui.label(("가져온 부품 · " if ok else "잃은 부품 · ") + ", ".join(pl2), 16, Ui.TEAL if ok else Ui.STONE))
	var down := HFlowContainer.new()
	down.custom_minimum_size.x = 400
	down.add_theme_constant_override("h_separation", 16)
	for id in Game.FOE_ORDER:
		if result.kills.has(id):
			down.add_child(Ui.tagged("foe_" + id, "%s %d" % [Game.foes[id].name, result.kills[id]], 16, Ui.IVORY, 32))
	if down.get_child_count() > 0:
		v.add_child(Ui.label("해체한 기계", 16, Ui.STONE))
		v.add_child(down)
	else:
		down.free()
	var h: Dictionary = result.hits
	var n: int = h.core + h.plate + h.body
	if n > 0:
		var r := HBoxContainer.new()
		r.add_theme_constant_override("separation", 12)
		r.add_child(Ui.label("약점 명중", 16))
		r.add_child(Gauge.make(float(h.core) / n, 10, Ui.TEAL, Vector2(220, 10)))
		r.add_child(Ui.label("%d%%" % roundi(100.0 * h.core / n), 18, Ui.TEAL, true))
		v.add_child(r)
	var c := Ui.button("확인", Ui.MUSTARD, 22)
	c.custom_minimum_size.y = 54
	c.pressed.connect(p.queue_free)
	v.add_child(c)
	ui.add_child(p)
	p.reset_size()
	var view := get_viewport().get_visible_rect().size
	p.position = Vector2((view.x - SIDE - p.size.x) / 2, (view.y - p.size.y) / 2 - 40)
