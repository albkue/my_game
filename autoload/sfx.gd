extends Node
## Small sound effects synthesized in code, so the grey box needs no audio files.
## Sfx.play("blip" | "choice" | "clue" | "water" | "day" | "caught" | "goal" | "thud" | "ring" | "chisel")

const RATE := 22050

var _streams := {}
var _players: Array[AudioStreamPlayer] = []


func _ready() -> void:
	_streams["blip"] = _tones([880.0], 0.035, 0.18)
	_streams["choice"] = _tones([660.0, 990.0], 0.05, 0.2)
	_streams["clue"] = _tones([660.0, 880.0, 1320.0], 0.09, 0.25)
	_streams["goal"] = _tones([523.0, 784.0], 0.08, 0.2)
	_streams["day"] = _tones([440.0, 554.0, 659.0], 0.14, 0.2)
	_streams["caught"] = _tones([330.0, 220.0], 0.14, 0.3)
	_streams["water"] = _noise(0.45, 0.16)
	_streams["thud"] = _tones([110.0, 90.0], 0.07, 0.4)  # a sound stone under the mallet
	_streams["ring"] = _tones([1480.0, 1500.0, 1480.0], 0.12, 0.25)  # a hollow one
	_streams["chisel"] = _noise(0.14, 0.3)
	for i in 4:
		var player := AudioStreamPlayer.new()
		add_child(player)
		_players.append(player)


func play(sound: String) -> void:
	for player in _players:
		if not player.playing:
			player.stream = _streams[sound]
			player.play()
			return


## A short melody: each frequency is one note that fades out.
func _tones(frequencies: Array, note_seconds: float, volume: float) -> AudioStreamWAV:
	var data := PackedByteArray()
	var count := int(note_seconds * RATE)
	for frequency in frequencies:
		for i in count:
			var fade := 1.0 - float(i) / count
			data.append(_byte(sin(TAU * frequency * i / RATE) * fade * volume))
	return _wav(data)


## Soft noise that swells and fades: water through a gate.
func _noise(seconds: float, volume: float) -> AudioStreamWAV:
	var data := PackedByteArray()
	var count := int(seconds * RATE)
	var smooth := 0.0
	for i in count:
		smooth = lerpf(smooth, randf_range(-1.0, 1.0), 0.15)
		data.append(_byte(smooth * sin(PI * i / count) * volume * 3.0))
	return _wav(data)


func _byte(sample: float) -> int:
	return int(clampf(sample, -1.0, 1.0) * 127.0) & 0xFF  # signed 8-bit PCM


func _wav(data: PackedByteArray) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_8_BITS
	wav.mix_rate = RATE
	wav.data = data
	return wav
