class_name SailingAudio
extends Node
## Opgenomen wind en water rond de boot, en de klap van een botsing. De wind blijft zacht op de achtergrond en zwelt aan
## met de schijnbare wind; het water langs de romp volgt de bootsnelheid.

const WIND_MAX := 0.18
const WATER_MAX := 0.42
const BOTS_MIN := 0.15        # m/s: zachter aanleggen maakt geen geluid
const BOTS_RUST := 0.25       # s tussen twee klappen, anders ratelt het langs een steiger

var enabled: bool = false
var _wind := AudioStreamPlayer.new()
var _water := AudioStreamPlayer.new()
var _tik := AudioStreamPlayer.new()        # zachte bots: doffe tik op de stalen romp
var _dreun := AudioStreamPlayer.new()      # harde bots: een schip tegen een houten steiger
var _wind_doel := 0.0
var _water_doel := 0.0
var _wind_nu := 0.0
var _water_nu := 0.0
var _bots_t := 0.0


func _ready() -> void:
	for sp: AudioStreamPlayer in [_wind, _water, _tik, _dreun]:
		add_child(sp)
	if Klank.stil():
		return
	_wind.stream = Klank.lus("wind")
	_water.stream = Klank.lus("water")
	_tik.stream = Klank.wissel(["bots_zacht_1", "bots_zacht_2", "bots_zacht_3"])
	_dreun.stream = Klank.wissel(["bots_hard_1"], 1.12)
	for sp: AudioStreamPlayer in [_tik, _dreun]:
		sp.max_polyphony = 3


func start() -> void:
	if Klank.stil():
		return
	enabled = true
	for sp: AudioStreamPlayer in [_wind, _water]:
		sp.volume_db = Klank.db(0.0)
		sp.play()


## Doelsterkte van [wind, water] bij deze schijnbare wind (m/s) en bootsnelheid (m/s).
static func sterktes(apparent_wind: float, boat_speed: float) -> Vector2:
	return Vector2(WIND_MAX * smoothstep(0.0, 12.0, apparent_wind), WATER_MAX * clampf(0.12 + absf(boat_speed) / 3.5, 0.0, 1.0))


func update_params(apparent_wind: float, boat_speed: float) -> void:
	var s := sterktes(apparent_wind, boat_speed)
	_wind_doel = s.x
	_water_doel = s.y


func _process(dt: float) -> void:
	_bots_t = maxf(0.0, _bots_t - dt)
	if not enabled:
		return
	var k := minf(1.0, dt * 1.5)
	_wind_nu = lerpf(_wind_nu, _wind_doel, k)
	_water_nu = lerpf(_water_nu, _water_doel, k)
	var natuur := float(Voorkeuren.wil("vol_natuur"))
	_wind.volume_db = Klank.db(_wind_nu * natuur)
	_water.volume_db = Klank.db(_water_nu * natuur)


## Hoe hard een klap klinkt (0..1) bij deze snelheid in m/s; 0 = niet te horen.
static func klap_sterkte(snelheid: float) -> float:
	return 0.0 if snelheid < BOTS_MIN else clampf(0.2 + snelheid * 0.4, 0.0, 1.0)


## Deel van de harde dreun (0..1); de rest is de doffe tik.
static func dreun_deel(snelheid: float) -> float:
	return smoothstep(0.5, 1.4, snelheid)


## toon < 1 = een zwaarder schip.
func botsing(snelheid: float, toon := 1.0) -> void:
	var s := klap_sterkte(snelheid)
	if s <= 0.0 or _bots_t > 0.0 or not enabled:
		return
	_bots_t = BOTS_RUST
	var hard := dreun_deel(snelheid)
	var deel := {_tik: cos(hard * PI * 0.5), _dreun: sin(hard * PI * 0.5)}
	for sp: AudioStreamPlayer in deel:
		if deel[sp] > 0.05:
			sp.pitch_scale = toon
			sp.volume_db = Klank.db(s * deel[sp] * float(Voorkeuren.wil("vol_effect")))
			sp.play()
