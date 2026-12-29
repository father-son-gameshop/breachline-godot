class_name Sfx
extends RefCounted
## Placeholder sounds made in code (no files, no downloads). Replace with CC0 recordings later.

const RATE := 22050
static var _bank: Dictionary = {}


static func bank() -> Dictionary:
	if _bank.is_empty():
		_bank = _make()
	return _bank


## Noise (one-pole low-passed) plus a falling tone, both fading out. `lp` 0..1: higher = brighter.
static func _synth(dur: float, decay: float, noise_amp: float, lp: float, tone_hz: float, tone_amp: float, tone_drop: float, seed_value: int) -> PackedFloat32Array:
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var f := 0.0
	var phase := 0.0
	for i in n:
		var t := float(i) / RATE
		var env := exp(-t * decay) * minf(1.0, t * 800.0)   # tiny fade-in: no click
		f += lp * (rng.randf_range(-1.0, 1.0) - f)
		phase += TAU * tone_hz * (1.0 - tone_drop * t / dur) / RATE
		out[i] = (f * noise_amp + sin(phase) * tone_amp) * env
	return out


static func _wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32767.0))
	w.data = bytes
	return w


static func _mix_into(dest: PackedFloat32Array, src: PackedFloat32Array, at_seconds: float) -> void:
	var start := int(at_seconds * RATE)
	for i in src.size():
		if start + i < dest.size():
			dest[start + i] += src[i]


static func _make() -> Dictionary:
	var b := {}
	var sand: Array = []
	var stone: Array = []
	var wood: Array = []
	for v in 3:
		sand.append(_wav(_synth(0.16, 26.0, 0.9, 0.22, 70.0, 0.35, 0.3, 11 + v)))
		stone.append(_wav(_synth(0.12, 38.0, 0.8, 0.6, 190.0, 0.3, 0.2, 21 + v)))
		wood.append(_wav(_synth(0.18, 28.0, 0.4, 0.3, 115.0, 0.7, 0.2, 31 + v)))
	b["step_sand"] = sand
	b["step_stone"] = stone
	b["step_wood"] = wood
	var shots: Array = []
	for v in 2:
		var s := _synth(0.45, 12.0, 1.0, 0.75, 95.0, 0.8, 0.6, 41 + v)
		_mix_into(s, _synth(0.06, 60.0, 1.0, 0.95, 0.0, 0.0, 0.0, 51 + v), 0.0)  # sharp crack
		shots.append(_wav(s))
	b["shot"] = shots
	# Reload: magazine out, magazine in, bolt.
	var r := PackedFloat32Array()
	r.resize(int(1.9 * RATE))
	_mix_into(r, _synth(0.08, 40.0, 0.7, 0.5, 260.0, 0.4, 0.3, 61), 0.15)
	_mix_into(r, _synth(0.10, 35.0, 0.6, 0.5, 200.0, 0.5, 0.2, 62), 0.95)
	_mix_into(r, _synth(0.14, 25.0, 0.8, 0.7, 320.0, 0.3, 0.1, 63), 1.55)
	b["reload"] = _wav(r)
	b["empty"] = _wav(_synth(0.06, 50.0, 0.5, 0.6, 400.0, 0.3, 0.0, 71))
	b["hit"] = _wav(_synth(0.09, 45.0, 0.2, 0.5, 900.0, 0.5, 0.0, 72))
	b["hurt"] = _wav(_synth(0.2, 20.0, 0.5, 0.3, 160.0, 0.6, 0.4, 73))
	b["bounce"] = _wav(_synth(0.12, 38.0, 0.5, 0.4, 140.0, 0.6, 0.2, 74))
	b["boom"] = _wav(_synth(1.8, 3.2, 1.0, 0.12, 48.0, 0.9, 0.3, 75))
	b["shot_rifle"] = shots
	b["shot_marksman"] = [_wav(_with_crack(_synth(0.6, 8.0, 1.0, 0.6, 75.0, 0.9, 0.5, 80), 80))]
	b["shot_pistol"] = [_wav(_with_crack(_synth(0.26, 18.0, 1.0, 0.8, 130.0, 0.6, 0.5, 81), 81))]
	b["shot_smg"] = [_wav(_with_crack(_synth(0.2, 22.0, 1.0, 0.85, 110.0, 0.5, 0.4, 82), 82)), _wav(_with_crack(_synth(0.2, 22.0, 1.0, 0.85, 115.0, 0.5, 0.4, 92), 93))]
	b["shot_shotgun"] = [_wav(_with_crack(_synth(0.55, 9.0, 1.0, 0.55, 70.0, 0.9, 0.5, 83), 83))]
	b["shot_sniper"] = [_wav(_with_crack(_synth(1.0, 5.0, 1.0, 0.5, 60.0, 1.0, 0.6, 84), 84))]
	b["shot_lmg"] = [_wav(_with_crack(_synth(0.35, 12.0, 1.0, 0.65, 80.0, 0.8, 0.5, 85), 85))]
	b["shot_launcher"] = [_wav(_synth(0.8, 5.5, 0.9, 0.25, 55.0, 1.0, 0.4, 86))]
	# Smoke: canister pop, then a hiss that swells while the cloud builds and dies away.
	var sm := _synth(3.0, 1.1, 0.3, 0.55, 0.0, 0.0, 0.0, 87)
	for i in sm.size():
		sm[i] *= minf(1.0, float(i) / (0.35 * RATE))
	_mix_into(sm, _synth(0.25, 14.0, 0.9, 0.2, 85.0, 0.9, 0.5, 96), 0.0)
	b["smoke"] = _wav(sm)
	b["pickup"] = _wav(_synth(0.14, 28.0, 0.15, 0.6, 520.0, 0.6, -0.8, 88))
	b["buy"] = _wav(_synth(0.16, 20.0, 0.1, 0.5, 700.0, 0.5, 0.0, 89))
	b["beep"] = _wav(_synth(0.22, 5.0, 0.0, 0.0, 880.0, 0.55, 0.0, 90))
	b["tick"] = _wav(_synth(0.05, 60.0, 0.2, 0.6, 1200.0, 0.4, 0.0, 91))
	b["ding"] = _wav(_synth(0.28, 12.0, 0.0, 0.0, 1500.0, 0.5, 0.0, 94))
	_use_recordings(b)
	return b


## Replaces the code-made sounds with the CC0 recordings in assets/sounds/ (see CREDITS.md) where the files exist.
static func _use_recordings(b: Dictionary) -> void:
	for cls in ["pistol", "smg", "rifle", "marksman", "sniper", "shotgun", "lmg", "launcher"]:
		var shots := _load_numbered("res://assets/sounds/shot_%s_%%d.wav" % cls)
		if not shots.is_empty():
			b["shot_" + cls] = shots
	var hiss := _load_numbered("res://assets/sounds/smoke_hiss_%d.wav", 1)
	if not hiss.is_empty():
		b["smoke"] = hiss
	var sand: Array = []
	var stone: Array = []
	for side in ["L", "R"]:
		sand.append_array(_load_numbered("res://assets/sounds/steps/sand_%s%%d.ogg" % side, 1))
		stone.append_array(_load_numbered("res://assets/sounds/steps/stone_%s%%d.ogg" % side, 1))
	var wood := _load_numbered("res://assets/sounds/steps/wood_%d.ogg", 1)
	if not sand.is_empty():
		b["step_sand"] = sand
	if not stone.is_empty():
		b["step_stone"] = stone
	if not wood.is_empty():
		b["step_wood"] = wood


## Loads path_pattern with 0, 1, 2 ... until a number is missing. (Not a folder listing: that differs in exported games.)
static func _load_numbered(path_pattern: String, first: int = 0) -> Array:
	var out: Array = []
	var n := first
	while ResourceLoader.exists(path_pattern % n):
		out.append(load(path_pattern % n))
		n += 1
	return out


static func _with_crack(s: PackedFloat32Array, seed_value: int) -> PackedFloat32Array:
	_mix_into(s, _synth(0.06, 60.0, 1.0, 0.95, 0.0, 0.0, 0.0, seed_value + 100), 0.0)
	return s


static var _last: Dictionary = {}


## One sound for the key; never the same clip twice in a row when there is a choice.
static func pick(key: String) -> AudioStream:
	var v: Variant = bank()[key]
	if v is Array:
		var arr: Array = v
		var s: AudioStream = arr.pick_random()
		if arr.size() > 1 and s == _last.get(key):
			s = arr[(arr.find(s) + 1) % arr.size()]
		_last[key] = s
		return s
	return v


static func shot_of(gun_class: String) -> AudioStream:
	return pick("shot_" + gun_class)


static func step_for(surface: String) -> AudioStream:
	return pick("step_" + surface)


## A sound at a place in the world (louder near, quiet far). Frees itself.
static func play_at(parent: Node, stream: AudioStream, pos: Vector3, db: float = 0.0, unit_size: float = 8.0, max_dist: float = 80.0) -> void:
	var p := AudioStreamPlayer3D.new()
	p.stream = stream
	p.volume_db = db
	p.unit_size = unit_size
	p.max_distance = max_dist
	p.pitch_scale = randf_range(0.93, 1.07)
	parent.add_child(p)
	p.global_position = pos
	p.finished.connect(p.queue_free)
	p.play()


## A sound with no place (the player's own steps, gun and hurt).
static func play_ui(parent: Node, stream: AudioStream, db: float = 0.0, pitch: float = 1.0) -> void:
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = db
	p.pitch_scale = pitch * randf_range(0.95, 1.05)
	parent.add_child(p)
	p.finished.connect(p.queue_free)
	p.play()
