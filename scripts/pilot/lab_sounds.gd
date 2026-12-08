class_name LabSounds
extends Node
## Small sound effects generated in code (no audio assets): a pop when a mini copy appears,
## a glug while pouring, a plop when an ingredient lands and a chime when a potion is done.

const RATE := 22050

var _players := {}


func _ready() -> void:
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


func play(id: String) -> void:
	if _players.has(id):
		(_players[id] as AudioStreamPlayer).play()


func _add(id: String, length: float, db: float, f: Callable) -> void:
	var n := int(RATE * length)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var t := float(i) / RATE
		var fade := clampf((length - t) / 0.02, 0.0, 1.0)
		data.encode_s16(i * 2, int(clampf(float(f.call(t)) * fade, -1.0, 1.0) * 28000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = data
	var p := AudioStreamPlayer.new()
	p.stream = wav
	p.volume_db = db
	add_child(p)
	_players[id] = p


static func _noise(t: float) -> float:
	return fmod(sin(t * 12345.678) * 43758.5453, 1.0)
