class_name MotorKlank
extends Node
## Motorgeluid uit opnames: een lus stationair en een lus op toeren, die in elkaar overvloeien. De toonhoogte volgt het
## toerental. Voor de RIB en de schepen; de schepen hebben ook een hoorn. Met `hoog` leeg is er maar één lus.

var _laag := AudioStreamPlayer.new()
var _hoog := AudioStreamPlayer.new()
var _hoorn := AudioStreamPlayer.new()
var _lucht: AudioStreamPlayer = null      # compressor die lucht loslaat, zie zet_compressor
var _per_rpm := 0.0
var _lucht_fase := 0.0
var _rpm_laag := 900.0
var _rpm_hoog := 4500.0
var _basis := 0.5
var _nu := 0.0      # tpm


func setup(laag: String, rpm_laag: float, hoog: String, rpm_hoog: float, basis: float, hoorn := "") -> void:
	_rpm_laag = rpm_laag
	_rpm_hoog = rpm_hoog
	_basis = basis
	for sp: AudioStreamPlayer in [_laag, _hoog, _hoorn]:
		add_child(sp)
	if Klank.stil():
		return
	_laag.stream = Klank.lus(laag)
	if hoog != "":
		_hoog.stream = Klank.lus(hoog)
	if hoorn != "":
		_hoorn.stream = Klank.lus(hoorn)


## Een compressor die niet is aangesloten laat bij elke slag lucht los: "tjoep". per_rpm = keer per seconde, per tpm.
func zet_compressor(per_rpm: float) -> void:
	_per_rpm = per_rpm
	_lucht = AudioStreamPlayer.new()
	add_child(_lucht)
	if Klank.stil():
		return
	_lucht.stream = Klank.wissel(["lucht_1", "lucht_2", "lucht_3", "lucht_4"], 1.05, 1.5)
	_lucht.max_polyphony = 3


func _process(dt: float) -> void:
	if _lucht == null or not _laag.playing:
		return
	_lucht_fase += dt * _nu * _per_rpm
	if _lucht_fase >= 1.0:
		_lucht_fase = fmod(_lucht_fase, 1.0)
		_lucht.play()


## Aandeel van de hoge lus (0..1) bij dit toerental.
static func menging(rpm: float, laag: float, hoog: float) -> float:
	return smoothstep(lerpf(laag, hoog, 0.15), lerpf(laag, hoog, 0.75), rpm)


## Toonhoogte bij dit toerental. Minder dan evenredig: ver verstemd klinkt een opname onecht.
static func toon(rpm: float, opgenomen: float) -> float:
	return clampf(pow(maxf(rpm, 1.0) / maxf(opgenomen, 1.0), 0.7), 0.5, 2.0)


## Elke frame: loopt de motor, het toerental, sterkte 0..1 (afstand en gas) en of de hoorn klinkt.
func update(aan: bool, rpm: float, sterkte: float, hoorn := false) -> void:
	if _laag.stream == null:
		return
	var v := _basis * sterkte * float(Voorkeuren.wil("vol_motor"))
	_nu = rpm
	_speel(_laag, aan)
	_speel(_hoog, aan and _hoog.stream != null)
	if aan:
		var m := menging(rpm, _rpm_laag, _rpm_hoog) if _hoog.stream != null else 0.0
		_laag.pitch_scale = toon(rpm, _rpm_laag)
		_hoog.pitch_scale = toon(rpm, _rpm_hoog)
		_laag.volume_db = Klank.db(v * cos(m * PI * 0.5))      # gelijk vermogen, dus geen dip halverwege
		_hoog.volume_db = Klank.db(v * sin(m * PI * 0.5))
	if _lucht != null:      # op toeren verdwijnt de lucht in het motorgeluid
		_lucht.volume_db = Klank.db(v * lerpf(1.0, 0.35, menging(rpm, _rpm_laag, _rpm_hoog)))
	if _hoorn.stream != null:
		_speel(_hoorn, hoorn)
		_hoorn.volume_db = Klank.db(0.6 * sterkte * float(Voorkeuren.wil("vol_motor")))


static func _speel(sp: AudioStreamPlayer, aan: bool) -> void:
	if aan and not sp.playing:
		sp.play()
	elif not aan and sp.playing:
		sp.stop()
