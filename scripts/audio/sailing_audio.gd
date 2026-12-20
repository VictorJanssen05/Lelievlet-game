class_name SailingAudio
extends Node
## Procedural brown-noise wind & hull water audio using Godot AudioStreamGenerator.
## Dynamically modulated by apparent wind speed and boat speed — zero external WAV files required.

const SAMPLE_RATE := 22050.0

var enabled: bool = false
var _player: AudioStreamPlayer
var _playback: AudioStreamGeneratorPlayback = null
var _rng := RandomNumberGenerator.new()

var _brown: float = 0.0
var _wind_lp: float = 0.0
var _wind_hp: float = 0.0
var _water_lp: float = 0.0

var _target_wind_gain: float = 0.0
var _target_wind_freq: float = 500.0
var _target_water_gain: float = 0.0


func _ready() -> void:
	_rng.seed = 2026
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = SAMPLE_RATE
	gen.buffer_length = 0.12
	_player = AudioStreamPlayer.new()
	_player.stream = gen
	_player.volume_db = -4.0
	add_child(_player)
	Voorkeuren.luister(_volume)


func _volume() -> void:
	_player.volume_db = -4.0 + linear_to_db(maxf(float(Voorkeuren.wil("vol_natuur")), 0.001))


func start() -> void:
	if DisplayServer.get_name() == "headless":
		return
	if not _player.playing:
		_player.play()
		_playback = _player.get_stream_playback()
	enabled = true


func update_params(apparent_wind: float, boat_speed: float) -> void:
	var on := 1.0 if enabled else 0.0
	_target_wind_gain = on * clampf(apparent_wind / 14.0, 0.0, 0.45)
	_target_wind_freq = 300.0 + apparent_wind * 70.0
	_target_water_gain = on * clampf(0.04 + boat_speed / 8.0, 0.0, 0.40)


func _process(_delta: float) -> void:
	if _playback == null or not _player.playing:
		return
	var frames := _playback.get_frames_available()
	if frames <= 0:
		return
	var a_w := clampf(TAU * _target_wind_freq / SAMPLE_RATE, 0.01, 0.6)
	var a_hp := clampf(TAU * (_target_wind_freq * 0.45) / SAMPLE_RATE, 0.005, 0.4)
	var a_wat := clampf(TAU * 900.0 / SAMPLE_RATE, 0.02, 0.6)

	for _i in range(frames):
		var w := _rng.randf_range(-1.0, 1.0)
		_brown = (_brown + 0.02 * w) / 1.02
		var src := _brown * 3.5

		# Simple bandpass for wind
		_wind_lp += a_w * (src - _wind_lp)
		_wind_hp += a_hp * (_wind_lp - _wind_hp)
		var wind_s := (_wind_lp - _wind_hp) * _target_wind_gain

		# Lowpass for water lapping
		_water_lp += a_wat * (src - _water_lp)
		var water_s := _water_lp * _target_water_gain

		var out := clampf(wind_s + water_s, -0.95, 0.95)
		_playback.push_frame(Vector2(out, out))
