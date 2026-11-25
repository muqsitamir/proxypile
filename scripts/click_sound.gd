class_name ClickSound
extends AudioStreamPlayer
## Short "click" played when a step is completed. Generated in code (no audio assets).


func _ready() -> void:
	var rate := 44100
	var n := int(rate * 0.06)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var t := float(i) / rate
		var env := exp(-t * 70.0)
		var v := (sin(TAU * 1800.0 * t) * 0.6 + sin(TAU * 3100.0 * t) * 0.3) * env
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 30000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.data = data
	stream = wav
	volume_db = -4.0
