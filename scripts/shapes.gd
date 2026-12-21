class_name Shapes
extends RefCounted
## 외부 모델 없이 상자와 원기둥만으로 모든 외형을 만든다.

static var mats := {}


static func mat(hex: String, glow := 0.0, alpha := 1.0) -> StandardMaterial3D:
	var k := "%s|%.2f|%.2f" % [hex, glow, alpha]
	if mats.has(k):
		return mats[k]
	var m := StandardMaterial3D.new()
	var c := Color(hex)
	c.a = alpha
	m.albedo_color = c
	m.roughness = 0.82
	m.metallic = 0.05
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = Color(hex)
		m.emission_energy_multiplier = glow
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mats[k] = m
	return m


static func add(parent: Node3D, mesh: Mesh, at: Vector3, hex: String, glow: float, alpha: float) -> MeshInstance3D:
	var i := MeshInstance3D.new()
	i.mesh = mesh
	i.position = at
	i.material_override = mat(hex, glow, alpha)
	if alpha < 1.0 or glow > 0.0:
		i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(i)
	return i


static func box(parent: Node3D, size: Vector3, at: Vector3, hex: String, glow := 0.0, alpha := 1.0) -> MeshInstance3D:
	var m := BoxMesh.new()
	m.size = size
	return add(parent, m, at, hex, glow, alpha)


static func cyl(parent: Node3D, r: float, h: float, at: Vector3, hex: String, glow := 0.0, alpha := 1.0, r2 := -1.0) -> MeshInstance3D:
	var m := CylinderMesh.new()
	m.bottom_radius = r
	m.top_radius = r if r2 < 0.0 else r2
	m.height = h
	m.radial_segments = 14
	m.rings = 1
	return add(parent, m, at, hex, glow, alpha)


static func ball(parent: Node3D, r: float, at: Vector3, hex: String, glow := 0.0, alpha := 1.0) -> MeshInstance3D:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = 14
	m.rings = 7
	return add(parent, m, at, hex, glow, alpha)


static func disc(parent: Node3D, r: float, hex: String, alpha: float) -> MeshInstance3D:
	var i := cyl(parent, r, 0.02, Vector3(0, 0.07, 0), hex, 0.0, alpha)
	(i.mesh as CylinderMesh).radial_segments = 40
	return i


## 총 여섯 자루. 윤곽만 보고 구분되도록 길이, 두께, 특징 부품을 다르게 둔다.
static func gun(id: String) -> Node3D:
	var art := Art.model("guns/" + id)
	if art:
		return art
	var n := Node3D.new()
	var c: String = Game.guns[id].color
	match id:
		"sparrow":
			box(n, Vector3(0.09, 0.14, 0.34), Vector3(0, 0, -0.1), "2c3338")
			cyl(n, 0.06, 0.34, Vector3(0, 0.02, -0.42), c).rotation.x = PI / 2
			box(n, Vector3(0.08, 0.2, 0.1), Vector3(0, -0.14, 0.02), "5a4632")
		"swarm":
			box(n, Vector3(0.13, 0.18, 0.5), Vector3(0, 0, -0.15), "2c3338")
			box(n, Vector3(0.09, 0.36, 0.12), Vector3(0, -0.24, -0.16), c)
			cyl(n, 0.035, 0.16, Vector3(0, 0.02, -0.46), "14181b").rotation.x = PI / 2
		"longpole":
			box(n, Vector3(0.12, 0.17, 0.72), Vector3(0, 0, -0.2), "2c3338")
			box(n, Vector3(0.13, 0.08, 0.44), Vector3(0, 0.02, -0.38), c)
			cyl(n, 0.035, 0.42, Vector3(0, 0.02, -0.76), "14181b").rotation.x = PI / 2
			box(n, Vector3(0.08, 0.26, 0.13), Vector3(0, -0.2, -0.16), "14181b")
			box(n, Vector3(0.1, 0.16, 0.26), Vector3(0, -0.03, 0.26), "5a4632")
		"hammer":
			for s in [-1, 1]:
				cyl(n, 0.06, 0.72, Vector3(0.065 * s, 0.03, -0.46), "2c3338").rotation.x = PI / 2
			box(n, Vector3(0.22, 0.14, 0.3), Vector3(0, -0.05, -0.5), c)
			box(n, Vector3(0.14, 0.2, 0.42), Vector3(0, -0.04, 0.08), "5a4632")
		"spark":
			box(n, Vector3(0.2, 0.22, 0.42), Vector3(0, 0, -0.1), "39424e")
			for i in 3:
				cyl(n, 0.14 - i * 0.02, 0.05, Vector3(0, 0.02, -0.38 - i * 0.13), c, 1.2).rotation.x = PI / 2
			ball(n, 0.07, Vector3(0, 0.02, -0.78), c, 2.5)
		"awl":
			box(n, Vector3(0.14, 0.18, 0.5), Vector3(0, 0, 0), "2c3338")
			for s in [-1, 1]:
				box(n, Vector3(0.04, 0.1, 1.15), Vector3(0.06 * s, 0.03, -0.75), "c8ccd2")
			box(n, Vector3(0.05, 0.04, 1.0), Vector3(0, 0.03, -0.7), c, 2.0)
			box(n, Vector3(0.08, 0.1, 0.22), Vector3(0, 0.17, -0.05), "14181b")
	return n
