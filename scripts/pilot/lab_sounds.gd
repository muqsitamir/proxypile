class_name LabSounds
extends Node
## Sound effects generated in code (no audio assets).
## Feedback: pop (a mini copy appears), wrong (soft bonk), whoosh (a miss flies home), glug / plop (pouring), ding (an ingredient is
## in; pitch climbs step by step), bell + chime (dish served), stamp (order ticket stamped).
## Ambience (3D, call add_ambience): a pot simmering and a bird outside the window now and then.
## Critters: squeak (the mouse), meow (the cat on a served dish), chirp() (the bird on the sill).

const RATE := 22050
## Major pentatonic steps for the climbing "ding".
const LADDER := [1.0, 1.125, 1.25, 1.5, 1.667, 2.0, 2.25, 2.5, 3.0, 3.333]

var _players := {}
var _chirp: AudioStreamPlayer3D
var _chirp_wait := 6.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	_add("pop", 0.07, -8.0, func(t: float) -> float:
		return sin(TAU * (500.0 + 1800.0 * t / 0.07) * t) * exp(-t * 55.0))
	_add("glug", 0.9, -6.0, func(t: float) -> float:
		# Three gulps of a falling bubble tone.
		var k := fmod(t, 0.3)
		var f := 180.0 + 260.0 * exp(-k * 14.0)
		return sin(TAU * f * k) * exp(-k * 9.0) * 0.8 + _noise(t) * 0.05 * exp(-k * 20.0))
	_add("plop", 0.25, -4.0, func(t: float) -> float:
		var f := 320.0 + 700.0 * (t / 0.25)
		return sin(TAU * f * t) * exp(-t * 18.0))
	_add("chime", 1.6, -5.0, func(t: float) -> float:
		var v := 0.0
		var notes := [523.25, 659.25, 783.99, 1046.5]
		for i in notes.size():
			var start := i * 0.12
			if t >= start:
				var u := t - start
				v += (sin(TAU * notes[i] * u) + 0.3 * sin(TAU * notes[i] * 2.0 * u)) * exp(-u * 2.6) * 0.3
		return v)
	_add("wrong", 0.32, -9.0, func(t: float) -> float:
		var f := 233.0 if t < 0.13 else 175.0
		var u := t if t < 0.13 else t - 0.15
		if u < 0.0:
			return 0.0
		return (sin(TAU * f * u) + 0.3 * sin(TAU * f * 3.0 * u)) * exp(-u * 14.0) * 0.8)
	var lp := [0.0]
	_add("whoosh", 0.4, -10.0, func(t: float) -> float:
		var k := 0.04 + 0.3 * sin(PI * t / 0.4)
		lp[0] = lp[0] + (_noise(t) - lp[0]) * k
		return lp[0] * sin(PI * t / 0.4) * 2.2)
	_add("ding", 0.8, -10.0, func(t: float) -> float:
		var f := 660.0
		return (sin(TAU * f * t) * exp(-t * 4.0) + 0.45 * sin(TAU * f * 2.76 * t) * exp(-t * 7.0)
			+ 0.2 * sin(TAU * f * 5.4 * t) * exp(-t * 12.0)) * 0.6)
	# A mouse: two tiny rising squeaks.
	_add("squeak", 0.3, -16.0, func(t: float) -> float:
		var v := 0.0
		for s in [0.0, 0.14]:
			var u: float = t - s
			if u >= 0.0 and u < 0.09:
				v += sin(TAU * (2600.0 + 9000.0 * u) * u) * sin(PI * u / 0.09) * 0.7
		return v)
	# A sleepy cat: a soft "mew" (pitch rises then falls, a few harmonics).
	var ph := [0.0, -1.0]
	_add("meow", 0.7, -15.0, func(t: float) -> float:
		var f := 480.0 + 260.0 * sin(PI * minf(t / 0.55, 1.0)) - 120.0 * (t / 0.7)
		if ph[1] < 0.0 or t < ph[1]:
			ph[0] = 0.0
		ph[0] += TAU * f / RATE
		ph[1] = t
		var open := sin(PI * minf(t / 0.6, 1.0))
		var v := sin(ph[0]) * 0.6 + sin(ph[0] * 2.0) * 0.35 * open + sin(ph[0] * 3.0) * 0.25 * open + sin(ph[0] * 4.0) * 0.1
		return v * minf(t / 0.04, 1.0) * exp(-maxf(t - 0.45, 0.0) * 8.0) * 0.7)
	# Service bell: two strikes.
	_add("bell", 1.7, -6.0, func(t: float) -> float:
		var v := 0.0
		for s in [0.0, 0.2]:
			var u: float = t - s
			if u >= 0.0:
				v += (sin(TAU * 1568.0 * u) + 0.5 * sin(TAU * 1568.0 * 2.4 * u) * exp(-u * 4.0)
					+ 0.25 * sin(TAU * 1568.0 * 4.1 * u) * exp(-u * 8.0)) * exp(-u * 2.4) * 0.4
		return v)
	_add("stamp", 0.2, -5.0, func(t: float) -> float:
		var f := 140.0 * exp(-t * 6.0) + 50.0
		return sin(TAU * f * t) * exp(-t * 22.0) + _noise(t) * exp(-t * 90.0) * 0.5)


func play(id: String, pitch := 1.0) -> void:
	if _players.has(id):
		var p: Node = _players[id]
		p.set("pitch_scale", pitch)
		p.call("play")


func stop(id: String) -> void:
	if _players.has(id):
		_players[id].call("stop")


## "ding" tuned to step `i` of a dish, so a dish climbs a little tune.
func play_step(i: int) -> void:
	play("ding", LADDER[i % LADDER.size()])


## Simmering pot (looping, at `pot`) and a bird chirping now and then at `window`.
func add_ambience(pot: Node3D, window: Node3D) -> void:
	var simmer := _simmer_samples(3.0)
	var p := _player_3d(_wav(simmer, true), -14.0, pot)
	p.unit_size = 1.5
	p.autoplay = true
	p.play()
	_chirp = _player_3d(_wav(_samples(0.7, func(t: float) -> float:
		var v := 0.0
		for s in [0.0, 0.16, 0.3]:
			var u: float = t - s
			if u >= 0.0 and u < 0.11:
				var f := 2600.0 + 1700.0 * (u / 0.11) + 250.0 * sin(TAU * 38.0 * u)
				v += sin(TAU * f * u) * sin(PI * u / 0.11) * 0.6
		return v), false), -16.0, window)
	_chirp.unit_size = 3.0


## The bird on the sill sings (and the next random chirp waits a while).
func chirp() -> void:
	if _chirp == null:
		return
	_chirp.pitch_scale = _rng.randf_range(0.95, 1.25)
	_chirp.play()
	_chirp_wait = _rng.randf_range(9.0, 20.0)


func _process(delta: float) -> void:
	if _chirp == null:
		return
	_chirp_wait -= delta
	if _chirp_wait <= 0.0:
		_chirp.pitch_scale = _rng.randf_range(0.85, 1.2)
		_chirp.play()
		_chirp_wait = _rng.randf_range(9.0, 20.0)


func _add(id: String, length: float, db: float, f: Callable) -> void:
	var p := AudioStreamPlayer.new()
	p.stream = _wav(_samples(length, f), false)
	p.volume_db = db
	add_child(p)
	_players[id] = p


func _player_3d(stream: AudioStreamWAV, db: float, at: Node3D) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = stream
	p.volume_db = db
	at.add_child(p)
	return p


func _samples(length: float, f: Callable) -> PackedFloat32Array:
	var n := int(RATE * length)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / RATE
		var fade := clampf((length - t) / 0.02, 0.0, 1.0)
		out[i] = float(f.call(t)) * fade
	return out


## Random small bubble blips over a low rumble; loops seamlessly.
func _simmer_samples(length: float) -> PackedFloat32Array:
	var n := int(RATE * length)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var lp := 0.0
	for i in n:
		lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.02
		out[i] = lp * 0.5
	for b in 70:
		var start := rng.randi_range(0, n - 1)
		var f := rng.randf_range(280.0, 900.0)
		var a := rng.randf_range(0.15, 0.45)
		var len := int(RATE * 0.05)
		for k in len:
			var u := float(k) / RATE
			var idx := (start + k) % n
			out[idx] += sin(TAU * (f + 2000.0 * u) * u) * exp(-u * 70.0) * a
	return out


func _wav(samples: PackedFloat32Array, loop: bool) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 28000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = data
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = samples.size()
	return wav


static func _noise(t: float) -> float:
	return fmod(sin(t * 12345.678) * 43758.5453, 1.0)
