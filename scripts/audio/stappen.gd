class_name Stappen
extends Node
## Voetstappen van je zeiler: één opname per stap, in de maat van de benen. Op steigers en dekken klinkt hout, op de
## kade steen en daarbuiten gras.

const ONDERGROND := {"hout": ["stap_hout_1", "stap_hout_2", "stap_hout_3", "stap_hout_4"],
	"steen": ["stap_steen_1", "stap_steen_2", "stap_steen_3", "stap_steen_4"],
	"gras": ["stap_gras_1", "stap_gras_2", "stap_gras_3", "stap_gras_4"]}

var _spelers := {}
var _tel := 0
var _op_grond := false      # de sprong is al neergekomen


func _ready() -> void:
	if Klank.stil():
		return
	for o: String in ONDERGROND:
		var sp := AudioStreamPlayer.new()
		sp.stream = Klank.wissel(ONDERGROND[o])
		sp.max_polyphony = 2
		add_child(sp)
		_spelers[o] = sp


## Hoeveelste stap dit is: per ronde van de benen (fase 0..1) zet je twee voeten neer, op 0 en op een half.
static func stap_nr(fase: float) -> int:
	return floori(fase * 2.0)


## Waar de benen nu zijn. De opgenomen loopbeweging (MensBeweging) heeft een eigen tel; gebukt telt Walker.phase.
static func fase(w: Walker) -> float:
	if w.sailor.mens != null and w.houding != "buk":
		return w.sailor.mens._fase
	return w.phase / TAU + 0.25


static func ondergrond(w: Walker) -> String:
	if w.aan_boord_schip() != null or w.site.on_jetty(w.p.x, w.p.z) or (w.vletten != null and not is_nan(w.vletten.dek_op(w.p.x, w.p.z, w.p.y, false))):
		return "hout"
	return "steen" if not is_nan(w.site.deck_h(w.p.x, w.p.z)) else "gras"


func update(w: Walker) -> void:
	var nr := stap_nr(fase(w))
	var geland := w.houding == "land" and not _op_grond
	_op_grond = w.houding == "land"
	var loopt := w.houding in ["walk", "run"] or (w.houding == "buk" and w.speed > 0.15)
	var nieuw := nr != _tel
	_tel = nr
	if _spelers.is_empty() or not (geland or loopt and nieuw):
		return
	var sp: AudioStreamPlayer = _spelers[ondergrond(w)]
	var hard := 0.75 if geland else (0.25 if w.houding == "buk" else (0.6 if w.houding == "run" else 0.42))
	sp.volume_db = Klank.db(hard * float(Voorkeuren.wil("vol_effect")))
	sp.play()
