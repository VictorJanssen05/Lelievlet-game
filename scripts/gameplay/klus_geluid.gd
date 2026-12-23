class_name KlusGeluid
extends Node
## Geluid bij het klussen, uit opnames: schuren (grover papier klinkt lager), spons, kwast, gasbrander, hamer, en een
## belletje als er iets af is.

## Wat je vasthoudt -> [opname, toonhoogte, sterkte]
const KLANK := {"p80": ["klus_schuren", 0.80, 0.50], "p120": ["klus_schuren", 0.92, 0.45], "p150": ["klus_schuren", 1.04, 0.40],
	"p240": ["klus_schuren", 1.20, 0.35], "sop": ["klus_spons", 0.92, 0.80], "water": ["klus_spons", 1.0, 0.80],
	"verf": ["klus_kwast", 1.0, 1.0], "brander": ["klus_brander", 1.0, 0.30]}
const HAMER := ["klus_hamer_1", "klus_hamer_2", "klus_hamer_3", "klus_hamer_4"]

var _werk := AudioStreamPlayer.new()
var _hamer := AudioStreamPlayer.new()
var _bel := AudioStreamPlayer.new()
var _lus := {}      # naam -> AudioStream
var _nu := ""
var _slag := 0


func _ready() -> void:
	for sp: AudioStreamPlayer in [_werk, _hamer, _bel]:
		add_child(sp)
	if Klank.stil():
		return
	for k: String in KLANK:
		var naam: String = KLANK[k][0]
		if not _lus.has(naam):
			_lus[naam] = Klank.lus(naam)
	_hamer.stream = Klank.wissel(HAMER)
	_hamer.max_polyphony = 2
	_bel.stream = Klank.opname("klus_bel_1")


## Hoeveelste klap: KlusHanden tilt de hamer op bij sin(fase) > 0 en raakt het staal als die weer nul is.
static func slag_nr(fase: float) -> int:
	return floori((fase - PI) / TAU)


## Elke frame: wat je vasthoudt, of je ermee bezig bent, en waar je hand is in zijn slag (KlusHanden).
func werk(id: String, bezig: bool, fase := 0.0) -> void:
	if Klank.stil():
		return
	var s := id if KLANK.has(id) else KlusSpullen.soort(id)
	var hard := float(Voorkeuren.wil("vol_effect"))
	var nr := slag_nr(fase)
	if bezig and s == "hamer" and nr != _slag:
		_hamer.volume_db = Klank.db(0.6 * hard)
		_hamer.play()
	_slag = nr
	if bezig and KLANK.has(s):
		if _nu != s:
			_nu = s
			_werk.stop()
			_werk.stream = _lus[KLANK[s][0]]
			_werk.pitch_scale = KLANK[s][1]
		if not _werk.playing:
			_werk.volume_db = -40.0
			_werk.play(randf() * 5.0)
		_werk.volume_db = lerpf(_werk.volume_db, Klank.db(float(KLANK[s][2]) * hard), 0.3)
	elif _werk.playing:
		_werk.volume_db -= 4.0
		if _werk.volume_db < -45.0:
			_werk.stop()


func ting(hoger := false) -> void:
	if Klank.stil():
		return
	_bel.pitch_scale = 0.63 if hoger else 0.5
	_bel.volume_db = Klank.db(0.5 * float(Voorkeuren.wil("vol_effect")))
	_bel.play()
