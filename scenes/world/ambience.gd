extends Node
## Background sound for the district, synthesized in code like the Sfx sounds (no audio files):
## morning and midday: water and birds; afternoon: water and a few birds; evening: water and the
## first crickets; night: crickets and frogs. It crossfades when the time of day changes.
## Stands in for recorded ambience until real sound is commissioned or licensed.

const RATE := 16000
const LOOP_SECONDS := 6.0
const VOLUME_DB := -14.0
const FADE_SECONDS := 2.0
## Which bed plays in each phase (morning, midday, afternoon, evening, night).
const PHASE_BED: Array[String] = ["day", "day", "afternoon", "evening", "night"]

static var _beds: Dictionary = {}  # built once, shared by every district instance

var current := ""  # the bed now playing
var _players: Array[AudioStreamPlayer] = []
var _active := 0


func _ready() -> void:
	if _beds.is_empty():
		_beds = {
			"day": _bed(1.0, 6, 0, 0),
			"afternoon": _bed(1.0, 2, 0, 0),
			"evening": _bed(0.8, 1, 1, 0),
			"night": _bed(0.4, 0, 3, 4),
		}
	for i in 2:
		var player := AudioStreamPlayer.new()
		player.volume_db = -80.0
		add_child(player)
		_players.append(player)
	GameState.time_changed.connect(_on_time_changed)
	_play(PHASE_BED[GameState.phase], true)


func _on_time_changed(_day: int, phase: int) -> void:
	_play(PHASE_BED[phase], false)


func _play(bed: String, instant: bool) -> void:
	if bed == current:
		return
	current = bed
	var old := _players[_active]
	_active = 1 - _active
	var new := _players[_active]
	new.stream = _beds[bed]
	new.play()
	if instant:
		new.volume_db = VOLUME_DB
		old.stop()
		return
	var tween := create_tween().set_parallel()
	tween.tween_property(new, "volume_db", VOLUME_DB, FADE_SECONDS).from(-40.0)
	tween.tween_property(old, "volume_db", -60.0, FADE_SECONDS)
	tween.chain().tween_callback(old.stop)


## One looping bed: soft water noise, plus a number of bird calls, cricket choruses and frog
## croaks placed at random moments in the loop.
func _bed(water: float, birds: int, crickets: int, frogs: int) -> AudioStreamWAV:
	var count := int(LOOP_SECONDS * RATE)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([water, birds, crickets, frogs])  # the same sound every run
	var smooth := 0.0
	var slow := 0.0
	for i in count:  # water: noise smoothed twice, slowly swelling
		smooth = lerpf(smooth, rng.randf_range(-1.0, 1.0), 0.08)
		slow = lerpf(slow, smooth, 0.3)
		samples[i] = slow * water * (0.55 + 0.25 * sin(TAU * i / count * 2.0))
	for b in birds:  # a bird: two or three quick rising chirps
		var start := rng.randi_range(0, count - RATE)
		var pitch := rng.randf_range(2200.0, 3400.0)
		for c in rng.randi_range(2, 3):
			_add_chirp(samples, start + c * int(0.11 * RATE), pitch, 0.06, 0.18)
	for k in crickets:  # crickets: a pulsing high tone across the whole loop
		var tone := rng.randf_range(4200.0, 4800.0)
		var rate := rng.randf_range(14.0, 20.0)
		for i in count:
			var pulse := maxf(sin(TAU * rate * i / RATE), 0.0)
			samples[i] += sin(TAU * tone * i / RATE) * pulse * pulse * 0.05
	for f in frogs:  # a frog: a low, rough croak
		var start := rng.randi_range(0, count - RATE)
		var pitch := rng.randf_range(140.0, 220.0)
		var length := int(0.25 * RATE)
		for i in length:
			var envelope := sin(PI * i / length)
			var rough := 1.0 + 0.5 * sin(TAU * 30.0 * i / RATE)
			samples[start + i] += sin(TAU * pitch * i / RATE) * rough * envelope * 0.22
	return _wav(samples)


func _add_chirp(samples: PackedFloat32Array, start: int, pitch: float, seconds: float, volume: float) -> void:
	var length := int(seconds * RATE)
	var phase := 0.0
	for i in length:
		var t := float(i) / length
		phase += TAU * pitch * (1.0 + 0.4 * t) / RATE  # rising chirp
		samples[start + i] += sin(phase) * sin(PI * t) * volume


func _wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = data
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_end = samples.size()
	return wav
