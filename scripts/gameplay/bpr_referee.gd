class_name BPRReferee
extends RefCounted
## WP-5.2 — BPR-scheidsrechter: wie moet wijken, is er gevaar voor aanvaring, en heeft de speler het goed gedaan?
##
## Pure logica (geen nodes, geen UI, geen physics): de aanroeper geeft elke frame de speler en de boten in de buurt
## als "vessel"-Dictionary (zie make_vessel) plus de ware wind, en krijgt een leer-hint en events terug.
## De HUD/parkoers-code (WP-5.3) beslist zelf wat ze met hints/events doet (kaartje tonen, strafseconden, sterren).
##
## Assen (zie CLAUDE.md): alles in 2D wereld-vlak Vector2(x, z): +x = Oost, +z = Zuid (-z = Noord).
## yaw = 0 -> boeg naar Oost, +PI/2 -> boeg naar Noord. Stuurboord van een boot = boeg 90 graden met de klok mee.
## Wind = de richting waar de wind NAARTOE waait, zoals EnvState.wind_vec() (wind uit het noorden -> (0, +1)).
##
## Beslisvolgorde (decide):
##   1. Klein wijkt voor groot (lengte >= 20 m)
##   2. Oplopen: wie inhaalt, wijkt (ook een zeilvlet die een langzame motorboot inhaalt)
##   3. Stuurboordwal (nauw vaarwater): wie de stuurboordwal NIET volgt, wijkt
##   4. Kleine schepen onderling: motor wijkt voor spierkracht en zeil; spierkracht wijkt voor zeil
##   5. Zeil tegen zeil: wind van bakboord wijkt voor wind van stuurboord; zelfde boeg: loef wijkt voor lij
##   6. Gelijke soort (motor/motor, spier/spier): kruisend wijkt wie de ander aan stuurboord heeft; recht op elkaar af: beide naar stuurboord
##   Altijd: goed zeemanschap — een aanvaring is altijd fout, ook als je voorrang had.
##
## Artikelnummers staan op één plek (RULES) zodat ze makkelijk te controleren/aan te passen zijn.

const BIG_LENGTH := 20.0           # m: vanaf hier is een schip "groot" (geen klein schip)
const CPA_RISK_DIST := 14.0        # m: dichtste nadering waaronder er gevaar voor aanvaring is
const CPA_RISK_TIME := 18.0        # s: alleen naderingen binnen deze tijd tellen
const COLLISION_DIST := 2.5        # m: hart-op-hart afstand (zonder physics-botsing) die als aanvaring telt
const TOO_CLOSE_DIST := 5.0        # m: wijkplichtige komt dichterbij dan dit = niet ruim genoeg uitgeweken
const BOW_CROSS_DIST := 15.0       # m: voor de boeg langs snijden binnen deze afstand = "voorlangs" (overtreding)
const OVERTAKE_SECTOR := deg_to_rad(112.5)   # meer dan 22,5 graden achterlijker dan dwars = oplopen
const HEAD_ON_SECTOR := deg_to_rad(10.0)     # recht op elkaar af: ander binnen +-10 graden van de boeg
const PENALTY_VIOLATION := 10.0    # s strafseconden bij een overtreding
const PENALTY_COLLISION := 20.0    # s strafseconden bij een aanvaring

const RULES := {
	"zeemanschap": {"artikel": "Art. 1.04", "titel": "Goed zeemanschap"},
	"groot": {"artikel": "Art. 6.02", "titel": "Klein schip wijkt voor groot schip"},
	"oplopen": {"artikel": "Art. 6.09", "titel": "Wie inhaalt, wijkt"},
	"stuurboordwal": {"artikel": "Art. 6.03", "titel": "Stuurboordwal houden"},
	"motor_wijkt": {"artikel": "Art. 6.17", "titel": "Motor wijkt voor spierkracht en zeil"},
	"spier_wijkt": {"artikel": "Art. 6.17", "titel": "Spierkracht wijkt voor zeil"},
	"boeg": {"artikel": "Art. 6.17", "titel": "Wind van bakboord wijkt voor wind van stuurboord"},
	"loef_lij": {"artikel": "Art. 6.17", "titel": "Loef wijkt voor lij"},
	"kruisen": {"artikel": "Art. 6.17", "titel": "Wie de ander aan stuurboord heeft, wijkt"},
	"recht_op": {"artikel": "Art. 6.04", "titel": "Recht op elkaar af: allebei naar stuurboord"},
}

# Lopende ontmoetingen van de speler, per naam van de andere boot.
var _encounters := {}
var learn_mode := true   # leer-indicator (groen/oranje) aan of uit; events komen altijd


# ---------------------------------------------------------------------------------------------------------------
# Bouwstenen
# ---------------------------------------------------------------------------------------------------------------

## type: "zeil", "spier" (roeiboot/kano) of "motor". length in m (lelievlet 4,9 m; >= 20 m = groot schip).
## stuurboordwal: true als deze boot in nauw vaarwater netjes de stuurboordwal volgt.
## wind_side (optioneel, alleen zeil): "stuurboord"/"bakboord" om de boeg vast te zetten (bv. pal voor de wind:
## dan telt de kant tegenover de giek).
static func make_vessel(name: String, pos: Vector2, yaw: float, speed: float, type: String = "zeil",
		length: float = 4.9, stuurboordwal: bool = false) -> Dictionary:
	return {"name": name, "pos": pos, "yaw": yaw, "vel": forward(yaw) * speed, "type": type,
		"length": length, "stuurboordwal": stuurboordwal}


static func forward(yaw: float) -> Vector2:
	return Vector2(cos(yaw), -sin(yaw))


static func starboard(yaw: float) -> Vector2:
	var f := forward(yaw)
	return Vector2(-f.y, f.x)


static func is_big(v: Dictionary) -> bool:
	return float(v.get("length", 4.9)) >= BIG_LENGTH


## Van welke kant komt de wind voor deze boot? "stuurboord" of "bakboord".
static func wind_side(v: Dictionary, wind_to: Vector2) -> String:
	if v.has("wind_side"):
		return v.wind_side
	var from := -wind_to
	return "stuurboord" if from.dot(starboard(v.yaw)) >= 0.0 else "bakboord"


## Dichtste nadering (Closest Point of Approach): tijd t (s, >= 0), afstand d (m), en of ze nu naar elkaar toe varen.
static func cpa(a: Dictionary, b: Dictionary) -> Dictionary:
	var r: Vector2 = b.pos - a.pos
	var w: Vector2 = b.vel - a.vel
	var w2 := w.length_squared()
	var t := 0.0
	if w2 > 1e-9:
		t = maxf(0.0, -r.dot(w) / w2)
	return {"t": t, "d": (r + w * t).length(), "approaching": r.dot(w) < 0.0, "now": r.length()}


static func collision_risk(a: Dictionary, b: Dictionary) -> bool:
	var c := cpa(a, b)
	return c.d < CPA_RISK_DIST and c.t < CPA_RISK_TIME and (c.approaching or c.now < CPA_RISK_DIST)


## Hoek (0..PI) tussen de boeg van "from" en de richting naar "to".
static func _bearing_off_bow(from: Dictionary, to: Dictionary) -> float:
	var r: Vector2 = to.pos - from.pos
	if r.length_squared() < 1e-9:
		return 0.0
	return absf(forward(from.yaw).angle_to(r))


## Haalt a de boot b in? a zit meer dan 22,5 graden achter dwars van b en loopt op b in.
static func is_overtaking(a: Dictionary, b: Dictionary) -> bool:
	if _bearing_off_bow(b, a) <= OVERTAKE_SECTOR:
		return false
	var fb := forward(b.yaw)
	return (a.vel as Vector2).dot(fb) > (b.vel as Vector2).dot(fb) + 0.05


## Ligt a aan de loefkant (bovenwinds) van b?
static func is_windward(a: Dictionary, b: Dictionary, wind_to: Vector2) -> bool:
	return (a.pos - b.pos).dot(-wind_to) > 0.0


## Ligt b aan stuurboord van a?
static func is_on_starboard(a: Dictionary, b: Dictionary) -> bool:
	return (b.pos - a.pos).dot(starboard(a.yaw)) > 0.0


static func _type_rank(v: Dictionary) -> int:
	match String(v.get("type", "zeil")):
		"motor":
			return 0
		"spier":
			return 1
		_:
			return 2


# ---------------------------------------------------------------------------------------------------------------
# De BPR-beslisboom
# ---------------------------------------------------------------------------------------------------------------

## Wie moet wijken tussen a en b? Geeft {"wijkt": "a"|"b"|"beide", "regel": <sleutel in RULES>}.
static func decide(a: Dictionary, b: Dictionary, wind_to: Vector2) -> Dictionary:
	# 1. Klein wijkt voor groot.
	var big_a := is_big(a)
	var big_b := is_big(b)
	if big_a != big_b:
		return _verdict("a" if big_b else "b", "groot")
	# 2. Oplopen.
	if is_overtaking(a, b):
		return _verdict("a", "oplopen")
	if is_overtaking(b, a):
		return _verdict("b", "oplopen")
	# 3. Stuurboordwal (alleen als precies één van de twee de stuurboordwal volgt).
	var sw_a := bool(a.get("stuurboordwal", false))
	var sw_b := bool(b.get("stuurboordwal", false))
	if sw_a != sw_b:
		return _verdict("b" if sw_a else "a", "stuurboordwal")
	# 4. Soort voortbeweging: motor < spierkracht < zeil.
	var ra := _type_rank(a)
	var rb := _type_rank(b)
	if ra != rb:
		var weaker := "a" if ra < rb else "b"
		var lowest := mini(ra, rb)
		return _verdict(weaker, "motor_wijkt" if lowest == 0 else "spier_wijkt")
	# 5. Zeil tegen zeil.
	if ra == 2:
		var side_a := wind_side(a, wind_to)
		var side_b := wind_side(b, wind_to)
		if side_a != side_b:
			return _verdict("a" if side_a == "bakboord" else "b", "boeg")
		return _verdict("a" if is_windward(a, b, wind_to) else "b", "loef_lij")
	# 6. Gelijke soort zonder zeil: recht op elkaar af of kruisen.
	if _bearing_off_bow(a, b) < HEAD_ON_SECTOR and _bearing_off_bow(b, a) < HEAD_ON_SECTOR:
		return _verdict("beide", "recht_op")
	return _verdict("a" if is_on_starboard(a, b) else "b", "kruisen")


static func _verdict(wijkt: String, regel: String) -> Dictionary:
	return {"wijkt": wijkt, "regel": regel, "artikel": RULES[regel].artikel, "titel": RULES[regel].titel}


## Kindvriendelijke uitleg voor de speler ("a") waarom hij moet wijken of mag doorvaren.
static func explain(verdict: Dictionary, player: Dictionary, other: Dictionary, wind_to: Vector2) -> String:
	var other_name := _type_name(other)
	var must: bool = verdict.wijkt == "a" or verdict.wijkt == "beide"
	var why := ""
	match String(verdict.regel):
		"groot":
			why = "Jij bent een klein schip en %s is groot (20 m of langer)." % other_name if must \
				else "%s is klein en moet voor jou als groot schip wijken." % other_name.capitalize()
		"oplopen":
			why = "Jij haalt %s in, en wie inhaalt moet wijken." % other_name if must \
				else "%s haalt jou in, dus die moet om jou heen." % other_name.capitalize()
		"stuurboordwal":
			why = "Jij houdt de stuurboordwal niet aan en %s wel." % other_name if must \
				else "Jij houdt netjes de stuurboordwal aan; %s niet." % other_name
		"motor_wijkt", "spier_wijkt":
			why = "Ezelsbruggetje Zeil > Spier > Motor: jij bent %s, de ander %s." % [_type_name(player), other_name]
		"boeg":
			var side := wind_side(player, wind_to)
			var boom := "bakboord" if side == "stuurboord" else "stuurboord"
			why = "Jij hebt de wind van %s (giek aan %s). Wind van bakboord wijkt voor wind van stuurboord." % [side, boom]
		"loef_lij":
			why = "Jullie hebben de wind van dezelfde kant. Jij ligt %s, en loef wijkt voor lij." % \
				("aan loef (bovenwinds)" if must else "aan lij (benedenwinds)")
		"kruisen":
			why = "Jullie kruisen elkaar; wie de ander aan stuurboord heeft, wijkt."
		"recht_op":
			why = "Jullie varen recht op elkaar af: allebei een flink stuk naar stuurboord."
	var head := "Jij moet wijken — stuur ruim achterlangs!" if must else "Jij hebt voorrang — houd koers!"
	if verdict.regel == "recht_op":
		head = "Allebei uitwijken — stuur naar stuurboord!"
	return "%s %s (BPR %s: %s)" % [head, why, verdict.artikel, verdict.titel]


static func _type_name(v: Dictionary) -> String:
	if is_big(v):
		return "het grote schip"
	match String(v.get("type", "zeil")):
		"motor":
			return "de motorboot"
		"spier":
			return "de roeiboot"
		_:
			return "de zeilvlet"


# ---------------------------------------------------------------------------------------------------------------
# Live beoordeling van de speler
# ---------------------------------------------------------------------------------------------------------------

func reset() -> void:
	_encounters.clear()


## Elke physics-frame aanroepen. collided_with: namen van boten waar de physics deze frame een botsing meldde.
## Geeft {"hint": {} of {"kleur": "groen"|"oranje", "tekst", "met"}, "events": [ {soort, regel, tekst, straf, met} ]}.
## soort = "overtreding" (wijkplichtig maar te krap / voor de boeg langs), "aanvaring" (altijd fout), "goed".
func update(player: Dictionary, others: Array, wind_to: Vector2, collided_with: Array = []) -> Dictionary:
	var events: Array = []
	var hint := {}
	var hint_t := INF
	for other in others:
		var key: String = other.name
		var c := cpa(player, other)
		var enc: Dictionary = _encounters.get(key, {})
		var risk := collision_risk(player, other)
		if enc.is_empty() and risk:
			var verdict := decide(player, other, wind_to)
			enc = {"verdict": verdict, "text": explain(verdict, player, other, wind_to), "min_dist": c.now,
				"side": _side_of_bow(player, other), "flagged": false, "collided": false}
			_encounters[key] = enc
		if enc.is_empty():
			continue
		var give_way: bool = enc.verdict.wijkt != "b"
		enc.min_dist = minf(enc.min_dist, c.now)
		# Aanvaring: altijd fout (goed zeemanschap), ook voor wie voorrang had.
		if not enc.collided and (c.now < COLLISION_DIST or collided_with.has(key)):
			enc.collided = true
			enc.flagged = true
			events.append(_event("aanvaring", "zeemanschap", other, PENALTY_COLLISION,
				"Aanvaring! Een botsing is altijd fout, ook als je voorrang had. Wijk op tijd uit als de ander niet uitwijkt."))
		# Wijkplichtig en voor de boeg langs gesneden of veel te krap.
		if give_way and not enc.flagged:
			var side := _side_of_bow(player, other)
			var crossed_bow: bool = side != 0 and enc.side != 0 and side != enc.side and c.now < BOW_CROSS_DIST
			if side != 0:
				enc.side = side
			if crossed_bow or c.now < TOO_CLOSE_DIST:
				enc.flagged = true
				var how := "Je sneed vlak voor de boeg van %s langs." % _type_name(other) if crossed_bow \
					else "Je kwam veel te dicht bij %s." % _type_name(other)
				events.append(_event("overtreding", enc.verdict.regel, other, PENALTY_VIOLATION,
					"Overtreding BPR %s (%s): %s %s Stuur de volgende keer ruim achterlangs!" % [
						enc.verdict.artikel, enc.verdict.titel, how, _reason_short(enc.text)]))
		# Ontmoeting voorbij: geen gevaar meer en uit elkaar.
		if not risk and not c.approaching:
			if give_way and not enc.flagged:
				events.append(_event("goed", enc.verdict.regel, other, 0.0, "Netjes uitgeweken — BPR ✓"))
			_encounters.erase(key)
			continue
		if learn_mode and c.t < hint_t:
			hint_t = c.t
			hint = {"kleur": "oranje" if give_way else "groen", "tekst": enc.text, "met": key}
	return {"hint": hint, "events": events}


## Aan welke kant van de boeg-lijn van "other" ligt de speler? +1 stuurboord, -1 bakboord, 0 = achter dwars.
static func _side_of_bow(player: Dictionary, other: Dictionary) -> int:
	var r: Vector2 = player.pos - other.pos
	if r.dot(forward(other.yaw)) <= 0.0:
		return 0
	return 1 if r.dot(starboard(other.yaw)) > 0.0 else -1


static func _reason_short(text: String) -> String:
	# Het deel van de uitleg na de kop ("Jij moet wijken — ...!"), zonder het BPR-label erachter.
	var start := text.find("! ") + 2
	var stop := text.rfind(" (BPR")
	return text.substr(start, stop - start) if start >= 2 and stop > start else ""


static func _event(soort: String, regel: String, other: Dictionary, straf: float, tekst: String) -> Dictionary:
	return {"soort": soort, "regel": regel, "artikel": RULES[regel].artikel, "tekst": tekst, "straf": straf,
		"met": other.name}
