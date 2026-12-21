extends Node
## 리소스 검사와 미리보기.
##   godot --headless --path . -- --assets [일부 이름,일부 이름]      규격 검사, 없는 리소스 목록
##   godot --path . -- --preview models/foes/sentry 그림.png   여섯 방향 미리보기 (창이 필요하다)

var main: Node
var job := ""
var args: PackedStringArray
var bad := 0


func _ready() -> void:
	if job == "preview":
		await _preview(args[1], args[2])
	else:
		_check(args[1] if args.size() > 1 else "")
	get_tree().quit(1 if bad > 0 else 0)


func _check(only: String) -> void:
	var list: Array = JSON.parse_string(FileAccess.get_file_as_string("res://tools/asset_spec.json"))
	var done := 0
	var todo := PackedStringArray()
	var order := {}
	for i in list.size():
		order[list[i].id] = i
	list.sort_custom(func(a, b): return a.priority < b.priority if a.priority != b.priority else order[a.id] < order[b.id])
	for s in list:
		if only != "" and not Array(only.split(",")).any(func(o): return o.strip_edges() in s.id):
			continue
		var f := _file(s)
		if f == "":
			todo.append("  %d순위  %s" % [s.priority, s.id])
			continue
		var err: PackedStringArray = {"model": _model, "audio": _audio, "icon": _icon}[s.type].call(s, f)
		if err.is_empty():
			done += 1
			print("통과  ", s.id)
		else:
			bad += 1
			print("실패  ", s.id)
			for e in err:
				print("      ", e)
	print("\n없음 %d개" % todo.size())
	for t in todo:
		print(t)
	print("\n통과 %d, 실패 %d, 없음 %d" % [done, bad, todo.size()])


func _file(s: Dictionary) -> String:
	for ext in {"model": [".glb"], "audio": [".wav"], "icon": [".svg", ".png"]}[s.type]:
		var f: String = "res://assets/" + s.id + ext
		if FileAccess.file_exists(f):
			return f
	return ""


func _vec(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


func _model(s: Dictionary, f: String) -> PackedStringArray:
	var err := PackedStringArray()
	var scene = load(f)
	if not scene is PackedScene:
		err.append("불러오지 못했다. 먼저 --import를 실행한다")
		return err
	var n: Node3D = scene.instantiate()
	for k in s.nodes:
		if not n.has_node(k):
			err.append("맨 위 단계에 노드가 없다: " + k)
	for k in ["Eye", "Lamp"]:
		if k in s.nodes and n.has_node(k) and not n.get_node(k) is MeshInstance3D:
			err.append(k + " 노드는 메시여야 한다")
	for i in int(s.legs) + 1:
		if n.has_node("Leg_%d" % i) != (i < int(s.legs)):
			err.append("다리는 Leg_0부터 %d개여야 한다" % int(s.legs))
			break
	for k in s.pos:
		if n.has_node(k) and (n.get_node(k) as Node3D).position.distance_to(_vec(s.pos[k])) > 0.03:
			err.append("%s 기준점 %s, 있어야 할 곳 %s" % [k, (n.get_node(k) as Node3D).position, _vec(s.pos[k])])
	var meshes := n.find_children("*", "MeshInstance3D", true, false)
	if meshes.is_empty():
		err.append("메시가 없다")
		n.free()
		return err
	if s.get("single", false) and meshes.size() != 1:
		err.append("타일로 까는 소품은 메시가 하나여야 한다. 지금 %d개" % meshes.size())
	var box := _bounds(n)
	var lo := _vec(s.min)
	var hi := _vec(s.max)
	for i in 3:
		var tol := maxf(0.04, (hi[i] - lo[i]) * 0.12) if not s.get("single", false) else 0.04
		if box.position[i] < lo[i] - tol or box.end[i] > hi[i] + tol:
			err.append("%s축 범위 %.2f ~ %.2f, 허용 %.2f ~ %.2f" % ["xyz"[i], box.position[i], box.end[i], lo[i] - tol, hi[i] + tol])
		elif not s.get("loose", false) and box.size[i] < (hi[i] - lo[i]) * 0.7:
			err.append("%s축 크기 %.2f, 너무 작다. 기준 %.2f" % ["xyz"[i], box.size[i], hi[i] - lo[i]])
	var tris := 0
	var surf := 0
	for m in meshes:
		for i in m.mesh.get_surface_count():
			surf += 1
			var a: Array = m.mesh.surface_get_arrays(i)
			tris += (a[Mesh.ARRAY_INDEX].size() if a[Mesh.ARRAY_INDEX] else a[Mesh.ARRAY_VERTEX].size()) / 3
	if tris > int(s.tris):
		err.append("삼각형 %d개, 한도 %d개" % [tris, int(s.tris)])
	if surf > 40:
		err.append("면 묶음(재질 × 메시) %d개, 한도 40개" % surf)
	n.free()
	return err


func _bounds(n: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for m in n.find_children("*", "MeshInstance3D", true, false):
		var t := Transform3D()
		var p: Node = m
		while p != n:
			t = (p as Node3D).transform * t
			p = p.get_parent()
		for i in m.mesh.get_surface_count():
			for v in m.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
				if first:
					out = AABB(t * v, Vector3.ZERO)
					first = false
				else:
					out = out.expand(t * v)
	return out


func _audio(s: Dictionary, f: String) -> PackedStringArray:
	var err := PackedStringArray()
	for tail in ["", "_2", "_3", "_4"]:
		var g := f.replace(".wav", tail + ".wav")
		if not FileAccess.file_exists(g):
			continue
		var b := FileAccess.get_file_as_bytes(g)
		var at := 12
		var rate := 0
		var ch := 0
		var bits := 0
		while at + 8 <= b.size():
			var id := b.slice(at, at + 4).get_string_from_ascii()
			var n := b.decode_u32(at + 4)
			if id == "fmt ":
				ch = b.decode_u16(at + 10)
				rate = b.decode_u32(at + 12)
				bits = b.decode_u16(at + 22)
			elif id == "data":
				if bits != 16 or rate != 44100 or (ch != 1 and not s.get("loop", false)):
					err.append("%s: %d Hz %d비트 %d채널. 44100 Hz 16비트 모노여야 한다" % [g.get_file(), rate, bits, ch])
					break
				var sec := float(n) / (rate * ch * 2)
				if sec > float(s.max) + 0.02:
					err.append("%s: 길이 %.2f초, 한도 %.2f초" % [g.get_file(), sec, s.max])
				var top := 0
				for i in range(at + 8, mini(at + 8 + n, b.size() - 1), 2):
					top = maxi(top, absi(b.decode_s16(i)))
				var db := 20.0 * log(maxf(top, 1) / 32768.0) / log(10.0)
				if db > -0.5 or db < -14.0:
					err.append("%s: 가장 큰 소리 %.1f dB, -14 ~ -0.5 사이여야 한다" % [g.get_file(), db])
				break
			at += 8 + n + n % 2
		if rate == 0:
			err.append(g.get_file() + ": WAV 파일이 아니다")
	return err


func _icon(s: Dictionary, f: String) -> PackedStringArray:
	var err := PackedStringArray()
	var t = load(f)
	if not t is Texture2D:
		err.append("불러오지 못했다. 먼저 --import를 실행한다")
		return err
	if t.get_size() != Vector2(s.size[0], s.size[1]):
		err.append("크기 %s, 있어야 할 크기 %s" % [t.get_size(), s.size])
	var img: Image = t.get_image()
	if img.is_compressed():
		img.decompress()
	if img.get_pixel(0, 0).a > 0.05:
		err.append("배경이 투명하지 않다")
	var tint := false
	for y in range(0, img.get_height(), 3):
		for x in range(0, img.get_width(), 3):
			var c := img.get_pixel(x, y)
			if c.a > 0.5 and minf(c.r, minf(c.g, c.b)) < 0.9:
				tint = true
	if tint:
		err.append("흰색 한 가지로만 그린다. 색은 게임이 입힌다")
	return err


## 게임과 같은 빛과 카메라 각도로 앞, 옆, 뒤, 위와 실제 화면 크기를 한 장에 담는다.
func _preview(id: String, out: String) -> void:
	if DisplayServer.get_name() == "headless":
		print("미리보기는 --headless 없이 실행한다")
		bad = 1
		return
	var n := Art.model(id.trim_prefix("models/"))
	if n == null:
		print("모델이 없다: ", id)
		bad = 1
		return
	var view := SubViewport.new()
	view.size = Vector2i(480, 480)
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)
	World.light(view)
	var cam := Camera3D.new()
	cam.fov = 34
	view.add_child(cam)
	view.add_child(n)
	if n.has_node("Eye"):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color("ff4d3d")
		m.emission_enabled = true
		m.emission = Color("ff4d3d")
		m.emission_energy_multiplier = 2.2
		(n.get_node("Eye") as MeshInstance3D).material_override = m
	var box := _bounds(n)
	var mid := box.get_center()
	var r := box.size.length() * 0.5
	var sheet := Image.create(1440, 960, false, Image.FORMAT_RGBA8)
	# 앞은 -z다. [수평 각도, 올려다보는 정도, 거리]
	var shots := [[PI - 0.6, 0.9, r * 4.2], [PI, 0.15, r * 4.2], [PI / 2, 0.15, r * 4.2], [0.6, 0.9, r * 4.2], [PI - 0.6, 1.5, r * 4.2], [PI - 0.6, 0.9, 41.0]]
	for i in shots.size():
		var s: Array = shots[i]
		cam.position = mid + Vector3(sin(s[0]) * cos(s[1]), sin(s[1]), cos(s[0]) * cos(s[1])) * float(s[2])
		cam.look_at(mid, Vector3.UP)
		for k in 3:
			await RenderingServer.frame_post_draw
		var img := view.get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		sheet.blit_rect(img, Rect2i(0, 0, 480, 480), Vector2i(i % 3 * 480, i / 3 * 480))
	if sheet.save_png(out) != OK:
		print("그림을 저장하지 못했다: ", out)
		bad = 1
	else:
		print("저장: ", out, "  크기 ", box.size.snapped(Vector3.ONE * 0.01))
