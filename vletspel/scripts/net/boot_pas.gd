class_name BootPas
extends RefCounted
## Het bewijs van een persoonlijke vlet op de lijn: wie, welke naam, nummer en kleur, en alle schade, klein ingepakt.
## Een vlet vol schade is ongeveer 1,5 kB. Alles wat binnenkomt gaat door SchadeSysteem.keur, want iedereen kan alles sturen.

const ZONES := ["rood", "geel", "beige"]
const SOORTEN := ["schram", "kras", "schuur"]
const PLEK_BYTES := 28
const DEUK_BYTES := 25


## Plekken en deuken: [aantal plekken u8][plekken][aantal deuken u8][deuken]
static func pak_schade(plekken: Array, deuken: Array) -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(2 + plekken.size() * PLEK_BYTES + deuken.size() * DEUK_BYTES)
	b.encode_u8(0, plekken.size())
	var o := 1
	for p: Dictionary in plekken:
		_kop(b, o, p)
		b.encode_u8(o + 23, ZONES.find(p["zone"]))
		b.encode_u8(o + 24, SOORTEN.find(p["soort"]) | int(bool(p["gaaf"])) << 4)
		b.encode_u8(o + 25, int(p["stap"]))
		b.encode_u8(o + 26, roundi(float(p["ernst"]) * 100.0))
		b.encode_s8(o + 27, roundi(clampf(float(p["hoek"]) * 78.0, -127.0, 127.0)))
		o += PLEK_BYTES
	b.encode_u8(o, deuken.size())
	o += 1
	for d: Dictionary in deuken:
		_kop(b, o, d)
		b.encode_u16(o + 23, roundi(float(d["diep"]) * 1e5))
		o += DEUK_BYTES
	return b


static func _kop(b: PackedByteArray, o: int, p: Dictionary) -> void:
	b.encode_u16(o, int(p["id"]) & 0xFFFF)
	for i in 3:
		b.encode_s16(o + 2 + i * 2, roundi(float(p["p"][i]) * 1000.0))
		b.encode_s16(o + 8 + i * 2, roundi(float(p["n"][i]) * 1000.0))
	b.encode_u8(o + 14, roundi(float(p["r"]) * 500.0))
	b.encode_u32(o + 15, int(p["zaad"]))
	b.encode_u32(o + 19, int(p["tijd"]))


## -> {"plekken", "deuken"}, gekeurd. Klopt de lengte niet, dan leeg.
static func lees_schade(b: Variant) -> Dictionary:
	var uit := {"plekken": [], "deuken": []}
	if not b is PackedByteArray or b.size() < 2:
		return uit
	var n: int = b.decode_u8(0)
	var na := 1 + n * PLEK_BYTES
	if b.size() <= na or b.size() != na + 1 + b.decode_u8(na) * DEUK_BYTES:
		return uit
	for i in n:
		var o := 1 + i * PLEK_BYTES
		var s: int = b.decode_u8(o + 24)
		uit["plekken"].append(_lees_kop(b, o).merged({"zone": ZONES[mini(b.decode_u8(o + 23), 2)], "soort": SOORTEN[mini(s & 15, 2)], "gaaf": s >> 4 == 1,
			"stap": b.decode_u8(o + 25), "ernst": b.decode_u8(o + 26) / 100.0, "hoek": b.decode_s8(o + 27) / 78.0}))
	for i: int in b.decode_u8(na):
		var o := na + 1 + i * DEUK_BYTES
		uit["deuken"].append(_lees_kop(b, o).merged({"diep": b.decode_u16(o + 23) / 1e5}))
	return SchadeSysteem.keur(uit)


static func _lees_kop(b: PackedByteArray, o: int) -> Dictionary:
	var p := []
	var n := []
	for i in 3:
		p.append(b.decode_s16(o + 2 + i * 2) / 1000.0)
		n.append(b.decode_s16(o + 8 + i * 2) / 1000.0)
	return {"id": b.decode_u16(o), "p": p, "n": n, "r": b.decode_u8(o + 14) / 500.0, "zaad": b.decode_u32(o + 15), "tijd": b.decode_u32(o + 19)}


## Van SpelerProfiel.pas() naar de lijn.
static func pak(p: Dictionary) -> Dictionary:
	if p.is_empty():
		return {}
	var uit := p.duplicate()
	uit.erase("plekken")
	uit.erase("deuken")
	uit.erase("plek")
	uit["versie"] = int(p["versie"])
	uit["schade"] = pak_schade(p["plekken"], p["deuken"])
	return uit


## Wat een speler opstuurt, zonder onzin. {} = dit is geen bruikbare pas. De naam wordt hier nog niet beoordeeld.
static func lees(d: Variant) -> Dictionary:
	if not d is Dictionary or not _sleutel(d.get("id"), 32) or not _sleutel(d.get("geheim"), 64) or not d.get("naam") is String or not d.get("versie") is int \
			or not NaamFilter.nummer_mag(d.get("nummer")) or not d.get("beslag") is String or not d["beslag"] in SpelerProfiel.KLEUREN:
		return {}
	var vuil: Variant = d.get("vuil", 0.0)
	var uit := {"id": d["id"], "geheim": (d["geheim"] as String).sha256_text(), "naam": (d["naam"] as String).left(NaamFilter.MAX + 1), "nummer": d["nummer"], "beslag": d["beslag"],
		"versie": clampi(d["versie"], 1, 1 << 40), "vuil": clampf(vuil, 0.0, 1.0) if vuil is float and is_finite(vuil) else 0.0}
	uit.merge(lees_schade(d.get("schade")))
	return uit


static func _sleutel(s: Variant, lang: int) -> bool:
	return s is String and s.length() == lang and s.is_valid_hex_number()


## Verwerk een wijziging (alleen de plekken en deuken die nieuw of erger zijn) in de lijsten van staat.
static func voeg(staat: Dictionary, bij: Dictionary) -> void:
	for lijst: String in ["plekken", "deuken"]:
		for x: Dictionary in bij[lijst]:
			var k := (staat[lijst] as Array).find_custom(func(q: Dictionary) -> bool: return int(q["id"]) == int(x["id"]))
			if k >= 0:
				staat[lijst][k] = x
			else:
				staat[lijst].append(x)
