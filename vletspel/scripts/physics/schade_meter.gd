class_name SchadeMeter
extends RefCounted
## Luistert mee met de botsberekening van BoatPhysics en maakt daar losse gebeurtenissen van: een klap, of een stuk schuren.
## Verandert niets aan het varen. Gebruikt de echte contactkrachten, dus massa, richting, draaiing en veerkracht zitten er al in:
##   klap   = de arbeid die het contact opneemt terwijl de boot nadert (J), plus de stoot (N s) en de hoogste snelheid
##   schuur = de weg die twee oppervlakken onder druk langs elkaar gaan (m), met de gemiddelde druk (N)
## Eén aanraking geeft één klap, hoe lang de boot er daarna ook tegenaan ligt. Draait op de fysicalijn; haal() mag overal.

const RUST := 0.35                 # s los voordat een volgende aanraking weer een nieuwe klap is
const OPNIEUW := 0.45              # m/s: wie zonder los te komen zo hard terugkomt, botst opnieuw
const STUK := 0.38                 # m schuren per gebeurtenis
const DRUK_MIN := 90.0             # N: lichter langs de steiger glijden schuurt niet
const E_MIN := 6.0                 # J

var stootwillen := false           # hangen ze buitenboord?
var _open := {}                    # obstakel -> lopend contact
var _klaar: Array[Dictionary] = []
var _slot := Mutex.new()
var _t := 0.0


## Eén punt van de romp in contact; deel = 1 / aantal punten dat ditzelfde ding raakt, f_n = de kracht op dit punt.
## l = (x, z) in de boot, n = normaal in de boot (van het obstakel naar de boot toe).
func contact(wie: Variant, mat: String, l: Vector2, n: Vector2, vn: float, vt: float, f_n: float, deel: float, dt: float) -> void:
	var c: Dictionary = _open.get(wie, {})
	if c.is_empty():
		c = {"mat": mat, "e": 0.0, "imp": 0.0, "v": 0.0, "l": Vector2.ZERO, "n": Vector2.ZERO, "w": 0.0, "klaar": false, "weg": 0.0, "druk": 0.0, "sl": Vector2.ZERO, "sn": Vector2.ZERO, "sw": 0.0, "kant": 0.0, "vt": 0.0}
		_open[wie] = c
	c["t"] = _t
	if vn < 0.0 and not c["klaar"]:
		var de := -vn * f_n * dt
		c["e"] += de
		c["imp"] += f_n * dt
		c["v"] = maxf(c["v"], -vn)
		c["l"] += l * de
		c["n"] += n * de
		c["w"] += de
		c["vt"] = vt if absf(vt) > absf(c["vt"]) else c["vt"]
	elif c["klaar"] and -vn > OPNIEUW:
		c["klaar"] = false
		c["e"] = 0.0; c["imp"] = 0.0; c["v"] = 0.0; c["w"] = 0.0; c["vt"] = 0.0
		c["l"] = Vector2.ZERO; c["n"] = Vector2.ZERO
	if f_n > DRUK_MIN * deel and absf(vt) > 0.06:
		var ds := absf(vt) * dt * deel
		c["druk"] += f_n / deel * ds
		c["weg"] += ds
		c["sl"] += l * ds
		c["sn"] += n * ds
		c["sw"] += ds
		c["kant"] += vt * dt * deel
	c["duwt"] = c.get("duwt", 0.0) + vn * f_n


## Na elke rekenstap.
func stap(dt: float) -> void:
	_t += dt
	if _open.is_empty():
		return
	for wie: Variant in _open.keys():
		var c: Dictionary = _open[wie]
		var los: bool = _t - float(c["t"]) > RUST
		if not c["klaar"] and (los or float(c.get("duwt", 0.0)) > 0.0):      # de boot veert terug: de klap is compleet
			c["klaar"] = true
			if c["e"] > E_MIN:
				_meld("klap", c, c["l"] / c["w"], c["n"], {"e": c["e"], "imp": c["imp"], "v": c["v"], "vt": c["vt"]})
		c["duwt"] = 0.0
		if c["weg"] > STUK or los and c["weg"] > STUK * 0.4:
			# een enkele hoek die langs een plank schuift: de kras zit op de boot op die hoek
			_meld("schuur", c, c["sl"] / c["sw"], c["sn"], {"druk": c["druk"] / c["weg"], "weg": c["weg"], "vt": c["kant"]})
			c["weg"] = 0.0; c["druk"] = 0.0; c["sw"] = 0.0; c["kant"] = 0.0
			c["sl"] = Vector2.ZERO; c["sn"] = Vector2.ZERO
		if los:
			_open.erase(wie)


## De wal: de boot loopt op de grond. e = bewegingsenergie richting de kant.
func wal(vooruit: bool, zij: float, v: float, massa: float) -> void:
	if v > 0.05:
		_meld("klap", {"mat": "grond"}, Vector2(2.1 if vooruit else -2.2, 0.4 * signf(zij)), Vector2(-1.0 if vooruit else 1.0, 0.0), {"e": 0.5 * massa * v * v, "imp": massa * v, "v": v, "vt": 0.0, "wal": true})


func _meld(soort: String, c: Dictionary, l: Vector2, n: Vector2, rest: Dictionary) -> void:
	var nn := -n.normalized()
	rest.merge({"soort": soort, "mat": c["mat"], "x": l.x, "z": l.y, "nx": nn.x, "nz": nn.y, "stoot": stootwillen})
	_slot.lock()
	if _klaar.size() < 32:
		_klaar.append(rest)
	_slot.unlock()


func bezig() -> bool:
	return not _open.is_empty()


## Alle gebeurtenissen sinds de vorige keer.
func haal() -> Array[Dictionary]:
	if _klaar.is_empty():
		return []
	_slot.lock()
	var uit := _klaar
	_klaar = []
	_slot.unlock()
	return uit


func wis() -> void:
	_open.clear()
	haal()
