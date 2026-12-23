class_name NetRace
extends RefCounted
## Race in een eigen spel op de server (Samen zeilen): klaarliggen, aftellen, varen, uitslag, en opnieuw. De host
## (wie het spel opende) kiest de wind, de afstand tot de boeien, hoe lang er wordt afgeteld en of hij zelf op Start
## drukt of dat het vanzelf doorgaat. De baan is die van een olympische wedstrijd, berekend uit de wind en het meer:
## een startlijn dwars op de wind, bovenwinds de loefboei en de ontwijkboei (allebei over bakboord ronden), en voor de
## wind terug door dezelfde lijn als finish. De regels per boot zijn die van CourseRunner, net als bij een parkoers.

enum Fase { WACHT, AFTELLEN, BEZIG, UITSLAG }

const AFTELLEN: Array[int] = [30, 60, 120, 180, 300]       # s van de oproep tot het startschot, te kiezen
const AFSTANDEN: Array[int] = [80, 120, 160, 220, 300]     # m van de start tot de loefboei, te kiezen
const UITSLAG_S := 25.0          # s de uitslag laten zien, dan de volgende race
const MAX_DUUR_S := 900.0        # s na de start: wie dan niet binnen is, telt niet mee
const LIJN_BREED := 50.0         # m
const ACHTER_LIJN := 35.0        # m, eerste rij startplekken achter de lijn
const VRIJ_WATER := 25.0         # m, minimaal tot de kant voor boei en lijn
const NAKOMER_S := 60.0          # s na het startschot: wie dan nog binnenkomt, mag nog mee starten

var fase := Fase.WACHT
var baan := {}                   # ruwe baan, zoals CourseLoader.parse() hem leest (gaat zo naar de spelers)
var _baan := {}                  # geparste baan voor CourseRunner
var start_tik := 0               # tik van het startschot
var eind_tik := 0
var lopers := {}                 # id -> CourseRunner
var uitslag: Array = []          # [{id, naam, tijd}] op volgorde van binnenkomst; tijd < 0 = niet gefinisht
var _stand := {}                 # id -> [volgend doel, staat] zoals het laatst verstuurd is
var anders := true               # er is iets om rond te sturen
var aftellen := 60               # s
var afstand := 120               # m, gevraagd; past dat niet op het water, dan korter
var zelf_start := false          # true = wachten tot de host op Start drukt


## Keuzes van de host overnemen, alleen geldige waarden.
func stel_in(d: Dictionary) -> void:
	if d.get("aftellen") is int or d.get("aftellen") is float:
		aftellen = _dichtst(AFTELLEN, d["aftellen"])
	if d.get("afstand") is int or d.get("afstand") is float:
		afstand = _dichtst(AFSTANDEN, d["afstand"])
	if d.get("zelf_start") is bool:
		zelf_start = d["zelf_start"]
	anders = true


## Wat de host of de beheerder wil: keuzes, "start" of "opnieuw".
func opdracht(wereld: NetWereld, d: Dictionary) -> void:
	var was := afstand
	stel_in(d)
	if afstand != was and fase in [Fase.WACHT, Fase.AFTELLEN]:
		leg_uit(wereld)
	if d.get("start") == true and fase == Fase.WACHT:
		leg_uit(wereld)      # wie tijdens het wachten is weggedreven, ligt weer in het startvak
		start()
	elif d.get("opnieuw") == true:
		leg_uit(wereld)


static func _dichtst(lijst: Array[int], v: float) -> int:
	var uit := lijst[0]
	for x in lijst:
		if absf(x - v) < absf(uit - v):
			uit = x
	return uit


## De ontwijkboei ligt aan bakboord van de loefboei, een kwart van de afstand opzij (30 tot 60 m) en iets lager.
static func ontwijkboei(loef: Vector2, op: Vector2, rak: float) -> Vector2:
	return loef - Vector2(-op.y, op.x) * clampf(rak * 0.25, 30.0, 60.0) - op * 6.0


## Baan bij deze wind: eerst bij de haven (start_point), anders een plek die verder weg nog past.
static func maak_baan(lake: LakeData, wind_van: float, gevraagd := 120.0) -> Dictionary:
	var op := CourseLoader.compass_to_dir(wind_van)        # de wind in, naar de boei
	var dwars := Vector2(-op.y, op.x)                      # stuurboord als je de wind in kijkt
	var st := lake.start_point
	var thuis := Vector2(float(st.get("x", 0.0)), float(st.get("z", 0.0)))
	var kandidaten: Array[Vector2] = []
	for r in range(0, 1300, 60):
		for k in range(maxi(1, r / 30)):
			var a := TAU * float(k) / float(maxi(1, r / 30))
			kandidaten.append(thuis + Vector2(cos(a), sin(a)) * float(r))
	var havens := Havens.new()
	var graden := rad_to_deg(wind_van)
	for i in range(AFSTANDEN.size() - 1, -1, -1):
		var rak := float(AFSTANDEN[i])
		if rak > gevraagd + 0.5:
			continue
		for s: Vector2 in kandidaten:
			if _past(lake, havens, s, op, dwars, rak):
				var loef := s + op * rak
				var ont := ontwijkboei(loef, op, rak)
				return {"id": "online-race", "name": "Race op de plas", "anchor": "world",
					"wind": {"from_deg": graden}, "rak": rak,
					"start": {"x": s.x - op.x * ACHTER_LIJN, "z": s.y - op.y * ACHTER_LIJN, "heading_deg": graden},
					"gates": [
						{"type": "start", "x": s.x, "z": s.y, "width": LIJN_BREED, "heading_deg": graden, "label": "Startlijn"},
						{"type": "mark", "x": loef.x, "z": loef.y, "rounding": "port", "radius": 20.0, "sweep_deg": 70.0, "label": "Loefboei"},
						{"type": "mark", "x": ont.x, "z": ont.y, "rounding": "port", "radius": 20.0, "sweep_deg": 70.0, "label": "Ontwijkboei"},
						{"type": "finish", "x": s.x, "z": s.y, "width": LIJN_BREED, "heading_deg": graden + 180.0, "label": "Finish"},
					],
					"penalties": {"buoy_hit_s": 5},
					"stars": {"3": 1, "2": 2, "1": MAX_DUUR_S},
					"time_limit_s": MAX_DUUR_S}
	return {}


## Past een baan met de lijn in s en de loefboei op rak meter de wind in? Overal genoeg water, ook achter de lijn.
static func _past(lake: LakeData, havens: Havens, s: Vector2, op: Vector2, dwars: Vector2, rak: float) -> bool:
	var punten: Array[Vector2] = [s + dwars * LIJN_BREED * 0.5, s - dwars * LIJN_BREED * 0.5, ontwijkboei(s + op * rak, op, rak),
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
	if spelers.is_empty() and fase != Fase.WACHT:
		leg_uit(wereld)      # iedereen weg: schoon beginnen
		return
	match fase:
		Fase.WACHT:
			if not spelers.is_empty() and not zelf_start:
				start()
		Fase.AFTELLEN:
			if start_tik == 0:
				start_tik = tik + int(aftellen / NetProtocol.TIK)
				anders = true
			if tik >= start_tik:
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
				leg_uit(wereld)


## Baan leggen bij de wind (ook als die net wordt veranderd) en iedereen klaarleggen in het startvak.
func leg_uit(wereld: NetWereld) -> void:
	fase = Fase.WACHT
	start_tik = 0
	anders = true
	baan = maak_baan(wereld.lake, float(wereld.wind()["van"]), afstand)
	_baan = CourseLoader.parse(baan, wereld.lake) if not baan.is_empty() else {}
	lopers.clear()
	uitslag.clear()
	_stand.clear()
	for id: int in wereld.boten:
		erbij(wereld, id)


## Beginnen met aftellen.
func start() -> void:
	if fase == Fase.WACHT and not baan.is_empty():
		fase = Fase.AFTELLEN
		start_tik = 0
		anders = true


## Een boot in het startvak leggen. Wie ruim na het startschot binnenkomt, kijkt deze race toe en doet de volgende mee.
func erbij(wereld: NetWereld, id: int) -> void:
	if _baan.is_empty() or not wereld.boten.has(id):
		return
	var b: Dictionary = wereld.boten[id]
	var s := startplek(int(b["plek"]))
	b["phys"].reset_state(s["x"], s["z"], s["koers"])
	b["resets"] = (int(b["resets"]) + 1) & 0xFF
	if lopers.has(id):
		return
	if fase in [Fase.WACHT, Fase.AFTELLEN] or (fase == Fase.BEZIG and float(wereld.tik - start_tik) * NetProtocol.TIK < NAKOMER_S):
		lopers[id] = CourseRunner.new(_baan)
	anders = true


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
	return {"fase": int(fase), "baan": baan, "start_tik": start_tik, "stand": stand, "uitslag": uitslag,
		"aftellen": aftellen, "afstand": afstand, "zelf_start": zelf_start}
