class_name Art
extends RefCounted
## assets/ 안의 리소스를 찾는다. 파일이 없으면 null을 돌려주고, 부르는 쪽은 기존 도형을 쓴다.

const ROOT := "res://assets/"
static var found := {}


static func model(path: String) -> Node3D:
	var f := ROOT + "models/" + path + ".glb"
	return (load(f) as PackedScene).instantiate() as Node3D if ResourceLoader.exists(f) else null


## MultiMesh로 많이 까는 소품은 GLB 안의 첫 메시만 쓴다.
static func mesh(path: String) -> Mesh:
	var n := model(path)
	if n == null:
		return null
	var list := n.find_children("*", "MeshInstance3D", true, false)
	var m: Mesh = (list[0] as MeshInstance3D).mesh if not list.is_empty() else null
	n.free()
	return m


## 화면은 매 프레임 그리므로 한 번 찾은 결과를 기억한다.
static func tex(path: String) -> Texture2D:
	if not found.has(path):
		found[path] = null
		for ext in [".svg", ".png"]:
			var f: String = ROOT + path + ext
			if ResourceLoader.exists(f):
				found[path] = load(f)
				break
	return found[path]
