extends Node
class_name CozyAmbience

## Zero-dependency synthesized relaxing ambient audio bed + Phase 2 tactile SFX:
## lapping water, breeze, day birds, dusk/night crickets, oar splash, gate rush, chime.

var _player: AudioStreamPlayer
var _playback: AudioStreamGeneratorPlayback
var _sample_rate: float = 22050.0
var _phase: float = 0.0
var _lp_noise: float = 0.0
var _night_mix: float = 0.0
var _bird_timer: float = 2.5
var _bird_t: float = 0.0
var _bird_freq: float = 1760.0
var _bird_active: bool = false
var _rng := RandomNumberGenerator.new()

# One-shot SFX envelopes
var _splash_env: float = 0.0
var _splash_decay: float = 4.2
var _gate_env: float = 0.0
var _chime_t: float = -1.0
var _chime_freq: float = 659.25

# Sounds that come from one place in the world
var trickle: AudioStreamPlayer3D
var _creak: AudioStreamPlayer3D
var _scrape: AudioStreamPlayer3D


func _ready() -> void:
	_rng.seed = 4421
	_player = AudioStreamPlayer.new()
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = _sample_rate
	gen.buffer_length = 0.25
	_player.stream = gen
	_player.volume_db = -13.0
	add_child(_player)
	_player.play()
	_playback = _player.get_stream_playback() as AudioStreamGeneratorPlayback


func setup_places(spout_pos: Vector3) -> void:
	trickle = _place_sound(_make_trickle(), -12.0, 15.0)
	trickle.position = spout_pos
	trickle.play()
	_creak = _place_sound(_make_creak(), -7.0, 24.0)
	_scrape = _place_sound(_make_scrape(), -9.0, 20.0)


func play_creak(pos: Vector3) -> void:
	_creak.position = pos
	_creak.play()


func play_scrape(pos: Vector3) -> void:
	_scrape.position = pos
	_scrape.play()


func _place_sound(stream: AudioStreamWAV, volume: float, reach: float) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = stream
	p.volume_db = volume
	p.unit_size = 4.0
	p.max_distance = reach
	add_child(p)
	return p


## Two-second loop: thin water hiss with small falling drops.
func _make_trickle() -> AudioStreamWAV:
	var n: int = int(_sample_rate * 2.0)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var last: float = 0.0
	for i in range(n):
		var white: float = _rng.randf_range(-1.0, 1.0)
		buf[i] = (white - last) * 0.05
		last = white
	for _d in range(34):
		var start: int = _rng.randi() % n
		var f: float = _rng.randf_range(900.0, 2100.0)
		var amp: float = _rng.randf_range(0.08, 0.22)
		for k in range(int(_sample_rate * 0.05)):
			var t: float = float(k) / _sample_rate
			buf[(start + k) % n] += sin(TAU * (f + t * 9000.0) * t) * exp(-70.0 * t) * amp
	return _to_wav(buf, true)


## Slow stick-and-slip of loaded timber.
func _make_creak() -> AudioStreamWAV:
	var n: int = int(_sample_rate * 1.1)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var phase: float = 0.0
	for i in range(n):
		var t: float = float(i) / _sample_rate
		phase += lerpf(34.0, 19.0, t / 1.1) / _sample_rate
		var tick: float = exp(-9.0 * fposmod(phase, 1.0))
		buf[i] = tick * (sin(TAU * 170.0 * t) * 0.6 + sin(TAU * 263.0 * t) * 0.3) * sin(PI * t / 1.1) * 0.6
	return _to_wav(buf, false)


## One short drag of a fingertip over rough stone.
func _make_scrape() -> AudioStreamWAV:
	var n: int = int(_sample_rate * 0.4)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var low: float = 0.0
	for i in range(n):
		var t: float = float(i) / _sample_rate
		low += (_rng.randf_range(-1.0, 1.0) - low) * 0.35
		buf[i] = low * sin(PI * t / 0.4) * (0.6 + 0.4 * sin(TAU * 31.0 * t)) * 0.6
	return _to_wav(buf, false)


func _to_wav(buf: PackedFloat32Array, looped: bool) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(buf.size() * 2)
	for i in range(buf.size()):
		bytes.encode_s16(i * 2, int(clampf(buf[i], -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = int(_sample_rate)
	wav.data = bytes
	if looped:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_end = buf.size()
	return wav


func set_night_mix(v: float) -> void:
	_night_mix = clampf(v, 0.0, 1.0)


func play_splash(strength: float = 1.0) -> void:
	_splash_env = clampf(strength, 0.3, 1.2)
	_splash_decay = 4.8


func play_gate_rush() -> void:
	_gate_env = 1.0


func play_chime(pitch_mult: float = 1.0) -> void:
	_chime_freq = 659.25 * clampf(pitch_mult, 0.5, 2.0) # Warm E5 pentatonic base
	_chime_t = 0.0


func _process(delta: float) -> void:
	if not _playback:
		return
	var frames: int = _playback.get_frames_available()
	var dt: float = 1.0 / _sample_rate

	for _i in range(frames):
		_phase += dt
		var white: float = _rng.randf_range(-1.0, 1.0)
		_lp_noise += (white - _lp_noise) * 0.025
		var water_swell: float = 0.65 + 0.35 * sin(_phase * 0.45)
		var sample: float = _lp_noise * water_swell * 0.52

		# Gentle dusk/night cricket pulse
		if _night_mix > 0.02:
			var pulse: float = maxf(0.0, sin(_phase * TAU * 2.2)) * (0.5 + 0.5 * sin(_phase * TAU * 28.0))
			sample += sin(_phase * TAU * 3850.0) * pulse * 0.045 * _night_mix

		# Occasional soft daytime bird chirp
		_bird_timer -= dt
		if _bird_timer <= 0.0 and _night_mix < 0.5:
			_bird_active = true
			_bird_t = 0.0
			_bird_freq = _rng.randf_range(1450.0, 2250.0)
			_bird_timer = _rng.randf_range(4.0, 9.5)
		if _bird_active:
			_bird_t += dt
			if _bird_t > 0.24:
				_bird_active = false
			else:
				var env: float = sin((_bird_t / 0.24) * PI)
				var f: float = _bird_freq + sin(_bird_t * 32.0) * 180.0
				sample += sin(_phase * TAU * f) * env * 0.055 * (1.0 - _night_mix)

		# Oar splash / fish cast one-shot
		if _splash_env > 0.004:
			var sp_n: float = (_lp_noise * 1.4 + white * 0.28)
			sample += sp_n * _splash_env * 0.62
			_splash_env *= exp(-_splash_decay * dt)

		# Sluice gate water rush
		if _gate_env > 0.005:
			sample += (_lp_noise * 2.1 + white * 0.16) * _gate_env * 0.48
			_gate_env *= exp(-1.15 * dt)

		# Soft bell chime (bite / catch / lotus lantern)
		if _chime_t >= 0.0:
			_chime_t += dt
			if _chime_t > 1.15:
				_chime_t = -1.0
			else:
				var ce: float = exp(-3.4 * _chime_t) * minf(1.0, _chime_t * 95.0)
				sample += (sin(_phase * TAU * _chime_freq) * 0.7 + sin(_phase * TAU * _chime_freq * 1.5) * 0.25) * ce * 0.16

		sample = clampf(sample, -0.92, 0.92)
		_playback.push_frame(Vector2(sample, sample))
	if delta < 0.0:
		pass
