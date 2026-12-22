class_name NetRace
extends RefCounted
## Race in een eigen spel op de server (Samen zeilen). Loopt vanzelf rond: aftellen, varen, uitslag, en
## daarna weer aftellen. Niemand hoeft op een knop te drukken. De baan wordt uit de wind en het meer
## berekend: een startlijn dwars op de wind, een boei recht bovenwinds (over bakboord ronden) en terug
## over dezelfde lijn finishen. De regels per boot zijn die van CourseRunner, net als bij een parkoers.

enum Fase { WACHT, AFTELLEN, BEZIG, UITSLAG }

const AFTELLEN_S := 45.0         # s van de oproep tot het startschot
const UITSLAG_S := 25.0          # s de uitslag laten zien, dan de volgende race
const MAX_DUUR_S := 900.0        # s na de start: wie dan niet binnen is, telt niet mee
const LIJN_BREED := 50.0         # m
const ACHTER_LIJN := 35.0        # m, eerste rij startplekken achter de lijn
const VRIJ_WATER := 25.0         # m, minimaal tot de kant voor boei en lijn
const RAKKEN: Array[float] = [320.0, 260.0, 200.0, 150.0]   # m, lengte van start tot boei, langste die past

var fase := Fase.WACHT
var baan := {}                   # ruwe baan, zoals CourseLoader.parse() hem leest (gaat zo naar de spelers)
var _baan := {}                  # geparste baan voor CourseRunner
var start_tik := 0               # tik van het startschot
var eind_tik := 0
var lopers := {}                 # id -> CourseRunner
var uitslag: Array = []          # [{id, naam, tijd}] op volgorde van binnenkomst; tijd < 0 = niet gefinisht
var _stand := {}                 # id -> [volgend doel, staat] zoals het laatst verstuurd is
var anders := true               # er is iets om rond te sturen


## Baan bij deze wind: eerst bij de haven (start_point), anders een plek die verder weg nog past.
static func maak_baan(lake: LakeData, wind_van: float) -> Dictionary:
	var op := CourseLoader.compass_to_dir(wind_van)        # de wind in, naar de boei
	var dwars := Vector2(-op.y, op.x)
	var st := lake.start_point
	var thuis := Vector2(float(st.get("x", 0.0)), float(st.get("z", 0.0)))
	var kandidaten: Array[Vector2] = []
	for r in range(0, 1300, 60):
		for k in range(maxi(1, r / 30)):
			var a := TAU * float(k) / float(maxi(1, r / 30))
			kandidaten.append(thuis + Vector2(cos(a), sin(a)) * float(r))
	var havens := Havens.new()
	for rak: float in RAKKEN:
		for s: Vector2 in kandidaten:
			if _past(lake, havens, s, op, dwars, rak):
				return {"id": "online-race", "name": "Race op de plas", "anchor": "world",
					"wind": {"from_deg": rad_to_deg(wind_van)},
					"start": {"x": s.x - op.x * ACHTER_LIJN, "z": s.y - op.y * ACHTER_LIJN, "heading_deg": rad_to_deg(wind_van)},
					"gates": [
						{"type": "start", "x": s.x, "z": s.y, "width": LIJN_BREED, "heading_deg": rad_to_deg(wind_van), "label": "Startlijn"},
						{"type": "mark", "x": s.x + op.x * rak, "z": s.y + op.y * rak, "rounding": "port", "label": "Loefboei"},
						{"type": "finish", "x": s.x, "z": s.y, "width": LIJN_BREED, "heading_deg": rad_to_deg(wind_van) + 180.0, "label": "Finish"},
					],
					"penalties": {"buoy_hit_s": 5},
					"stars": {"3": 1, "2": 2, "1": MAX_DUUR_S},
					"time_limit_s": MAX_DUUR_S}
	return {}


## Past een baan met de lijn in s en de boei op rak meter de wind in? Overal genoeg water, ook achter de lijn, en niet door een jachthaven.
static func _past(lake: LakeData, havens: Havens, s: Vector2, op: Vector2, dwars: Vector2, rak: float) -> bool:
	var punten: Array[Vector2] = [s + dwars * LIJN_BREED * 0.5, s - dwars * LIJN_BREED * 0.5,
		s - op * (ACHTER_LIJN + 30.0), s - op * (ACHTER_LIJN + 30.0) + dwars * 20.0, s - op * (ACHTER_LIJN + 30.0) - dwars * 20.0]
	for i in range(0, 11):
		punten.append(s + op * rak * float(i) / 10.0)
	for p in punten:
		if lake.land_sdf(p.x, p.y) > -VRIJ_WATER or not havens.bij(p.x, p.y).is_empty():
			return false
	return true


## Startplek n achter de lijn: rijen van vijf, 9 m uit elkaar, boeg dwars op de wind.
func startplek(n: int) -> Dictionary:
	var g: Array = _baan["gates"]
	var lijn: Vector2 = g[0]["center"]
	var op: Vector2 = g[0]["dir"]
	var dwars := Vector2(-op.y, op.x)
	var rij := n / 5
	var k: int = [0, 1, -1, 2, -2][n % 5]
	var p := lijn - op * (ACHTER_LIJN + rij * 12.0) + dwars * (k * 9.0)
	var wind_van := CourseLoader.dir_to_compass(op)
	return {"x": p.x, "z": p.y, "koers": wind_van + PI * 0.5}


## Eén stap van de server, na wereld.stap().
func stap(wereld: NetWereld, spelers: Dictionary) -> void:
	var tik := wereld.tik
	match fase:
		Fase.WACHT:
			if not spelers.is_empty():
				_roep_op(wereld, spelers)
		Fase.AFTELLEN:
			if spelers.is_empty():
				fase = Fase.WACHT
				anders = true
			elif tik >= start_tik:
				fase = Fase.BEZIG
				anders = true
		Fase.BEZIG:
			var t := float(tik - start_tik) * NetProtocol.TIK
			var klaar := true
			for id: int in lopers.keys():
				if not wereld.boten.has(id):
					lopers.erase(id)
					continue
				var r: CourseRunner = lopers[id]
				var p: BoatPhysics = wereld.boten[id]["phys"]
				var f := p.get_forward_xz()
				var was := r.is_done()
				r.update(Vector2(p.pos.x, p.pos.z), Vector2(f.x, f.z), t)
				if r.is_done() and not was:
					uitslag.append({"id": id, "naam": str(spelers.get(id, {}).get("naam", "?")),
						"tijd": t if r.state == CourseRunner.State.FINISHED else -1.0})
					anders = true
				klaar = klaar and r.is_done()
				var s := [r.next_index, int(r.state)]
				if _stand.get(id, []) != s:
					_stand[id] = s
					anders = true
			if klaar or t > MAX_DUUR_S:
				for id: int in lopers:
					if not (lopers[id] as CourseRunner).is_done():
						uitslag.append({"id": id, "naam": str(spelers.get(id, {}).get("naam", "?")), "tijd": -1.0})
				fase = Fase.UITSLAG
				eind_tik = tik
				anders = true
		Fase.UITSLAG:
			if float(tik - eind_tik) * NetProtocol.TIK > UITSLAG_S:
				fase = Fase.WACHT
				anders = true


## Nieuwe race: baan bij de wind van nu, iedereen achter de lijn, aftellen.
func _roep_op(wereld: NetWereld, spelers: Dictionary) -> void:
	baan = maak_baan(wereld.lake, wereld.env.wind_base_from)
	if baan.is_empty():
		return
	_baan = CourseLoader.parse(baan, wereld.lake)
	lopers.clear()
	uitslag.clear()
	_stand.clear()
	var n := 0
	for id: int in spelers:
		if not wereld.boten.has(id):
			continue
		var s := startplek(n)
		var b: Dictionary = wereld.boten[id]
		b["phys"].reset_state(s["x"], s["z"], s["koers"])
		b["resets"] = (int(b["resets"]) + 1) & 0xFF
		lopers[id] = CourseRunner.new(_baan)
		n += 1
	start_tik = wereld.tik + int(AFTELLEN_S / NetProtocol.TIK)
	fase = Fase.AFTELLEN
	anders = true


## Wie halverwege binnenkomt, kijkt deze race toe en doet de volgende mee.
func weg(id: int) -> void:
	lopers.erase(id)
	_stand.erase(id)
	anders = true


## Wat de spelers moeten weten: fase, baan, startschot, per boot het volgende doel en de uitslag.
func bericht() -> Dictionary:
	var stand := {}
	for id: int in lopers:
		var r: CourseRunner = lopers[id]
		stand[id] = [r.next_index, int(r.state)]
	return {"fase": int(fase), "baan": baan, "start_tik": start_tik, "stand": stand, "uitslag": uitslag}
