class_name PontonOefening
extends Node
## Oefenen bij de pontons van de zeilschool (Pontons), in je eentje en bij samen zeilen. Vaar je bij een ponton, dan kies je een
## oefening (PontonKeuze). De opdrachten, de hulp, de tips en de sterren zijn die van de WSA-lessen (LesLoop) en rekent iedere
## speler voor zichzelf uit. Anders dan in een les blijft de boot gewoon varen waar hij vaart: er wordt niets neergezet of
## stilgezet, want er varen anderen omheen. Aan het ponton gaat het om de beurt; de volgorde houdt de server bij
## (NetServer._oefen) en is een afspraak: hij houdt niemand tegen.
## main.gd roept voor() en na() aan rond de toetsen van de boot, en update() bij het tekenen.

const BESTAND := "res://data/leerlijn/ponton.json"
const DICHTBIJ := 75.0       # m: zo ver van een ponton kun je een oefening kiezen
const VRIJ := 13.0           # m water om elke boei heen
const WEG := 190.0           # m: zo ver weg stopt de oefening
const WAAROM := 9.0          # s dat de tip na een mislukte poging blijft staan
const UITSLAG := 8.0         # s dat de uitslag blijft staan voor de volgende ronde
const VAN_BOORD := 30.0      # s: zo lang mag je van boord zijn

static var _lijst: Array = []
static var niveau := 0       # WSA 1..4 voor de hulp en de tips; 0 = nog niet gekozen

var main: Node
var pontons: Pontons
var ponton := -1             # waar je oefent
var oefening := {}           # wat je oefent, {} = niets
var loop: LesLoop
var _pas := Vector2.ONE
var veld: Oefenveld
var bij := -1                # ponton waar je nu in de buurt vaart
var keuze: PontonKeuze
var balk: LesBalk
var props: CourseProps
var coach := LesCoach.new()
var _bord: PanelContainer
var _bord_tekst: Label
var _bord_knop: Button
var _sim_was := 0.0
var _waarom := ""
var _waarom_t := 0.0
var _uitslag_t := -1.0
var _weg_t := 0.0
var _was_beurt := true


static func lijst() -> Array:
	if _lijst.is_empty():
		_lijst = JSON.parse_string(FileAccess.get_file_as_string(BESTAND))["oefeningen"]
	return _lijst


static func van_id(id: Variant) -> Dictionary:
	for o: Dictionary in lijst():
		if o["id"] is String and id is String and o["id"] == id:
			return o
	return {}


static func bestaat(id: Variant) -> bool:
	return not van_id(id).is_empty()


static func naam_van(id: Variant) -> String:
	return str(van_id(id).get("naam", "oefenen"))


static func sterren(id: String) -> int:
	return int(SpelerProfiel.les("ponton-" + id).get("sterren", 0))


static func hulp_niveau() -> int:
	return niveau if niveau > 0 else Leerlijn.bezig_met()


## De oefening bij ponton nr als les voor LesLoop, met de hulp en de tips van WSA n. Aanleggen gaat langs de hele lange kant.
## pas: zie passend().
static func als_les(o: Dictionary, n: int, nr: int, pas := Vector2.ONE) -> Dictionary:
	var w := Leerlijn.niveau(n)
	var h: Dictionary = (w["hulp"] as Dictionary).duplicate()
	h.merge(o.get("hulp", {}).get(str(n), {}), true)
	var taken: Array = (o["opdrachten"] as Array).duplicate(true)
	for t: Dictionary in taken:
		if t["soort"] == "aanleg":
			t["bij"] = [0.0, Pontons.breed(nr) * (-0.5 if t["wal"] == "hoger" else 0.5)]
			t["lengte"] = Pontons.lang(nr)
		elif t.has("naar"):
			t["naar"] = [float(t["naar"][0]) * pas.x, float(t["naar"][1]) * pas.y]
	return {"id": "ponton-" + str(o["id"]), "titel": o["naam"], "niveau": n, "tips": w["tips"], "hulp": h, "opdrachten": taken}


## In de haven past niet elke boei bij elke wind. Dan liggen ze in spiegelbeeld of dichter bij het ponton: dit geeft de schaal
## (x, y) waarmee alle boeien van oefening o minstens VRIJ meter (of "ruim") van de kant, steigers en boten liggen.
static func passend(o: Dictionary, op_plek: Oefenveld, lake: LakeData, vast: Array) -> Vector2:
	var beste := Vector2.ONE
	var ruimst := -INF
	for f: float in [1.0, 0.85, 0.7]:
		for s: float in [1.0, -1.0]:
			var pas := Vector2(f * s, f)
			var vrij := ruimte(o, op_plek, lake, vast, pas)
			if vrij >= float(o.get("ruim", VRIJ)):
				return pas
			if vrij > ruimst:
				ruimst = vrij
				beste = pas
	return beste


## Hoeveel meter de krapste boei van oefening o vrij ligt.
static func ruimte(o: Dictionary, op_plek: Oefenveld, lake: LakeData, vast: Array, pas: Vector2) -> float:
	var uit := INF
	for t: Dictionary in o["opdrachten"]:
		if t.has("naar"):
			var q := op_plek.naar_wereld(Vector2(t["naar"][0], t["naar"][1]) * pas)
			uit = minf(uit, -lake.land_sdf(q.x, q.y))
			for ob: Dictionary in vast:
				uit = minf(uit, Geometry2D.get_closest_point_to_segment(q, ob["a"], ob["b"]).distance_to(q) - float(ob["r"]))
	return uit


func setup(m: Node) -> void:
	main = m
	pontons = main.phys.havens.pontons
	props = CourseProps.new()
	props.name = "PontonSpullen"
	main.add_child(props)
	balk = LesBalk.new()
	balk.top = 56.0 if main.net != null else 12.0
	add_child(balk)
	balk.visible = false
	_bouw_bord()
	main.phys.impact.connect(_geraakt)
	var kaart: MinimapView = main.hud.minimap
	var eerst := kaart.overlay_cb
	kaart.overlay_cb = func(doek: CanvasItem, nul: float, schaal: float) -> void:
		_teken_kaart(doek, nul, schaal)
		if eerst.is_valid():
			eerst.call(doek, nul, schaal)


func bezig() -> bool:
	return loop != null


## Kun je nu een oefening kiezen?
func kan_kiezen() -> bool:
	return main.in_vlet() and (bezig() or bij >= 0) and not (main.course_mode != null and main.course_mode.is_active())


# ---------------------------------------------------------------- kiezen

func open() -> void:
	if not kan_kiezen() or is_instance_valid(keuze):
		return
	keuze = PontonKeuze.new(self, ponton if bezig() else bij)
	main.add_child(keuze)


func kies(nr: int, id: String) -> void:
	oefening = van_id(id)
	ponton = nr
	_waarom_t = 0.0
	_ronde()
	main.hud.zet_les(true)
	balk.visible = true


func stop(tekst := "Oefening gestopt. Je vaart vrij verder.") -> void:
	if not bezig():
		return
	loop.hulp.voor(main.input_state)      # je krijgt je eigen schoten terug
	loop = null
	oefening = {}
	ponton = -1
	props.clear()
	balk.visible = false
	main.hud.zet_les(false)
	_meld()
	if tekst != "":
		main.hud.flash_tip(tekst, 4.0)


## Een nieuwe ronde, vanaf waar de boot nu is. Bij samen zeilen sluit je dan achteraan.
func _ronde() -> void:
	_uitslag_t = -1.0
	_was_beurt = true
	veld = Oefenveld.new(Pontons.plek(ponton), main.env.wind_base_from, 100.0)
	_pas = passend(oefening, veld, main.lake, main.phys.static_obstacles)
	loop = LesLoop.new(als_les(oefening, hulp_niveau(), ponton, _pas), veld)
	loop.gebeurd.connect(_op_gebeurd)
	loop.begin_hier(main.phys, main.env, main.input_state)
	_sim_was = main.env.sim_time
	_meld()
	_toon_opdracht()


## Andere hulp gekozen: zelfde oefening, opnieuw begonnen.
func zet_niveau(n: int) -> void:
	niveau = n
	if bezig():
		loop.hulp.voor(main.input_state)
		_ronde()


## R vasthouden: deze ronde opnieuw, vanaf waar je nu bent.
func opnieuw() -> void:
	if bezig():
		loop.hulp.voor(main.input_state)
		_ronde()
		balk.roep("Opnieuw!")


func _meld() -> void:
	if main.net != null:
		main.net.vraag("oefen", {"p": ponton, "wat": oefening["id"]} if bezig() else {})


# ---------------------------------------------------------------- om de beurt

## Wie er aan dezelfde kant van dit ponton oefenen, op volgorde. Wie ver weg is of loopt, telt niet mee.
func rij() -> Array:
	var uit: Array = []
	if main.net == null or not bezig() or str(oefening["wal"]) == "":
		return uit
	for id: int in main.net.spelers:
		var o: Dictionary = main.net.spelers[id].get("oefen", {})
		if o.is_empty() or int(o["p"]) != ponton or str(van_id(o["wat"]).get("wal", "")) != str(oefening["wal"]):
			continue
		if id != main.net.mijn_id:
			var s: Dictionary = main.net.kijk(id)
			if s.is_empty() or bool(s["onbemand"]) or Vector2(s["x"], s["z"]).distance_to(Pontons.plek(ponton)) > DICHTBIJ * 1.5:
				continue
		uit.append(id)
	uit.sort_custom(func(a: int, b: int) -> bool: return int(main.net.spelers[a]["oefen"]["nr"]) < int(main.net.spelers[b]["oefen"]["nr"]))
	return uit


## Naam van wie er vóór jou aan de beurt is, of "" als jij mag.
func eerst() -> String:
	var r := rij()
	return "" if r.is_empty() or r[0] == main.net.mijn_id or not r.has(main.net.mijn_id) else str(main.net.spelers[r[0]]["naam"])


## Namen van wie er bij ponton nr deze oefening doen, voor het keuzescherm.
func wie(nr: int, id: String) -> Array:
	var uit: Array = []
	if main.net != null:
		for sp: int in main.net.spelers:
			var o: Dictionary = main.net.spelers[sp].get("oefen", {})
			if sp != main.net.mijn_id and not o.is_empty() and int(o["p"]) == nr and o["wat"] == id:
				uit.append(str(main.net.spelers[sp]["naam"]))
	return uit


func _kop() -> String:
	var t := "%s bij %s" % [oefening["naam"], Pontons.naam(ponton)]
	var r := rij()
	if r.size() > 1:
		t += "      Volgorde: " + ", ".join(r.map(func(id: int) -> String: return "jij" if id == main.net.mijn_id else str(main.net.spelers[id]["naam"])))
	return t


# ---------------------------------------------------------------- varen

## Voor de toetsen: de speler krijgt zijn eigen schoten terug.
func voor() -> void:
	if bezig():
		loop.hulp.voor(main.input_state)


## Na de toetsen, en voordat de volgende stappen gerekend worden.
func na(dt: float) -> void:
	if not bezig():
		return
	var inp: Dictionary = main.input_state
	if not is_equal_approx(veld.wind_van, main.env.wind_base_from):      # de wind draait en het ponton draait mee
		veld = Oefenveld.new(Pontons.plek(ponton), main.env.wind_base_from, 100.0)
		loop.veld = veld
		if passend(oefening, veld, main.lake, main.phys.static_obstacles) != _pas:      # de boeien moeten ergens anders liggen
			_ronde()
		_bouw_spullen()
	var verstreken: float = clampf(main.env.sim_time - _sim_was, 0.0, 0.25)
	_sim_was = main.env.sim_time
	if verstreken > 0.0 and _uitslag_t < 0.0:
		loop.stap(main.phys, main.env, inp, verstreken)
	if loop.opdracht().mislukt:
		_mislukt()
	loop.stand.lees(main.phys, main.env, veld, inp)
	var gestreken := loop.stand.groot_op < 0.5 and loop.stand.fok_op < 0.5
	var stil: bool = loop.stil_mag() or gestreken or loop.stand.anker or loop.af or main.walker.moor != null
	loop.hulp.na(inp, WsaMode.roer(inp), loop.stand, main.phys, dt, loop.tot_steiger(), stil)
	_ververs(dt)
	if _uitslag_t >= 0.0:
		_uitslag_t -= dt
		if _uitslag_t < 0.0:
			_ronde()


## Te hard aangelegd: de volgende mag, en jij probeert het daarna nog eens.
func _mislukt() -> void:
	var o := loop.opdracht()
	var w := o.oorzaak
	_waarom = str(o.tip) if w.is_empty() else "%s Nu beter: %s" % [o.tip, w["beter"]]
	_waarom_t = WAAROM
	loop.hulp.voor(main.input_state)
	_ronde()


func _geraakt(v: float, _soort: String, waar: Vector2) -> void:
	if bezig() and Pontons.plek(ponton).distance_to(waar) < Pontons.lang(ponton) * 0.5 + 1.5:
		loop.stoot(v)


## Toets voor losgooien terwijl er geen paal is: bij de ankeroefening laat dat het anker zakken. false = nu niet.
func anker_uit() -> bool:
	if not bezig() or loop.opdracht().soort != "anker" or not main.in_vlet() or main.walker.moor != null:
		return false
	var ph: BoatPhysics = main.phys
	if Vector2(ph.u, ph.v).length() > PaalLijn.HAAK_V:
		main.hud.flash_tip("Je gaat te hard om te ankeren.", 3.0)
		return true
	var b := ph.get_boat_transform() * Sleep.BOEG
	main.walker.neuslijn = {"x": b.x, "z": b.z, "lang": NeusLijn.ANKER}
	main.hud.flash_tip("Anker zakt...", 3.0)
	return true


# ---------------------------------------------------------------- in beeld

## Elk beeldje, ook als je niet oefent.
func update(dt: float) -> void:
	var p: Vector3 = main.phys.pos
	bij = Pontons.welke(p.x, p.z, DICHTBIJ)
	props.update_props(main.env, main.beeld_t)
	if bezig():
		_weg_t = 0.0 if main.in_vlet() else _weg_t + dt
		if Pontons.plek(ponton).distance_to(Vector2(p.x, p.z)) > WEG:
			stop("Je bent ver van het ponton. De oefening is gestopt.")
		elif _weg_t > VAN_BOORD:
			stop("")
	_bord.visible = not bezig() and kan_kiezen() and not Toetsen.blok and main.walker.moor == null and not main.in_sleep()
	if _bord.visible:
		var anderen := 0
		for o: Dictionary in lijst():
			anderen += wie(bij, o["id"]).size()
		_bord_tekst.text = "Je bent bij %s%s" % [Pontons.naam(bij), "" if anderen == 0 else "   %d %s hier nu" % [anderen, "zeiler oefent" if anderen == 1 else "zeilers oefenen"]]
		_bord_knop.text = "Oefening kiezen (%s)" % ("actiewiel" if Pad.actief else Toetsen.naam("oefenen"))


func _bouw_bord() -> void:
	var laag := CanvasLayer.new()
	laag.layer = 6
	add_child(laag)
	_bord = LesBalk._vak(Color(MenuStijl.ACHTER, 0.88))
	_bord.theme = MenuStijl.thema()
	_bord.anchor_left = 0.5
	_bord.anchor_right = 0.5
	_bord.anchor_top = 0.6
	_bord.anchor_bottom = 0.6
	_bord.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_bord.visible = false
	laag.add_child(_bord)
	var rij_ := HBoxContainer.new()
	rij_.add_theme_constant_override("separation", 16)
	_bord.add_child(rij_)
	_bord_tekst = MenuStijl.tekst("", 21, MenuStijl.WIT, true)
	_bord_tekst.autowrap_mode = TextServer.AUTOWRAP_OFF
	rij_.add_child(_bord_tekst)
	_bord_knop = Button.new()
	_bord_knop.focus_mode = Control.FOCUS_NONE      # spatie en Enter blijven van het spel
	_bord_knop.add_theme_font_size_override("font_size", 20)
	_bord_knop.add_theme_stylebox_override("normal", MenuStijl.vak(MenuStijl.LEREN, 12, 10))
	_bord_knop.add_theme_stylebox_override("hover", MenuStijl.vak(MenuStijl.LEREN.lightened(0.12), 12, 10))
	_bord_knop.add_theme_stylebox_override("pressed", MenuStijl.vak(MenuStijl.LEREN.darkened(0.12), 12, 10))
	_bord_knop.pressed.connect(open)
	rij_.add_child(_bord_knop)


func _ververs(dt: float) -> void:
	var o := loop.opdracht()
	var s := loop.stand
	if _uitslag_t >= 0.0:
		return
	var zin := coach.stap(o, s, loop.hulp, loop.tot_steiger(), int(loop.les["tips"]), dt)
	var voor_jou := eerst()
	if voor_jou == "" and not _was_beurt:
		balk.roep("Jij bent aan de beurt!")
	_was_beurt = voor_jou == ""
	var aan_kant := s.p.length() < 16.0
	if _waarom_t > 0.0:
		_waarom_t -= dt
		zin = _waarom
	elif o.d.get("reis", false) and s.anker:
		zin = "Je ligt nog voor anker. Haal het op ({anker})."
	elif o.d.get("reis", false) and s.groot_op < 0.5:
		zin = "Wrik eerst weg van het ponton: {schoot_aan} = vooruit, {schoot_los} = achteruit." if aan_kant else "Hijs je zeilen ({groot_strijk} en {fok_strijk})."
	elif voor_jou != "" and not aan_kant and not o.d.get("reis", false):
		zin = "%s is aan de beurt. Wacht even bij de boei en kijk mee." % voor_jou
	balk.kop(_kop())
	var naar := WsaMode.pijl(main, veld.naar_wereld(o.doel())) if o.heeft_doel() else Vector2(0, -1)
	balk.ververs(o.deel, zin, naar.x, naar.y)


func _op_gebeurd(soort: String, tekst: String) -> void:
	match soort:
		"klaar":
			if loop.nu > 0 and not loop.opdrachten[loop.nu - 1].d.get("reis", false):
				balk.roep("Goed zo!")
			_toon_opdracht()
		"opnieuw":
			balk.roep(tekst)
		"einde":
			_uitslag()


## Het gemiddelde van de opdrachten, zonder het varen naar de startboei.
func aantal_sterren() -> int:
	var tel := loop.opdrachten.filter(func(o: LesOpdracht) -> bool: return not o.d.get("reis", false))
	return clampi(roundi(tel.reduce(func(som: float, o: LesOpdracht) -> float: return som + o.punten, 0.0) / tel.size()), 1, 3)


## De uitslag staat bovenin terwijl je doorvaart, en daarna begint vanzelf de volgende ronde.
func _uitslag() -> void:
	var n := aantal_sterren()
	SpelerProfiel.les_klaar(str(loop.les["id"]), n)
	props.clear()
	var w := loop.oorzaak()
	var tips := loop.opdrachten.filter(func(o: LesOpdracht) -> bool: return not o.d.get("reis", false) and o.tip != "" and o.punten < 3).map(func(o: LesOpdracht) -> String: return o.tip)
	var zin := "Volgende keer: " + str(w["beter"]) if not w.is_empty() else str(tips[0]) if not tips.is_empty() else "Alles ging goed."
	balk.opdracht(_kop(), "%s %d van de 3 sterren" % [["", "Gelukt!", "Goed gedaan!", "Netjes gevaren!"][n], n], _taken(), false)
	balk.ververs(1.0, zin, 0.0, -1.0)
	balk.roep("Klaar!")
	_uitslag_t = UITSLAG
	_meld()      # de volgende is aan de beurt


func _taken() -> String:
	return WsaMode.wie_doet_wat(loop.hulp) + "\n\n%s   andere oefening of stoppen" % ("Actiewiel" if Pad.actief else Toetsen.naam("oefenen"))


func _toon_opdracht() -> void:
	coach.reset()
	balk.opdracht(_kop(), str(loop.opdracht().d["tekst"]), _taken(), false)
	_bouw_spullen()


## Alleen het doel van nu, en alleen voor jou: een ander oefent iets anders.
func _bouw_spullen() -> void:
	var o := loop.opdracht()
	if not o.heeft_doel():
		props.clear()
		return
	var p := WsaMode.poort(veld, o)
	if o.soort == "aanleg":
		p["tekst"] = "Hier aanleggen"
	props.build({"start": {"pos": veld.midden}, "gates": [p], "obstacles": []})
	props.set_next(0)


func _teken_kaart(doek: CanvasItem, nul: float, schaal: float) -> void:
	if is_nan(pontons.wind):
		return
	var l := Pontons.langs(pontons.wind)
	for i in Pontons.LIJST.size():
		var m := Vector2(nul, nul) + Pontons.plek(i) * schaal
		var half := l * maxf(Pontons.lang(i) * 0.5 * schaal, 5.0)
		doek.draw_line(m - half, m + half, MenuStijl.ACHTER, 6.0)
		doek.draw_line(m - half, m + half, MenuStijl.GEEL, 3.5)
	if bezig() and loop.opdracht().heeft_doel():
		var w := veld.naar_wereld(loop.opdracht().doel())
		doek.draw_circle(Vector2(nul + w.x * schaal, nul + w.y * schaal), 4.0, MenuStijl.GEEL)


# ---------------------------------------------------------------- Esc-menu

func menu_regels() -> Array:
	if bezig():
		return [["Oefening opnieuw", opnieuw], ["Andere oefening", open], ["Stoppen met oefenen", stop]]
	return [["Oefenen bij " + Pontons.naam(bij), open]] if kan_kiezen() else []
