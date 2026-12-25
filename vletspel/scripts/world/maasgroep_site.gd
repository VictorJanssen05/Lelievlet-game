class_name MaasgroepSite
extends RefCounted
## Indeling van de twee scoutingterreinen aan de haven, opgemeten op de satellietfoto
## (schaal ~0,1 m per pixel, gecorrigeerd voor de schuine opname) en de foto's:
##
##   noord  Scoutinggroep Stella Maris: bruin houten gebouw, betonnen erf met vuurplaats,
##          grasveld, bovenste steiger met vingersteigers en witte boten.
##   ----   hek (gescheiden terreinen)
##   midden Maasgroep 18: hoofdgebouw met de ingang in de binnenhoek, Ravennest, welpenlokaal,
##          groene loods tegen het hek, grasveld, tegels aan het water, insteekhaventje met hellinkje,
##          onderste steiger met lelievletten (noordkant) en het wachtschip Avontuur (zuidkant);
##          MS Bink staat op de kant, voor het balkon van het hoofdgebouw.
##   ----   haag
##   zuid   Rotterdamse Watersportvereniging met witte tent.
##
## Eén plek voor de maten, gebruikt door MaasgroepBuilder (3D), Walker (lopen + botsen met
## gebouwen/hekken), WorldBuilder (grond) en BoatPhysics.static_obstacles (kade/steigers).
##
## Terrein-assen (site-lokaal, meter):
##   a = langs de kade (+a = zuid, -a = noord / Stella Maris)
##   d = haaks op de kade (+d = het water op, -d = landinwaarts); kaderand op d = 0
## In 3D: site_xform() zet lokaal X = d, Y = omhoog, Z = a.

const A0 := -34.0        # noordrand (Stella Maris)
const A1 := 44.0         # zuidrand (RWV)
const D0 := -52.0        # westrand (Langepad, ingang)
const QUAY_H := 0.70     # bovenkant kade / terrein boven het water (m)
const JETTY_H := 0.69    # bovenkant steigerdek
const WALL_T := 0.3      # dikte kademuur (beschoeiing)
const B_SM := 1.8        # grens Stella Maris | Maasgroep 18
const HAAG_A := 29.45    # haag tussen Maasgroep 18 en de RWV
const SCHETS_A := 12.0   # de schets-assen (scripts/world/terrein/) hebben z = a - SCHETS_A
const POORT := [18.4, 21.6]   # ingang aan het Langepad, d = -47
## Insteekhaventje naast het hoofdgebouw (water tot in het terrein): a0, a1, d0 (kop), d1 = 0
const INLET := [18.5, 22.5, -14.0]
const HELLING_D := -10.0      # hier is het hellinkje te ondiep voor een boot
## De botenhelling in het haventje: een betonnen vlak met twee rails. Hij loopt van de kop van het haventje
## (d = INLET[2], kadehoogte) af tot SLIP_EIND, ver genoeg onder water om een vlet boven de kar te laten drijven.
const SLIP_A := 20.9          # hart van de rails
const SLIP_EIND := -0.4       # onderkant van het betonvlak (d)
const SLIP_STEIL := 0.16      # m zakken per m (9 graden)
const SLIP_SPOOR := 0.75      # halve spoorbreedte van de kar en de rails
const VLAGGENMAST_D := -20.35  # de witte vlaggenmast staat precies tussen de rails (a = SLIP_A), achter op het beton

## Schuin paadje langs het welpenlokaal naar de deur (assen van de schets): begin, vlak stuk en gevel (z), hoogte (m)
const HELLING_Z0 := 3.2
const HELLING_VLAK := -1.4
const HELLING_Z1 := -3.3
const HELLING_H := 0.26
const HELLING_PAAL := 1.25                 # z van het eerste houten paaltje
const WELPENBOOM := Vector2(-35.7, 0.2)    # (x, z) boom in het klimopbed

const VLET_HALF_LEN := 2.75
const VLET_HALF_BEAM := 0.9
const PAAL_R := 0.11               # straal van een meerpaal (boxpaal) bij de boxen
## De drie palen in het water ten zuiden van het eilandje voor de haven: daar leg je met één lijn aan om de zeilen te hijsen
## (PaalLijn). Wereld-xz, opgemeten op de luchtfoto's van PDOK van 2023 en 2026 (8 cm per pixel). Tussen het eilandje en de
## eerste paal past één vlet.
const EILANDPALEN: Array[Vector2] = [Vector2(-505.35, -10.3), Vector2(-505.45, -6.55), Vector2(-505.65, -2.95)]
const SCHOUW_LEN := 3.05           # m van het midden tot de spiegel van een lelieschouw
const SCHOUW_BREED := 1.1          # halve breedte met de zijzwaarden
const WACHT_LEN := 25.0
const WACHT_BEAM := 4.6
const KAJUIT := Vector2(7.2, 2.4)  # kajuitzeilboot van Stella Maris: lengte, breedte (HavenBoten "s")
const THOR_HEK := 3.77             # m van het zwaartepunt tot de rand van het zwemplateau (ThorPhysics: LOA 7,77 m)
const BINK := Vector2(7.8, -6.1)   # MS Bink op de kant, voor het balkon (a, d); boeg naar het haventje

## Groene loods (Maasgroep 18): hol gebouw tegen het hek, met de schuifdeur aan de noordkant (a0)
const SHED := {"a0": 22.0, "a1": 29.0, "d0": -47.0, "d1": -36.5, "h": 2.9, "door_d": -39.9, "door_w": 2.2}

## Botenloods: begane grond van het hoofdgebouw, met schuifdeuren aan de erfkant (a1) tussen d = deur[0] en deur[1].
const LOODS := {"a0": 2.3, "a1": 13.3, "d0": -20.7, "d1": -11.0, "h": 2.76, "deur": [-17.6, -13.8]}
## Plekken voor de vletten (naar Caspers foto's), in de volgorde waarin je ze vult: tegen de noordmuur, langs de
## ramen, en vlak achter de deuren (die staat voor de andere twee). hoek = draaiing van de kar (HellingKar.zet_vrij).
const LOODS_PLEKKEN := [{"a": 4.0, "d": -16.1, "hoek": 0.0}, {"a": 9.6, "d": -12.4, "hoek": -PI * 0.5}, {"a": 11.0, "d": -16.6, "hoek": 0.0}]
## Hoek voor de verfspullen in de loods, tegen de wand aan de waterkant (d1) naast de roeiriemen; je staat ervoor met
## je gezicht naar +d. Houd dit vrij van andere spullen.
const VERFHOEK := {"a0": 2.45, "a1": 4.85, "d0": -11.9, "d1": -11.12}

var origin := Vector2.ZERO   # wereld-xz van (a=0, d=0)
var u := Vector2(1, 0)       # wereld-richting van +d (het water op)
var v := Vector2(0, 1)       # wereld-richting van +a (langs de kade)

## Steigers in site-lokaal: [a1, d1, a2, d2, breedte]
var jetties: Array = []
## Ligplaatsen: {"a", "d", "dir": Vector2(da, dd) richting van de boeg, "kind": "vlet" | "wachtschip" | "thor"
## of van Stella Maris: "blauw" (lelievlet) | "sleper" | "kajuit"}
var berths: Array = []
## Massieve gebouwen: {"name", "a0", "a1", "d0", "d1"} (niet doorheen lopen)
var buildings: Array = []
## Hekken en losse muren: [a1, d1, a2, d2] (niet doorheen lopen)
var walls: Array = []
## De hekken daaruit die als gaashek getekend worden
var fences: Array = []
## Ligplaats van jouw eigen vlet (Vrij rondzeilen) + waar je op de steiger begint
var player_berth := {}
var player_spawn := Vector2.ZERO
var shed_door_open := false
## De jachthavens ernaast (Aeolus, WSVR, RZV): steigers en boten met hun botsing
var havens := Havens.new()
## Losse dingen waar je niet doorheen loopt (de kar op de helling): zelfde vorm als buildings
var losse_blokken: Array = []
## Losse dingen die schuin kunnen staan (vletten in de loods, de kar op het erf): [a1, d1, a2, d2, straal]
var losse_lijnen: Array = []
var rib_klaar := false        # ligt de RIB al in het water als je begint?
var rib_ruimte := 5.0         # m: ligt er een boot dichterbij dan dit, dan is de plek van de RIB bezet
var rib_plek := "in het haventje naast het hoofdgebouw"      # zo heet zijn ligplaats in de tips
var loods_open := false       # schuifdeuren van de botenloods
## Bomen op en om het terrein: [plek (x, z), soort (Bos.SOORTEN), hoogte in m]
var terreinbomen := _bomenlijst()
var losse_palen: Array[Vector2] = []      # palen los in het water, niet bij een box (wereld-xz)
var heeft_loods := true       # botenloods, groene loods en botenhelling; de andere kaarten hebben die niet


func _init(lake: LakeData) -> void:
	var st: Dictionary = lake.start_point if lake != null else {}
	if not st.is_empty():
		origin = Vector2(float(st["sx"]), float(st["sz"]))
		u = Vector2(-float(st["gx"]), -float(st["gz"])).normalized()
		v = Vector2(-u.y, u.x)
	if lake != null:
		if lake.kaart != Kaart.PLAS:
			havens = Havens.new(lake.kaart)
		else:
			losse_palen = EILANDPALEN
		havens.route = lake.route
	_layout()


func _layout() -> void:
	jetties.clear()
	berths.clear()
	buildings.clear()
	walls.clear()
	fences.clear()
	# ---- Stella Maris: bovenste steiger met T-kop en 5 vingersteigers naar het zuiden
	jetties.append([-12.3, -0.2, -12.3, 33.5, 1.8])
	jetties.append([-13.2, 33.5, -3.4, 33.5, 1.8])
	for dd: float in [8.5, 13.2, 18.0, 22.7, 27.4]:
		jetties.append([-12.3, dd, -7.4, dd, 0.7])
	# ---- Maasgroep 18: onderste steiger, met aan het eind een dwarse tak naar het noorden (luchtfoto)
	jetties.append([12.0, -0.2, 12.0, 37.5, 1.8])
	jetties.append([12.9, 37.5, 5.5, 37.5, 1.8])

	# Stella Maris, naar Caspers foto: dezelfde boten als bij ons, maar blauw met wit. Vier vletten in de boxen, een vlet en
	# een kajuitzeilboot langszij aan de noordkant en de sleepboot aan de kade.
	for dd: float in [10.85, 15.6, 20.35, 25.05]:
		berths.append({"a": -12.3 + 0.9 + 0.3 + VLET_HALF_LEN, "d": dd, "dir": Vector2(1, 0), "kind": "blauw"})
	berths.append({"a": -12.3 - 0.9 - 0.25 - VLET_HALF_BEAM, "d": 17.5, "dir": Vector2(0, 1), "kind": "blauw"})
	berths.append({"a": -12.3 - 0.9 - 0.25 - KAJUIT.y * 0.5, "d": 8.5, "dir": Vector2(0, -1), "kind": "kajuit"})
	berths.append({"a": -3.0, "d": 1.95, "dir": Vector2(1, 0), "kind": "sleper"})
	# Maasgroep 18, onderste steiger, noordkant: alle vletten met de spiegel naar de steiger en de kop naar het noorden,
	# zodat je in elke vlet kunt stappen (scripts/core/vloot.gd). Bij de kade de drie reservevletten, dan de Thor, en in
	# box 4 t/m 9 de zes vletten met een naam, daarna de schouwen.
	for k in 3:
		berths.append({"a": 12.0 - 0.9 - VLET_HALF_LEN - 0.3, "d": 4.4 + 3.3 * float(k), "dir": Vector2(-1, 0), "kind": "vlet",
			"boot": Vloot.KEUS + k})
	for k in range(3, 9):
		berths.append({"a": 12.0 - 0.9 - VLET_HALF_LEN - 0.3, "d": 18.0 + 2.4 * float(k - 3), "dir": Vector2(-1, 0), "kind": "vlet",
			"box": k + 1, "boot": k - 3})
	# Op de laatste twee plekken voor de dwarse tak de lelieschouwen, en de derde op de kopse kant: langszij aan de
	# buitenkant van die tak (satellietfoto). "wal" = waar je op de steiger staat om in te stappen.
	for k in 2:
		berths.append({"a": 12.0 - 0.9 - SCHOUW_LEN - 0.35, "d": 32.4 + 2.7 * float(k), "dir": Vector2(-1, 0), "kind": "schouw",
			"box": 10 + k, "boot": Vloot.KEUS + 3 + k})
	berths.append({"a": 9.0, "d": 37.5 + 0.9 + 0.3 + SCHOUW_BREED, "dir": Vector2(-1, 0), "kind": "schouw", "langszij": true,
		"wal": Vector2(9.5, 37.9), "boot": Vloot.KEUS + 5})
	# Onderste steiger, zuidkant: wachtschip Avontuur met stuurboord langszij, kop naar de wal
	berths.append({"a": 12.0 + 0.9 + WACHT_BEAM * 0.5 + 0.3, "d": 5.5 + WACHT_LEN * 0.5, "dir": Vector2(0, -1), "kind": "wachtschip"})
	# Boxen 1 t/m 3 (vrij): sleepboot Thor, hek naar de steiger, kop naar het noorden. Je stapt over het zwemplateau aan boord.
	berths.append({"a": 12.0 - 0.9 - 0.12 - THOR_HEK, "d": 14.6, "dir": Vector2(-1, 0), "kind": "thor"})
	# Motorboot Baldur naast het haventje: spiegel naar de kade, boeg naar buiten, recht voor de vaargeul tussen de Avontuur
	# en de steigers van de buren
	berths.append({"a": 23.3, "d": 3.1, "dir": Vector2(0, 1), "kind": "baldur"})
	# Jouw vlet: de box van de boot die je gekozen hebt; je begint op de steiger ernaast
	player_berth = vloot_berth(Vloot.gekozen())
	player_spawn = Vector2(12.0, float(player_berth["d"]))

	# ---- gebouwen (massief), volgens de goedgekeurde 3D-schets (a = schets-z + SCHETS_A)
	for g: Array in [
			["stella_maris", -18.5, -10.0, -32.0, -10.0],
			# in de botenloods (begane grond van de hal): verfhoek, riemen, werkbank, schragen met een rondhout, olievat, stijlen
			["verfhoek", 2.3, 4.9, -11.70, -11.0], ["schragen", 8.5, 11.5, -20.45, -20.05], ["riemen", 4.9, 5.65, -11.55, -11.0], ["werkbank", 3.6, 6.6, -20.6, -19.8], ["olievat", 2.45, 3.1, -19.0, -18.35],
			["stijl", 7.94, 8.06, -13.72, -13.6], ["stijl", 7.94, 8.06, -18.46, -18.34],
			["hal_kop_noord", 2.3, 4.6, -11.0, -9.5], ["hal_kop_zuid", 11.0, 13.3, -11.0, -9.5],
			["hal_west", 2.3, 7.8, -26.2, -20.7], ["wenteltrap", 11.6, 13.3, -9.5, -7.7],
			["ms_bink", BINK.x - 4.75, BINK.x + 4.0, BINK.y - 1.5, BINK.y + 1.5],
			["ravennest", 2.6, 8.7, -39.2, -30.4], ["ravennest_deur", 2.6, 7.1, -30.4, -26.2],
			["tussengang", 2.6, 8.7, -40.6, -39.2], ["welpen", 3.4, 16.0, -47.0, -40.6],
			# het erf (scripts/world/terrein/erf.gd); onder de overkapping kun je lopen
			["pionierpalen", 22.3, 29.0, -36.5, -35.2], ["aanhanger", 24.5, 27.6, -34.35, -32.25], ["dissel", 23.0, 24.5, -33.4, -33.2],
			["pallets", 27.75, 28.8, -33.6, -31.9], ["ton", 23.5, 24.1, -34.9, -34.3], ["kruiwagen", 21.6, 22.9, -36.3, -35.6],
			["banken", 20.1, 21.0, -36.2, -34.4], ["fietsen", 27.2, 28.6, -30.4, -27.0], ["fietsenrek", 23.75, 24.2, -30.5, -27.2],
			["achttien", 21.55, 23.05, -29.75, -28.6], ["stronk", 22.9, 23.4, -31.15, -30.65], ["welpenboom", 11.9, 12.5, -36.0, -35.4],
			["welpenmast", 20.35, 20.75, -32.3, -31.9],
			["magnolia", 14.2, 14.8, -23.2, -22.6], ["picknicktafel", 9.9, 12.9, -33.1, -30.9],
			["vuurplaats", 18.0, 19.2, -33.6, -32.4], ["vlaggenmast", SLIP_A - 0.2, SLIP_A + 0.2, VLAGGENMAST_D - 0.2, VLAGGENMAST_D + 0.2],
			["rwv", 30.6, 40.5, -34.0, -17.5], ["tent", 32.0, 37.0, -12.0, -4.5]]:
		buildings.append({"name": g[0], "a0": g[1], "a1": g[2], "d0": g[3], "d1": g[4]})
	# ---- groene loods: muren met een deuropening (de deur zelf zit in blocked())
	var s := SHED
	var a0: float = s["a0"]; var a1: float = s["a1"]; var d0: float = s["d0"]; var d1: float = s["d1"]
	var dd0: float = float(s["door_d"]) - float(s["door_w"]) * 0.5
	var dd1: float = float(s["door_d"]) + float(s["door_w"]) * 0.5
	walls.append([a1, d0, a1, d1]); walls.append([a0, d0, a1, d0]); walls.append([a0, d1, a1, d1])
	walls.append([a0, d0, a0, dd0]); walls.append([a0, dd1, a0, d1])
	# ---- botenloods: buitenmuren met de deuropening (de schuifdeuren zelf zitten in blocked())
	var la0: float = float(LOODS["a0"]) + 0.1; var la1: float = float(LOODS["a1"]) - 0.1
	var ld0: float = float(LOODS["d0"]) + 0.1; var ld1: float = float(LOODS["d1"]) - 0.1
	walls.append([la0, ld0, la0, ld1]); walls.append([la0, ld0, la1, ld0]); walls.append([la0, ld1, la1, ld1])
	walls.append([la1, ld0, la1, LOODS["deur"][0]]); walls.append([la1, LOODS["deur"][1], la1, ld1])
	walls.append([HAAG_A, -47.0, HAAG_A, -1.0])   # haag op de grens met de RWV
	walls.append([SCHETS_A - 0.1, helling_rand(-0.1) + 0.12, SCHETS_A + HELLING_PAAL, helling_rand(1.0) + 0.12])   # hoge paaltjes langs de helling
	# ---- hekken: grens met Stella Maris (de gebouwen vormen de rest), poort (a POORT, open), westrand van de buren
	fences.append([B_SM, D0, B_SM, -47.0]); fences.append([B_SM, -9.4, B_SM, -0.6])
	fences.append([16.0, -47.0, POORT[0], -47.0]); fences.append([POORT[1], -47.0, 22.0, -47.0])
	fences.append([A0, D0, -4.0, D0]); fences.append([-1.5, D0, B_SM, D0])
	fences.append([HAAG_A, -47.0, 33.0, -47.0]); fences.append([36.0, -47.0, A1, -47.0])
	walls.append_array(fences)
	# de twee opengeslagen poortvleugels
	for a: float in POORT:
		walls.append([a, -47.0, a, -45.45])


# ---------------------------------------------------------------- omrekenen
func to_world(a: float, d: float) -> Vector2:
	return origin + v * a + u * d


func to_local(x: float, z: float) -> Vector2:   # -> Vector2(a, d)
	var r := Vector2(x, z) - origin
	return Vector2(r.dot(v), r.dot(u))


## Wereld-yaw (rotation.y) voor iets waarvan lokaal +X langs `dir` (da, dd) moet wijzen.
func yaw_of(dir: Vector2) -> float:
	var w := v * dir.x + u * dir.y
	return -atan2(w.y, w.x)


static func _bomenlijst() -> Array:
	var uit := [[Vector2(-37, -13), "berk", 8.5], [Vector2(-32, -15.5), "els", 8.0], [Vector2(-54, -20), "linde", 11.0], [Vector2(-7, 14.4), "berk", 5.5],
		[WELPENBOOM, "els", 6.4], [Vector2(-38.6, 18.9), "berk", 7.0], [Vector2(-8, -13.2), "els", 6.0]]
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	for k in 18:      # langs het pad achter het terrein, met een opening bij de ingang
		var z := -32.0 + k * 4.0
		uit.append([Vector2(-53.0 - rng.randf() * (4.0 if absf(z - 8.0) > 5.0 else 0.5) - (7.0 if absf(z - 8.0) < 3.5 else 0.0), z),
			["linde", "els", "eik", "berk"][rng.randi() % 4], rng.randf_range(8.0, 12.5)])
	return uit


## Transform van het terrein: lokaal X = d (water op), Y = omhoog, Z = a (langs de kade).
func site_xform() -> Transform3D:
	var bx := Vector3(u.x, 0.0, u.y)
	var bz := Vector3(v.x, 0.0, v.y)
	return Transform3D(Basis(bx, Vector3.UP, bz), Vector3(origin.x, 0.0, origin.y))


# ---------------------------------------------------------------- helling naar het welpenlokaal
## Buitenrand (x = d) van het schuine paadje bij z (assen van de schets); bij de deur is het breder.
static func helling_rand(z: float) -> float:
	return lerpf(-37.9, -36.95, smoothstep(0.0, HELLING_Z1, z))


## Hoogte boven de tegels van het paadje dat langs het welpenlokaal oploopt naar de deur (0 ernaast).
static func helling_h(x: float, z: float) -> float:
	if z > HELLING_Z0 or z < HELLING_Z1 or x < -40.6 or x > helling_rand(z):
		return 0.0
	return HELLING_H * clampf((HELLING_Z0 - z) / (HELLING_Z0 - HELLING_VLAK), 0.0, 1.0)


# ---------------------------------------------------------------- vragen
## Ligt (x, z) op het kadeterrein (met extra rand `margin`)?
func contains(x: float, z: float, margin: float = 0.0) -> bool:
	var l := to_local(x, z)
	return l.x >= A0 - margin and l.x <= A1 + margin and l.y >= D0 - margin and l.y <= margin


## In (of binnen `margin` van) het insteekhaventje?
func in_inlet_local(l: Vector2, margin: float = 0.0) -> bool:
	return l.x >= float(INLET[0]) - margin and l.x <= float(INLET[1]) + margin and l.y >= float(INLET[2]) - margin and l.y <= 0.0 + margin


## Water vlak voor onze kade, tot aan de kademuur. De kaart heeft hier een ondiepe oever; in het echt is het er diep.
## marge = ook zover onder de kade zelf.
func voor_kade(x: float, z: float, marge: float = 0.0) -> bool:
	var l := to_local(x, z)
	return l.x > A0 + 4.0 and l.x < A1 and l.y > -marge and l.y < 14.0


func near_inlet(x: float, z: float, margin: float) -> bool:
	return in_inlet_local(to_local(x, z), margin)


## Het water vlak voor onze kade. De oever op de kaart (LakeData) is grof en ligt hier tot 1 m voor de echte kademuur; een
## boot die langs de kade ligt, houdt de muur zelf tegen.
func langs_kade(x: float, z: float) -> bool:
	var l := to_local(x, z)
	return l.x > 12.0 and l.x < 33.0 and l.y > 0.3 and l.y < 4.0


## Hoogte van het beton van de botenhelling op afstand d (landinwaarts gelijk met de tegels).
static func slip_h(d: float) -> float:
	return QUAY_H - SLIP_STEIL * clampf(d - float(INLET[2]), 0.0, SLIP_EIND - float(INLET[2]))


## Vaargeul naar de helling: het haventje en het stukje water ervoor. Hier houdt de oever op de kaart
## (LakeData, die het haventje niet kent) een boot niet tegen; dat doen de kademuren.
func in_slipgeul(x: float, z: float) -> bool:
	var l := to_local(x, z)
	return l.x > float(INLET[0]) and l.x < float(INLET[1]) and l.y > float(INLET[2]) and l.y < 4.0


## Ligt l (a, d) op het dek van een steiger? Recht afgesneden aan de uiteinden, net als het beeld.
## `rand` > 0: minstens zoveel van de rand af.
func op_dek(l: Vector2, rand := 0.0) -> bool:
	for j: Array in jetties:
		var p := Vector2(j[0], j[1])
		var as_ := Vector2(j[2], j[3]) - p
		var langs := (l - p).dot(as_.normalized())
		if langs >= rand and langs <= as_.length() - rand and absf((l - p).cross(as_.normalized())) <= float(j[4]) * 0.5 - rand:
			return true
	return false


## Hoogte van wat je hier betreedt (kade of steigerdek), of NAN als het hier water/elders is.
func deck_h(x: float, z: float) -> float:
	var l := to_local(x, z)
	if op_dek(l):
		return JETTY_H
	if l.x >= A0 and l.x <= A1 and l.y >= D0 and l.y <= 0.0 and not in_inlet_local(l):
		return QUAY_H + helling_h(l.y, l.x - SCHETS_A)
	return havens.deck_h(x, z)


func on_jetty(x: float, z: float) -> bool:
	var l := to_local(x, z)
	return op_dek(l) or not is_nan(havens.deck_h(x, z))


## Loopt hier een muur, hek of gebouw (niet doorheen lopen)?
func blocked(x: float, z: float, r: float = 0.28) -> bool:
	var l := to_local(x, z)
	if l.x < A0 - 2.0 or l.x > A1 + 2.0 or l.y < D0 - 2.0 or l.y > 1.0:
		return false
	for b: Dictionary in buildings + losse_blokken:
		if l.x > float(b["a0"]) - r and l.x < float(b["a1"]) + r and l.y > float(b["d0"]) - r and l.y < float(b["d1"]) + r:
			return true
	for w: Array in walls:
		if _seg_dist(l, Vector2(w[0], w[1]), Vector2(w[2], w[3])) < r + 0.1:
			return true
	for w: Array in losse_lijnen:
		if _seg_dist(l, Vector2(w[0], w[1]), Vector2(w[2], w[3])) < r + float(w[4]):
			return true
	if not loods_open:
		var la := float(LOODS["a1"])
		if _seg_dist(l, Vector2(la, LOODS["deur"][0]), Vector2(la, LOODS["deur"][1])) < r + 0.1:
			return true
	if not shed_door_open:
		var dd0: float = float(SHED["door_d"]) - float(SHED["door_w"]) * 0.5
		var dd1: float = float(SHED["door_d"]) + float(SHED["door_w"]) * 0.5
		if _seg_dist(l, Vector2(SHED["a0"], dd0), Vector2(SHED["a0"], dd1)) < r + 0.1:
			return true
	return false


## Staat (x, z) binnen in de groene loods?
func in_shed(x: float, z: float) -> bool:
	var l := to_local(x, z)
	return l.x > float(SHED["a0"]) and l.x < float(SHED["a1"]) and l.y > float(SHED["d0"]) and l.y < float(SHED["d1"])


## Is (x, z) binnen in de botenloods?
func in_loods(x: float, z: float) -> bool:
	var l := to_local(x, z)
	return l.x > float(LOODS["a0"]) and l.x < float(LOODS["a1"]) and l.y > float(LOODS["d0"]) and l.y < float(LOODS["d1"])


## Wereldpositie van het midden van de loodsdeur (aan de buitenkant) en van de motorstandaard binnen.
func shed_door_world() -> Vector2:
	return to_world(float(SHED["a0"]) - 0.6, float(SHED["door_d"]))


func shed_motor_local() -> Vector2:   # (a, d)
	return Vector2(float(SHED["a0"]) + 3.6, float(SHED["door_d"]) - 3.0)


## Waar de RIB te water gaat als je de motor van de bok pakt: in het insteekhaventje,
## vlak langs de zuidkant, met de kop naar buiten. -> {"p": wereld-xz, "hdg": kompaskoers}
func rib_launch() -> Dictionary:
	var p := to_world(float(INLET[1]) - 1.2, -4.2)
	var w := u
	return {"p": p, "hdg": atan2(w.x, -w.y)}


static func _seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 1e-6), 0.0, 1.0)
	return p.distance_to(a + ab * t)


## Botsbare capsules voor BoatPhysics.static_obstacles: kademuren, steigers, afgemeerde boten.
## Formaat zoals BoatPhysics.obstacles: {"a": Vector2, "b": Vector2, "r": float} in wereld-XZ. "boot": true = een boot
## (geen kade of steiger): daar zwem je omheen (Walker).
## met_vloot: ook de vletten van de vloot in hun box (samen zeilen: daar verplaatst niemand ze).
func obstacles(met_vloot := false) -> Array:
	var out: Array = []
	var hw := WALL_T * 0.5
	var ia0: float = INLET[0]; var ia1: float = INLET[1]; var id0: float = INLET[2]
	# Kade langs het water, onderbroken door het haventje, plus de wanden van het haventje
	out.append(_cap(A0, -hw, ia0, -hw, hw))
	out.append(_cap(ia1, -hw, A1, -hw, hw))
	out.append(_cap(ia0 - hw, 0.0, ia0 - hw, id0, hw))
	out.append(_cap(ia1 + hw, 0.0, ia1 + hw, id0, hw))
	out.append(_cap(ia0, HELLING_D, ia1, HELLING_D, hw))
	# Zij-kades (noord en zuid)
	out.append(_cap(A1 - hw, 0.0, A1 - hw, D0, hw))
	out.append(_cap(A0 + hw, 0.0, A0 + hw, D0, hw))
	for c: Dictionary in out:
		c["mat"] = "beton"      # voor SchadeSysteem; wat hieronder komt is hout, een boot of een schip
	for j: Array in jetties:      # de ronde kop van de capsule valt binnen het dek, zodat je er niet vóór al tegenaan vaart
		var r := float(j[4]) * 0.5
		var p := Vector2(j[0], j[1]); var q := Vector2(j[2], j[3])
		var in_ := (q - p).normalized() * r
		out.append(_cap(p.x + in_.x, p.y + in_.y, q.x - in_.x, q.y - in_.y, r))
	for p: Vector2 in losse_palen:
		out.append({"a": p, "b": p, "r": PAAL_R})
	for b: Dictionary in berths:
		var paal: Variant = box_paal(b, berths)
		if paal != null:
			var pw := to_world((paal as Vector2).x, (paal as Vector2).y)
			out.append({"a": pw, "b": pw, "r": PAAL_R})
		if b.has("boot") and not met_vloot:
			continue   # de vloot: VlootHaven geeft hun botsing, ze liggen niet altijd in hun box
		var kind: String = b["kind"]
		var r := VLET_HALF_BEAM
		var half := VLET_HALF_LEN - r
		if kind == "schouw":
			r = SCHOUW_BREED
			half = float(BootType.van(BootType.SCHOUW)["half_len"]) - r
		elif kind == "wachtschip":
			r = WACHT_BEAM * 0.5
			half = WACHT_LEN * 0.5 - r
		elif kind == "thor" or kind == "sleper":
			r = 1.495
			half = 7.77 * 0.5 - r
		elif kind in Bijboot.SOORTEN:
			r = Bijboot.breed(kind) * 0.5
			half = Bijboot.lang(kind) * 0.5 - r
		elif kind == "kajuit":
			r = KAJUIT.y * 0.5
			half = KAJUIT.x * 0.5 - r
		var dir: Vector2 = b["dir"]
		var c := _cap(float(b["a"]) - dir.x * half, float(b["d"]) - dir.y * half, float(b["a"]) + dir.x * half, float(b["d"]) + dir.y * half, r)
		if kind != "thor" and kind != "wachtschip":   # de Thor en de Avontuur hebben een echt dek: ThorMode/AvontuurLopen regelen dat
			c["boot"] = true
		else:
			c["mat"] = "staal"
		out.append(c)
	return out


## Plek (a, d) van de meerpaal (boxpaal) bij een box die haaks op een steiger ligt, of null als daar geen paal staat.
## Met `alle` erbij schuift de paal op naar het midden tussen twee boten als hij anders de buurboot raakt (bv. Orion / Poseidon).
static func box_paal(b: Dictionary, alle: Array = []) -> Variant:
	b = _buiten(b)
	var kind: String = b["kind"]
	if kind in ["wachtschip", "thor", "sleper"] or kind in Bijboot.SOORTEN or b.has("langszij"):
		return null
	var dir: Vector2 = b["dir"]
	if absf(dir.x) <= 0.5 or absf(float(b["d"])) <= 1.0:
		return null
	var half := VLET_HALF_LEN if kind != "schouw" else SCHOUW_LEN
	var bow_a := float(b["a"]) + dir.x * (half - 0.25)
	var bd := float(b["d"])
	var pd := bd + 1.3
	var hb := VLET_HALF_BEAM if kind != "schouw" else SCHOUW_BREED
	for o: Dictionary in alle:
		if (o["a"] == b["a"] and o["d"] == b["d"]) or o.has("langszij") or absf(float(o["a"]) - float(b["a"])) > 4.0:
			continue
		var od := float(o["d"])
		if od <= bd or od - bd > 3.0:
			continue
		var okind: String = o["kind"]
		var ohb := SCHOUW_BREED if okind == "schouw" else (1.495 if okind == "thor" else VLET_HALF_BEAM)
		var rand_links := bd + hb
		var rand_rechts := od - ohb
		if rand_rechts - rand_links < 0.8 and pd + PAAL_R > rand_rechts - 0.05:
			pd = (rand_links + rand_rechts) * 0.5
	return Vector2(bow_a + dir.x * 0.75, pd)


## Een box waar de boot met de neus naar de steiger ligt ("neus_in"), alsof hij andersom ligt: "dir" wijst dan het water op.
static func _buiten(b: Dictionary) -> Dictionary:
	return b.merged({"dir": -(b["dir"] as Vector2)}, true) if b.get("neus_in", false) else b


## Alle palen waar een lijn omheen kan: de boxpalen en de losse palen (wereld).
func palen() -> PackedVector2Array:
	var uit := PackedVector2Array(losse_palen)
	for b: Dictionary in berths:
		var p: Variant = box_paal(b, berths)
		if p != null:
			uit.append(to_world((p as Vector2).x, (p as Vector2).y))
	return uit


## De ligplaats (box) van vlet i van de vloot.
func vloot_berth(i: int) -> Dictionary:
	for b: Dictionary in berths:
		if int(b.get("boot", -1)) == i:
			return b
	return berths[0]


## Capsule van een vlet (of schouw) die op wereldpositie (x, z) ligt met kompaskoers hdg (botsing en lopen).
static func vlet_cap(x: float, z: float, hdg: float, soort := BootType.VLET) -> Dictionary:
	var t := BootType.van(soort)
	var r: float = t["half_breed"]
	var f := Vector2(sin(hdg), -cos(hdg)) * (float(t["half_len"]) - r)
	return {"a": Vector2(x, z) - f, "b": Vector2(x, z) + f, "r": r, "boot": true}


func _cap(a1: float, d1: float, a2: float, d2: float, r: float) -> Dictionary:
	return {"a": to_world(a1, d1), "b": to_world(a2, d2), "r": r}
