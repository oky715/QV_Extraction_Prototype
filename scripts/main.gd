extends Node
## 화면 전환: 거점, 레이드, 사격장.

var now: Node
var world: World


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		var a := args[0].trim_prefix("--")
		if a in ["test", "ttk", "bot", "pace", "stand", "duel", "touch", "shots", "models", "assets", "preview"]:
			Game.persist = false
			var t = load("res://tests/check_assets.gd" if a in ["assets", "preview"] else "res://tests/auto.gd").new()
			t.main = self
			t.job = a
			t.args = args
			add_child(t)
			return
	home({})


func _clear() -> void:
	get_tree().paused = false
	if now:
		now.queue_free()
		now = null
	world = null


func home(result: Dictionary) -> Home:
	_clear()
	var h := Home.new()
	h.result = result
	h.go.connect(start)
	now = h
	add_child(h)
	Sfx.bed("home")
	return h


func start(mode: String) -> World:
	_clear()
	world = World.new()
	now = world
	add_child(world)
	world.setup(mode)
	Sfx.bed("raid")
	if DisplayServer.get_name() != "headless":
		var layer := CanvasLayer.new()
		world.add_child(layer)
		var hud := Hud.new()
		hud.world = world
		layer.add_child(hud)
		world.hud = hud
		hud.quit.connect(_quit)
		if mode == "range":
			var p := RangePanel.new()
			p.world = world
			layer.add_child(p)
	if mode == "raid":
		Game.save.raids += 1
		world.finished.connect(_done)
	else:
		world.player.god = true
	return world


func _quit() -> void:
	if world.mode == "range":
		home({})
		return
	Game.store()
	world.set_meta("ok", false)
	world.set_meta("way", "")
	home(world._result())


func _done(r: Dictionary) -> void:
	if r.ok:
		Game.save.escapes += 1
		for k in ["scrap", "chip", "core"]:
			Game.save[k] += int(r.bag[k])
		r["parts"] = Game.bring_parts(r.kills)
	Game.store()
	home(r)
