class_name NetProtocol
extends RefCounted
## Afspraken tussen server en spelers (WP-8.1): poorten, berichtsoorten en het in- en uitpakken van
## bediening en bootstanden. Server en spel gebruiken allebei dit bestand. Verandert er iets aan de
## berichten, verhoog dan VERSIE.

const VERSIE := 18
const TIK := 1.0 / 60.0            # s, één rekenstap
const STAND_ELKE := 3              # elke 3 stappen de standen versturen (20 keer per seconde)
const MAX_SPELERS := 8
const POORT := 48780               # UDP, het spel zelf
const ZOEK_POORTEN := [48777, 48778, 48779]   # UDP, "wie is er?" op de wifi
const ZOEK_VRAAG := "LELIEVLET?"
const MAAK_VRAAG := "LELIEVLET-MAAK"   # + JSON {naam, soort}: een eigen spel op de server openen
const KAMERS := 8                  # eigen spellen naast het hoofdspel, op POORT+1 .. POORT+KAMERS
const SOORTEN := ["vrij", "race"]
const NAAM_MAX := 14
const MAX_BERICHT := 4096          # bytes; alles wat groter is wordt weggegooid

## Eerste byte van elk bericht. Speler -> server: HALLO, INVOER, OPDRACHT, LOPER, AVONTUUR, BALDUR. Server ->
## speler: de rest.
## LOPER = waar je loopt en hoe je vlet ligt, AVONTUUR en BALDUR = het schip dat jij stuurt, LOS = de RIB's, de
## lopers, de botenkar, de Avontuur en de Baldur, VLOOT = wie welke boot heeft en waar de rest ligt, LIGPLAATS = daar ligt jouw boot nu,
## PAS = de persoonlijke vlet op een plek in de vloot (naam, nummer, kleur en alle schade; zonder naam: weer van de club),
## SCHADE = alleen wat er door een botsing bij kwam, SLUIS = hoe de sluizen staan (Vaarroute.schutten).
enum { HALLO, INVOER, OPDRACHT, WELKOM, WEIGER, SPELERS, WIND, STAND, RACE, MELDING, LOPER, AVONTUUR, LOS, VLOOT, LIGPLAATS, PAS, SCHADE, SLUIS, BALDUR }

const KANAAL_VAST := 0             # moet aankomen, op volgorde
const KANAAL_SNEL := 1             # mag wegvallen, de volgende is er zo

const INVOER_BYTES := 21
const FOK := ["normal", "bak", "los", "sb", "bb"]   # sb/bb: die schoot is aan, de speler kiest

## Stand van een boot als losse getallen. De volgorde is de volgorde op de lijn.
const STAND_FLOATS := ["x", "y", "z", "yaw", "pitch", "phi", "u", "v", "r", "p", "vy", "q"]
const STAND_KLEIN := ["boom", "jib", "rudder", "board", "main_hoist", "jib_hoist"]   # x 10000 in 16 bits; "rif" (slagen) x 1000 staat erachter
const STAND_BYTES := 79

## Achter de boten in een STAND: [is er een Thor? u8], en zo ja de Thor zelf en de sleep: [aantal u8][per lijn: id van
## de vlet s32, lengte in cm u16, kracht op de voorste boot x y z in N s16]
const THOR_FLOATS := ["x", "z", "yaw", "u", "v", "r", "heave", "roll", "pitch", "_roll_v", "_pitch_v", "_heave_v"]
const THOR_KLEIN := ["rudder", "rudder_cmd", "lever"]
const THOR_BYTES := 63
const LIJN_BYTES := 12

## In een LOS, per RIB: [id s32, resets u8, marge s8, stand, zit er iemand in u8]
const RIB_BYTES := 73

## LOPER: [soort u8][nr u16][vlaggen u8][plek in de loods s8][houding u8][schip u8][getallen f32]
const LOPER_VLAG := ["te_voet", "vast", "droog", "kaal", "kar", "kar_vrij", "neuslijn"]      # neuslijn: mx, mz = de paal, mh = de lengte
const LOPER_GETAL := ["x", "y", "z", "yaw", "speed", "mx", "mz", "mh", "px", "py", "pz", "pyaw", "ppitch", "pphi", "ka", "kd", "kh"]
const HOUDINGEN := ["stand", "walk", "run", "swim", "jump", "land", "wave", "trek", "duw", "buk"]
enum { SCHIP_GEEN, SCHIP_THOR, SCHIP_AVONTUUR }     # dan zijn x, y, z en yaw ten opzichte van dat schip
const LOPER_BYTES := 26            # in een LOS: [id s32, houding u8, schip u8, x y z yaw speed f32]

const AVONTUUR_GETAL := ["x", "z", "yaw", "u", "v", "heave", "roll", "pitch", "rudder", "lever", "rpm", "hut_f"]
## Een open motorboot (Baldur, Whaly, Animal): plek, stand, vaart, bediening en de druk per stuk van de romp (m³, voor zijn golven).
const BALDUR_GETAL := ["x", "y", "z", "yaw", "pitch", "roll", "vx", "vy", "vz", "rudder", "lever", "throttle", "rpm", "d0", "d1", "d2", "d3", "d4", "d5", "d6"]
const BALDUR_BYTES := 81           # [vlaggen u8: motor, ligt vast][getallen f32]

const AVONTUUR_BYTES := 49         # [vlaggen u8: motor, ligt vast, vier landvasten][getallen f32]


## De klok van server, spelers en nagebootste lijn. Altijd echte tijd; alleen test_net laat hem langzamer lopen op een
## computer die de server en twee spelers samen niet op volle snelheid kan uitrekenen.
static var klok_schaal := 1.0


static func nu_us() -> int:
	return int(Time.get_ticks_usec() * klok_schaal)


static func nu_ms() -> int:
	return int(Time.get_ticks_msec() * klok_schaal)


# ---------------------------------------------------------------- bediening

static func _i16(v: Variant) -> int:
	return int(round(clampf(_getal(v), -1.0, 1.0) * 32767.0))


static func _u16(v: Variant) -> int:
	return int(round(clampf(_getal(v), 0.0, 1.0) * 65535.0))


static func _getal(v: Variant) -> float:
	var f := float(v)
	return f if is_finite(f) else 0.0


static func pak_invoer(st: Dictionary) -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(INVOER_BYTES)
	b.encode_s16(0, _i16(st.get("rudder", 0.0)))
	b.encode_u16(2, _u16(st.get("sheet", 0.45)))
	b.encode_u16(4, _u16(st.get("jib_sheet", 0.45)))
	b.encode_u16(6, _u16(st.get("piekeval", 0.55)))
	b.encode_u16(8, _u16(st.get("outhaul", 0.5)))
	b.encode_u16(10, _u16(st.get("jib_lead", 0.45)))
	b.encode_s16(12, _i16(st.get("crew_trim_x", 0.0)))
	b.encode_s16(14, _i16(st.get("crew_hike_z", 0.0)))
	b.encode_u8(16, maxi(0, FOK.find(str(st.get("jib_mode", "normal")))))
	b.encode_u8(17, clampi(int(st.get("crew_count", 2)), 2, 4))
	var vlag := 0
	for i in 6:
		var aan: bool = [float(st.get("board", 1.0)) > 0.5, float(st.get("main_hoist", 1.0)) > 0.5,
			float(st.get("jib_hoist", 1.0)) > 0.5, bool(st.get("auto_hike", true)), bool(st.get("bailing", false)),
			bool(st.get("free_helm", false))][i]
		vlag |= int(aan) << i
	var wrikt := bool(st.get("wrikstand", false))      # de wrikriem en de motorhandel delen hetzelfde vakje
	b.encode_u8(18, vlag | (int(bool(st.get("motor", false))) << 6) | (int(wrikt) << 7))   # motor en handel: alleen aan het stuur van de Thor
	b.encode_s8(19, int(round(clampf(_getal(st.get("wrik" if wrikt else "lever", 0.0)), -1.0, 1.0) * 127.0)))
	b.encode_u8(20, roundi(clampf(_getal(st.get("rif", 0.0)), 0.0, 12.0) * 10.0) | (int(bool(st.get("stormfok", false))) << 7))
	return b


## Uitpakken kan nooit waarden buiten de grenzen geven, wat een speler ook opstuurt.
static func lees_invoer(b: PackedByteArray, o: int = 0) -> Dictionary:
	var vlag := b.decode_u8(o + 18)
	return {
		"rudder": maxf(-1.0, b.decode_s16(o) / 32767.0),
		"sheet": b.decode_u16(o + 2) / 65535.0,
		"jib_sheet": b.decode_u16(o + 4) / 65535.0,
		"piekeval": b.decode_u16(o + 6) / 65535.0,
		"outhaul": b.decode_u16(o + 8) / 65535.0,
		"jib_lead": b.decode_u16(o + 10) / 65535.0,
		"crew_trim_x": maxf(-1.0, b.decode_s16(o + 12) / 32767.0),
		"crew_hike_z": maxf(-1.0, b.decode_s16(o + 14) / 32767.0),
		"jib_mode": FOK[mini(b.decode_u8(o + 16), FOK.size() - 1)],
		"crew_count": clampi(b.decode_u8(o + 17), 2, 4),
		"board": float(vlag & 1),
		"main_hoist": float((vlag >> 1) & 1),
		"jib_hoist": float((vlag >> 2) & 1),
		"auto_hike": bool((vlag >> 3) & 1),
		"bailing": bool((vlag >> 4) & 1),
		"motor": bool((vlag >> 6) & 1),
		"lever": 0.0 if vlag & 128 else maxf(-1.0, b.decode_s8(o + 19) / 127.0),
		"wrikstand": bool(vlag & 128),
		"wrik": maxf(-1.0, b.decode_s8(o + 19) / 127.0) if vlag & 128 else 0.0,
		"rif": minf(12.0, (b.decode_u8(o + 20) & 127) / 10.0),
		"stormfok": bool(b.decode_u8(o + 20) & 128),
		"free_helm": bool((vlag >> 5) & 1),   # helmstok losgelaten: het roer zoekt zelf zijn stand
	}


# ---------------------------------------------------------------- stand van een boot

static func stand_van(p: BoatPhysics) -> Dictionary:
	return {
		"x": p.pos.x, "y": p.pos.y, "z": p.pos.z, "yaw": wrapf(p.yaw, -PI, PI), "pitch": p.pitch, "phi": p.phi,
		"u": p.u, "v": p.v, "r": p.r, "p": p.p_roll, "vy": p.vy, "q": p.q_pitch,
		"boom": p.boom, "jib": p.jib, "rudder": p.rudder, "board": p.board,
		"main_hoist": p.main_hoist, "jib_hoist": p.jib_hoist, "rif": p.rif, "stormfok": p.stormfok,
		"water": p.hydro.water_in_boat_kg, "kracht": p.sail_force, "side": p.side, "jside": p.jside,
		# hoe slap de zeilen echt staan (1 - doekvulling uit de zeilfysica), zodat anderen precies zien hoe je trimt
		"flap": _slap(p.vlm, true), "jflap": _slap(p.vlm, false), "jib_f": p.vlm.jib_force.length(), "massa": p.hydro.total_mass,
	}


## 0 = doek vol, 1 = doek slap (killen, of in de vuile wind van een ander), gemiddeld over de zeilstroken.
static func _slap(vlm: SailVLM, groot: bool) -> float:
	if vlm == null or vlm.strip_fill.size() < vlm.n_strips:
		return 0.0
	var i0 := 0 if groot else vlm.n_main_v
	var i1 := vlm.n_main_v if groot else vlm.n_strips
	var s := 0.0
	for i in range(i0, i1):
		s += vlm.strip_fill[i]
	return clampf(1.0 - s / maxf(float(i1 - i0), 1.0), 0.0, 1.0)


static func pak_stand(b: PackedByteArray, o: int, id: int, resets: int, marge: int, s: Dictionary) -> void:
	b.encode_s32(o, id)
	b.encode_u8(o + 4, resets & 0xFF)
	b.encode_s8(o + 5, clampi(marge, -127, 127))
	var k := o + 6
	for n: String in STAND_FLOATS:
		b.encode_float(k, float(s[n]))
		k += 4
	for n: String in STAND_KLEIN:
		b.encode_s16(k, int(round(clampf(float(s[n]), -3.2, 3.2) * 10000.0)))
		k += 2
	b.encode_u16(k, roundi(clampf(float(s["rif"]), 0.0, 12.0) * 1000.0))
	k += 2
	b.encode_u16(k, int(clampf(float(s["water"]) * 20.0, 0.0, 65535.0)))
	b.encode_u16(k + 2, int(clampf(float(s["kracht"]), 0.0, 65535.0)))
	b.encode_u8(k + 4, int(float(s["side"]) > 0.0) | (int(float(s["jside"]) > 0.0) << 1) | (int(bool(s.get("onbemand", false))) << 2)
		| (int(bool(s.get("droog", false))) << 3) | (int(bool(s.get("kaal", false))) << 4) | (int(bool(s.get("wrikstand", false))) << 5)
		| (int(bool(s.get("stormfok", false))) << 6) | (int(bool(s.get("neuslijn", false))) << 7))
	b.encode_u8(k + 5, int(clampf(float(s["flap"]), 0.0, 1.0) * 255.0))
	b.encode_u8(k + 6, int(clampf(float(s.get("jflap", s["flap"])), 0.0, 1.0) * 255.0))
	b.encode_u16(k + 7, int(clampf(float(s.get("jib_f", 0.0)), 0.0, 65535.0)))
	b.encode_u16(k + 9, int(clampf(float(s.get("massa", 900.0)) * 10.0, 0.0, 65535.0)))


static func lees_stand(b: PackedByteArray, o: int) -> Dictionary:
	var s := {"id": b.decode_s32(o), "resets": b.decode_u8(o + 4), "marge": b.decode_s8(o + 5)}
	var k := o + 6
	for n: String in STAND_FLOATS:
		s[n] = b.decode_float(k)
		k += 4
	for n: String in STAND_KLEIN:
		s[n] = b.decode_s16(k) / 10000.0
		k += 2
	s["rif"] = b.decode_u16(k) / 1000.0
	k += 2
	s["water"] = b.decode_u16(k) / 20.0
	s["kracht"] = float(b.decode_u16(k + 2))
	var z := b.decode_u8(k + 4)
	s["side"] = 1.0 if z & 1 else -1.0
	s["jside"] = 1.0 if z & 2 else -1.0
	s["onbemand"] = bool(z & 4)      # niemand aan boord
	s["droog"] = bool(z & 8)         # op de kar of in de loods
	s["kaal"] = bool(z & 16)         # zonder mast en roer
	s["wrikstand"] = bool(z & 32)
	s["stormfok"] = bool(z & 64)
	s["neuslijn"] = bool(z & 128)    # met de neus aan een paal (PaalLijn)
	s["flap"] = b.decode_u8(k + 5) / 255.0
	s["jflap"] = b.decode_u8(k + 6) / 255.0
	s["jib_f"] = float(b.decode_u16(k + 7))
	s["massa"] = b.decode_u16(k + 9) / 10.0
	return s


# ---------------------------------------------------------------- de Thor en de sleep

static func thor_stand_van(t: ThorPhysics) -> Dictionary:
	var s := {"x": t.pos.x, "z": t.pos.z, "yaw": wrapf(t.yaw, -PI, PI), "rpm": t.rpm, "motor": t.running}
	for n: String in THOR_FLOATS.slice(3) + THOR_KLEIN:
		s[n] = t.get(n)
	return s


static func zet_thor(t: ThorPhysics, s: Dictionary) -> void:
	t.pos = Vector3(s["x"], 0.0, s["z"])
	t.yaw = s["yaw"]
	t.rpm = s["rpm"]
	for n: String in THOR_FLOATS.slice(3) + ["rudder"]:
		t.set(n, s[n])
	t.speed = Vector2(t.u, t.v).length()


# ---------------------------------------------------------------- RIB

static func rib_stand_van(r: RibPhysics) -> Dictionary:
	return {"pos": r.pos, "vel": r.vel, "omega": r.omega, "q": r.basis.get_rotation_quaternion(),
		"throttle": r.throttle, "steer": r.steer, "trim": r.trim, "vent": r.vent, "druk": r.drukken()}


static func zet_rib(r: RibPhysics, s: Dictionary) -> void:
	r.pos = s["pos"]
	r.vel = s["vel"]
	r.omega = s["omega"]
	r.basis = Basis((s["q"] as Quaternion).normalized())
	r.vent = s["vent"]
	r.speed = Vector2(r.vel.x, r.vel.z).length()


static func pak_rib(id: int, resets: int, marge: int, bemand: bool, s: Dictionary) -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(RIB_BYTES)
	b.encode_s32(0, id)
	b.encode_u8(4, resets & 0xFF)
	b.encode_s8(5, clampi(marge, -127, 127))
	var k := 6
	for n: String in ["pos", "vel", "omega"]:
		for a in 3:
			b.encode_float(k, (s[n] as Vector3)[a])
			k += 4
	var q: Quaternion = s["q"]
	for w: float in [q.x, q.y, q.z, q.w, s["throttle"], s["steer"], s["trim"], s["vent"]]:
		b.encode_s16(k, _i16(w))
		k += 2
	var druk: PackedFloat32Array = s["druk"]      # per sectie, in 0,1 liter
	for j in RibPhysics.SECTIES:
		b.encode_u16(k + j * 2, int(clampf(druk[j] * 10000.0, 0.0, 65535.0)))
	b.encode_u8(RIB_BYTES - 1, int(bemand))
	return b


static func lees_rib(b: PackedByteArray, o: int) -> Dictionary:
	var s := {"id": b.decode_s32(o), "resets": b.decode_u8(o + 4), "marge": b.decode_s8(o + 5)}
	var k := o + 6
	for n: String in ["pos", "vel", "omega"]:
		s[n] = Vector3(b.decode_float(k), b.decode_float(k + 4), b.decode_float(k + 8))
		k += 12
	var g: Array[float] = []
	for i in 8:
		g.append(b.decode_s16(k + i * 2) / 32767.0)
	s["q"] = Quaternion(g[0], g[1], g[2], g[3]).normalized() if absf(g[0]) + absf(g[1]) + absf(g[2]) + absf(g[3]) > 0.1 else Quaternion.IDENTITY
	s["throttle"] = g[4]; s["steer"] = g[5]; s["trim"] = g[6]; s["vent"] = g[7]
	var druk := PackedFloat32Array()
	for j in RibPhysics.SECTIES:
		druk.append(b.decode_u16(k + 16 + j * 2) / 10000.0)
	s["druk"] = druk
	s["bemand"] = b.decode_u8(o + RIB_BYTES - 1) != 0
	return s


static func pak_thor(stuurman: int, resets: int, marge: int, vast: bool, s: Dictionary, sleep: Sleep, krachten: Array) -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(THOR_BYTES + 1 + sleep.links.size() * LIJN_BYTES)
	b.encode_s32(0, stuurman)
	b.encode_u8(4, resets & 0xFF)
	b.encode_s8(5, clampi(marge, -127, 127))
	b.encode_u8(6, int(vast) | (int(bool(s["motor"])) << 1))
	b.encode_u16(7, int(clampf(s["rpm"], 0.0, 65535.0)))
	var k := 9
	for n: String in THOR_FLOATS:
		b.encode_float(k, float(s[n]))
		k += 4
	for n: String in THOR_KLEIN:
		b.encode_s16(k, int(round(clampf(float(s[n]), -3.2, 3.2) * 10000.0)))
		k += 2
	_pak_lijnen(b, k, sleep, krachten)
	return b


## [aantal u8][per lijn: id s32, lengte u16 cm, kracht 3 x s16]
static func _pak_lijnen(b: PackedByteArray, k: int, sleep: Sleep, krachten: Array) -> void:
	b.encode_u8(k, sleep.links.size())
	k += 1
	for i in sleep.links.size():
		b.encode_s32(k, sleep.links[i]["id"])
		b.encode_u16(k + 4, int(float(sleep.links[i]["lang"]) * 100.0))
		var f: Vector3 = krachten[i] if i < krachten.size() else Vector3.ZERO
		for a in 3:
			b.encode_s16(k + 6 + a * 2, int(clampf(f[a], -32767.0, 32767.0)))
		k += LIJN_BYTES


static func pak_lijnen(sleep: Sleep, krachten: Array) -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(1 + sleep.links.size() * LIJN_BYTES)
	_pak_lijnen(b, 0, sleep, krachten)
	return b


## De lijnen vanaf o tot het eind van het bericht.
static func _lees_lijnen(b: PackedByteArray, o: int) -> Array:
	var uit := []
	for k in range(o + 1, o + 1 + b.decode_u8(o) * LIJN_BYTES, LIJN_BYTES):
		uit.append({"id": b.decode_s32(k), "lang": b.decode_u16(k + 4) / 100.0,
			"f": Vector3(b.decode_s16(k + 6), b.decode_s16(k + 8), b.decode_s16(k + 10))})
	return uit


## {} als het niet klopt. "lijnen": [{id, lang, f: Vector3}], van voor naar achter.
static func lees_thor(b: PackedByteArray, o: int) -> Dictionary:
	if b.size() < o + THOR_BYTES + 1 or b.size() != o + THOR_BYTES + 1 + b.decode_u8(o + THOR_BYTES) * LIJN_BYTES:
		return {}
	var vlag := b.decode_u8(o + 6)
	var s := {"stuurman": b.decode_s32(o), "resets": b.decode_u8(o + 4), "marge": b.decode_s8(o + 5), "vast": bool(vlag & 1),
		"motor": bool(vlag & 2), "rpm": float(b.decode_u16(o + 7)), "lijnen": []}
	var k := o + 9
	for n: String in THOR_FLOATS:
		s[n] = b.decode_float(k)
		k += 4
	for n: String in THOR_KLEIN:
		s[n] = b.decode_s16(k) / 10000.0
		k += 2
	s["lijnen"] = _lees_lijnen(b, k)
	return s


# ---------------------------------------------------------------- te voet, de botenkar en de Avontuur

static func _getallen(b: PackedByteArray, o: int, namen: Array, uit: Dictionary) -> bool:
	for i in namen.size():
		var f := b.decode_float(o + i * 4)
		if not is_finite(f) or absf(f) > 1e5:
			return false
		uit[namen[i]] = f
	return true


static func pak_loper(d: Dictionary) -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(7)
	b.encode_u8(0, LOPER)
	b.encode_u16(1, int(d.get("nr", 0)) & 0xFFFF)
	var vlag := 0
	for i in LOPER_VLAG.size():
		vlag |= int(bool(d.get(LOPER_VLAG[i], false))) << i
	b.encode_u8(3, vlag)
	b.encode_s8(4, int(d.get("loods", -1)))
	b.encode_u8(5, maxi(0, HOUDINGEN.find(str(d.get("houding", "stand")))))
	b.encode_u8(6, int(d.get("schip", SCHIP_GEEN)))
	b.append_array(PackedFloat32Array(LOPER_GETAL.map(func(n: String) -> float: return float(d.get(n, 0.0)))).to_byte_array())
	return b


## {} als het niet klopt.
static func lees_loper(b: PackedByteArray) -> Dictionary:
	if b.size() != 7 + LOPER_GETAL.size() * 4 or b.decode_u8(5) >= HOUDINGEN.size() or b.decode_u8(6) > SCHIP_AVONTUUR:
		return {}
	var d := {"nr": b.decode_u16(1), "loods": clampi(b.decode_s8(4), -1, 20), "houding": HOUDINGEN[b.decode_u8(5)], "schip": b.decode_u8(6)}
	for i in LOPER_VLAG.size():
		d[LOPER_VLAG[i]] = bool((b.decode_u8(3) >> i) & 1)
	return d if _getallen(b, 7, LOPER_GETAL, d) else {}


static func pak_avontuur(s: Dictionary) -> PackedByteArray:
	var b := PackedByteArray([int(bool(s["motor"])) | (int(bool(s["vast"])) << 1) | (int(s["lijnen"]) << 2)])
	b.append_array(PackedFloat32Array(AVONTUUR_GETAL.map(func(n: String) -> float: return float(s[n]))).to_byte_array())
	return b


static func lees_avontuur(b: PackedByteArray, o: int) -> Dictionary:
	if b.size() < o + AVONTUUR_BYTES:
		return {}
	var s := {"motor": bool(b.decode_u8(o) & 1), "vast": bool(b.decode_u8(o) & 2), "lijnen": (b.decode_u8(o) >> 2) & 15}
	return s if _getallen(b, o + 1, AVONTUUR_GETAL, s) else {}


## De Avontuur als losse getallen. vast = hij ligt helemaal stil, lijnen = een bit per landvast (AvontuurLijnen).
static func avontuur_stand_van(a: WachtschipPhysics, vast: bool, lijnen: int) -> Dictionary:
	var s := {"x": a.pos.x, "z": a.pos.z, "motor": a.running, "vast": vast, "lijnen": lijnen}
	for n: String in AVONTUUR_GETAL.slice(2):
		s[n] = a.get(n)
	return s


static func zet_avontuur(a: WachtschipPhysics, s: Dictionary) -> void:
	a.pos = Vector3(s["x"], a.pos.y, s["z"])
	a.running = s["motor"]
	for n: String in AVONTUUR_GETAL.slice(2):
		a.set(n, s[n])
	a.speed = Vector2(a.u, a.v).length()
	a.gear = 0 if absf(a.lever) < WachtschipPhysics.NEUTRAL else int(signf(a.lever))


static func pak_baldur(s: Dictionary) -> PackedByteArray:
	var b := PackedByteArray([int(bool(s["motor"])) | (int(bool(s["vast"])) << 1)])
	b.append_array(PackedFloat32Array(BALDUR_GETAL.map(func(n: String) -> float: return float(s[n]))).to_byte_array())
	return b


static func lees_baldur(b: PackedByteArray, o: int) -> Dictionary:
	if b.size() < o + BALDUR_BYTES:
		return {}
	var s := {"motor": bool(b.decode_u8(o) & 1), "vast": bool(b.decode_u8(o) & 2)}
	return s if _getallen(b, o + 1, BALDUR_GETAL, s) else {}


static func baldur_stand_van(p: BaldurPhysics, vast: bool) -> Dictionary:
	var r := (Basis(Vector3.UP, -p.yaw_hoek()) * p.basis).orthonormalized()      # wat er na de koers nog aan stampen en slingeren in zit
	var s := {"motor": p.running, "vast": vast, "x": p.pos.x, "y": p.pos.y, "z": p.pos.z, "yaw": p.yaw_hoek(),
		"pitch": asin(clampf(r.x.y, -1.0, 1.0)), "roll": atan2(-r.z.y, r.y.y), "vx": p.vel.x, "vy": p.vel.y, "vz": p.vel.z,
		"rudder": p.rudder, "lever": p.lever, "throttle": p.throttle, "rpm": p.rpm}
	var druk := p.drukken()
	for j in BaldurPhysics.SECTIES:
		s["d%d" % j] = druk[j]
	return s


static func baldur_xf(s: Dictionary) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, s["yaw"]) * Basis(Vector3.BACK, s["pitch"]) * Basis(Vector3.RIGHT, s["roll"]), Vector3(s["x"], s["y"], s["z"]))


static func baldur_druk(s: Dictionary) -> PackedFloat32Array:
	var uit := PackedFloat32Array()
	for j in BaldurPhysics.SECTIES:
		uit.append(maxf(0.0, s["d%d" % j]))
	return uit


static func zet_baldur(p: BaldurPhysics, s: Dictionary) -> void:
	var xf := baldur_xf(s)
	p.pos = xf.origin
	p.basis = xf.basis
	p.vel = Vector3(s["vx"], s["vy"], s["vz"])
	p.speed = Vector2(p.vel.x, p.vel.z).length()
	p.u = p.vel.dot(p.basis.x)
	p.running = s["motor"]
	for n: String in ["rudder", "lever", "throttle", "rpm"]:
		p.set(n, s[n])
	p.zet_drukken(baldur_druk(s))


## {soort: stand met stuurman en lijnen}, of null als het bericht niet klopt.
static func _lees_motorboten(b: PackedByteArray, o: int) -> Variant:
	var uit := {}
	var n := b.decode_u8(o)
	o += 1
	for i in n:
		var sl := o + 5 + BALDUR_BYTES
		if b.size() <= sl or b.decode_u8(o) >= Bijboot.SOORTEN.size() or b.size() < sl + 1 + b.decode_u8(sl) * LIJN_BYTES:
			return null
		var s := lees_baldur(b, o + 5)
		if s.is_empty():
			return null
		s.merge({"stuurman": b.decode_s32(o + 1), "resets": 0, "lijnen": _lees_lijnen(b, sl)})
		uit[Bijboot.SOORTEN[b.decode_u8(o)]] = s
		o = sl + 1 + b.decode_u8(sl) * LIJN_BYTES
	return uit if o == b.size() else null


## Per loper in een LOS: id, houding, schip, plek, richting en snelheid.
static func pak_los_loper(id: int, l: Dictionary) -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(6)
	b.encode_s32(0, id)
	b.encode_u8(4, HOUDINGEN.find(l["houding"]))
	b.encode_u8(5, l["schip"])
	b.append_array(PackedFloat32Array([l["x"], l["y"], l["z"], l["yaw"], l["speed"]]).to_byte_array())
	return b


## [soort u8][tik u32][n][RIB's][n][lopers][wie heeft de kar s32][kar los u8][a d hoek f32][stuurman s32][Avontuur][n][motorboten: soort u8, stuurman s32, stand, de sleep erachter]
static func lees_los(b: PackedByteArray) -> Dictionary:
	if b.size() < 6:
		return {}
	var uit := {"tik": b.decode_u32(1), "ribs": {}, "lopers": {}}
	var n := b.decode_u8(5)
	var o := 6
	if b.size() <= o + n * RIB_BYTES:
		return {}
	for i in n:
		var r := lees_rib(b, o)
		uit["ribs"][r["id"]] = r
		o += RIB_BYTES
	n = b.decode_u8(o)
	o += 1
	var mb := o + n * LOPER_BYTES + 21 + AVONTUUR_BYTES
	if b.size() <= mb:
		return {}
	uit["motorboten"] = _lees_motorboten(b, mb)
	if uit["motorboten"] == null:
		return {}
	for i in n:
		var l := {"houding": HOUDINGEN[mini(b.decode_u8(o + 4), HOUDINGEN.size() - 1)], "resets": b.decode_u8(o + 5), "schip": b.decode_u8(o + 5)}
		_getallen(b, o + 6, ["x", "y", "z", "yaw", "speed"], l)
		uit["lopers"][b.decode_s32(o)] = l
		o += LOPER_BYTES
	uit["kar"] = {"wie": b.decode_s32(o), "vrij": b.decode_u8(o + 4) != 0}
	_getallen(b, o + 5, ["a", "d", "hoek"], uit["kar"])
	uit["avontuur"] = lees_avontuur(b, o + 21)
	uit["avontuur"].merge({"stuurman": b.decode_s32(o + 17), "resets": 0})
	return uit


# ---------------------------------------------------------------- gewone berichten (weinig, mogen groter)

static func pak(soort: int, inhoud: Dictionary) -> PackedByteArray:
	var b := PackedByteArray([soort])
	b.append_array(var_to_bytes(inhoud))
	return b


## {} als het geen geldig bericht is. Objecten uitpakken staat uit, dus een bericht kan geen code meebrengen.
static func lees(b: PackedByteArray) -> Dictionary:
	if b.size() < 9 or b.size() > MAX_BERICHT:
		return {}
	var v: Variant = bytes_to_var(b.slice(1))
	return v if v is Dictionary else {}


static func nette_naam(n: Variant) -> String:
	var uit := ""
	for c in str(n).left(60):
		if c.unicode_at(0) >= 32 and c.unicode_at(0) != 127:
			uit += c
	uit = uit.strip_edges().left(NAAM_MAX).strip_edges()
	return uit if uit != "" else "Zeiler"


## Server en spelers moeten precies dezelfde versie van het spel hebben, want ze rekenen met dezelfde code.
static func spelversie() -> String:
	var v := FileAccess.get_file_as_string("res://version.txt") if FileAccess.file_exists("res://version.txt") else ""
	var d := v.strip_edges().split(" ", false)
	return d[1] if d.size() >= 2 else "ontwikkel"


# ---------------------------------------------------------------- adressen

## "192.168.1.5", "192.168.1.5:48780" of "server.voorbeeld.nl" -> [adres, poort]; leeg adres = ongeldig.
static func lees_adres(t: String) -> Array:
	t = t.strip_edges()
	var poort := POORT
	if t.count(":") == 1:
		var d := t.split(":")
		t = d[0]
		poort = int(d[1]) if d[1].is_valid_int() else 0
	if poort < 1 or poort > 65535 or t == "" or " " in t:
		return ["", 0]
	return [t, poort]


## Adressen van deze computer op het eigen netwerk (om aan anderen door te geven).
static func eigen_adressen() -> Array[String]:
	var uit: Array[String] = []
	for a in IP.get_local_addresses():
		var d := a.split(".")
		if d.size() != 4:
			continue
		if a.begins_with("192.168.") or a.begins_with("10.") or (d[0] == "172" and int(d[1]) >= 16 and int(d[1]) <= 31):
			uit.append(a)
	uit.sort_custom(func(p: String, q: String) -> bool: return p.begins_with("192.168.") and not q.begins_with("192.168."))
	return uit


## Adres van deze computer in Tailscale (100.64.0.0 t/m 100.127.255.255), of "" als Tailscale uit staat.
## Ook op de naam van de netwerkkaart letten: sommige mobiele netwerken gebruiken dezelfde reeks.
static func tailscale_adres(kaarten: Array = IP.get_local_interfaces()) -> String:
	for k: Dictionary in kaarten:
		var naam := (str(k.get("name", "")) + " " + str(k.get("friendly", ""))).to_lower()
		if not ("tailscale" in naam or "utun" in naam):   # utun = zo heet hij op een Mac
			continue
		for a: String in k.get("addresses", []):
			var d := a.split(".")
			if d.size() == 4 and d[0] == "100" and int(d[1]) >= 64 and int(d[1]) <= 127:
				return a
	return ""
