extends Node
## 모든 소리를 실행할 때 합성한다. 외부 음원이 없다.

const RATE := 22050
var bank := {}
var pool: Array[AudioStreamPlayer3D] = []
var flat: Array[AudioStreamPlayer] = []
var i3 := 0
var i2 := 0
var last := {}
var muted := false
var bed_p: AudioStreamPlayer


func _ready() -> void:
	muted = DisplayServer.get_name() == "headless"
	if muted:
		return
	# 이름: [길이, 시작음, 끝음, 잡음 비율, 감쇠, 세기]
	var r := {
		"sparrow": [0.09, 900, 300, 0.75, 34, 0.35], "swarm": [0.1, 320, 110, 0.8, 34, 0.5], "longpole": [0.17, 240, 70, 0.82, 22, 0.75],
		"hammer": [0.34, 150, 40, 0.85, 11, 1.0], "spark": [0.11, 1800, 500, 0.35, 24, 0.4], "awl": [0.5, 900, 45, 0.5, 8, 1.0],
		"e_shot": [0.13, 520, 180, 0.55, 24, 0.5], "hit_body": [0.07, 420, 200, 0.6, 40, 0.4], "hit_plate": [0.14, 1500, 1250, 0.25, 26, 0.38],
		"hit_core": [0.14, 700, 1300, 0.12, 22, 0.5], "break": [0.5, 900, 120, 0.7, 8, 0.9], "boom": [0.7, 110, 28, 0.85, 6, 1.0],
		"die": [0.55, 340, 50, 0.5, 7, 0.7], "vent": [0.75, 80, 60, 0.97, 4, 0.42], "beep": [0.09, 1250, 1250, 0.0, 12, 0.4],
		"rev": [0.85, 90, 260, 0.35, 0.8, 0.5], "charge": [0.6, 130, 70, 0.6, 3, 0.8], "slam": [0.5, 80, 30, 0.7, 8, 1.0],
		"siren": [0.9, 620, 900, 0.05, 1.2, 0.5], "alert": [0.2, 600, 1000, 0.05, 8, 0.4], "huh": [0.18, 500, 420, 0.05, 10, 0.3],
		"dash": [0.2, 240, 90, 0.9, 13, 0.4], "reload": [0.12, 500, 300, 0.6, 26, 0.35], "loaded": [0.1, 700, 900, 0.5, 30, 0.4], "shell": [0.08, 420, 380, 0.5, 34, 0.35],
		"empty": [0.05, 1500, 1400, 0.4, 50, 0.3], "heal": [0.4, 500, 900, 0.0, 5, 0.3], "hurt": [0.2, 190, 80, 0.5, 14, 0.8], "step": [0.07, 130, 80, 0.85, 42, 0.5],
		"crate": [0.3, 260, 520, 0.4, 9, 0.5], "click": [0.05, 800, 700, 0.1, 40, 0.3], "win": [0.9, 440, 880, 0.0, 3, 0.4], "lose": [1.1, 300, 60, 0.15, 2.5, 0.5]}
	for k in r:
		bank[k] = _files(k)
		if bank[k].is_empty():
			bank[k] = [_synth(r[k])]
	for n in 20:
		var p := AudioStreamPlayer3D.new()
		p.unit_size = 14.0
		p.max_distance = 60.0
		p.attenuation_filter_cutoff_hz = 9000
		add_child(p)
		pool.append(p)
	for n in 8:
		var p := AudioStreamPlayer.new()
		add_child(p)
		flat.append(p)


## assets/audio/이름.wav, 이름_2.wav, 이름_3.wav 순서로 있는 만큼 찾는다.
func _files(k: String) -> Array:
	var out := []
	for tail in ["", "_2", "_3", "_4"]:
		var f: String = "res://assets/audio/" + k + tail + ".wav"
		if ResourceLoader.exists(f):
			out.append(load(f))
	return out


## 배경음. assets/audio/bed_home.wav, bed_raid.wav가 있으면 반복해서 튼다.
func bed(id: String) -> void:
	if muted:
		return
	if bed_p == null:
		bed_p = AudioStreamPlayer.new()
		bed_p.volume_db = -14.0
		add_child(bed_p)
	bed_p.stop()
	var f := "res://assets/audio/bed_" + id + ".wav"
	if ResourceLoader.exists(f):
		var s: AudioStreamWAV = load(f)
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_end = int(s.get_length() * s.mix_rate)
		bed_p.stream = s
		bed_p.play()


func _synth(s: Array) -> AudioStreamWAV:
	var n := int(float(s[0]) * RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	var ph := 0.0
	var lp := 0.0
	for i in n:
		var t := float(i) / n
		ph += lerpf(s[1], s[2], sqrt(t)) / RATE
		var tone := signf(sin(ph * TAU)) * 0.4 + sin(ph * TAU) * 0.6
		lp = lerpf(lp, randf_range(-1, 1), 0.55)
		var v := lerpf(tone, lp * 1.5, s[3]) * exp(-float(s[4]) * t * float(s[0])) * minf(1.0, i / 40.0) * minf(1.0, (n - i) / 200.0) * float(s[5])
		data.encode_s16(i * 2, int(clampf(v, -1, 1) * 26000))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = data
	return w


func play(id: String, at := Vector2.INF, db := 0.0) -> void:
	if muted or not bank.has(id):
		return
	var now := Time.get_ticks_msec()
	if now - int(last.get(id, -999)) < 28:
		return
	last[id] = now
	if at == Vector2.INF:
		var p := flat[i2 % flat.size()]
		i2 += 1
		p.stream = bank[id].pick_random()
		p.volume_db = db - 6.0
		p.pitch_scale = randf_range(0.95, 1.05)
		p.play()
	else:
		var p := pool[i3 % pool.size()]
		i3 += 1
		p.stream = bank[id].pick_random()
		p.position = Vector3(at.x, 1, at.y)
		p.volume_db = db - 3.0
		p.pitch_scale = randf_range(0.93, 1.07)
		p.play()
