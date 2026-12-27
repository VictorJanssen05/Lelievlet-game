extends "basis.gd"
# Waar je kunt lopen: loopkaart.bin met de hoogte van de grond om de 2 m, en vakjes van 25 cm bij de steigers en het
# terrein van Maasgroep 18 met de hoogte van het dek en waar een muur staat. Gelezen door zeilkern/wal/loopkaart.cpp.

const N := 1201                    # grond: elke 2 m van -1200 tot 1200
const VAK := 0.25
const TEGEL := 64                  # vakjes per tegel van 16 m
const NIETS := -32768              # hier ligt geen dek: kijk naar de grond
const KADEWATER := -1400           # mm, diep water voor de kade

func lopen() -> void:
	var site: MaasgroepSite = v._shore.site
	var lake = v.lake
	var bin := StreamPeerBuffer.new()
	var strand := PackedByteArray()      # bij een strandje kun je pootjebaden, anders zak je meteen in het water
	strand.resize(N * N)
	for j in N:
		for i in N:
			if lake.lu_at(i * 2.0 - 1200.0, j * 2.0 - 1200.0) != 5: continue
			for q in range(maxi(0, j - 4), mini(N, j + 5)):
				for p in range(maxi(0, i - 4), mini(N, i + 5)):
					if (p - i) * (p - i) + (q - j) * (q - j) <= 16: strand[q * N + p] = 1
	for j in N:
		for i in N:
			var h := roundi(clampf(OmgevingData.hoogte(clampf(i * 2.0 - 1200.0, -1199.99, 1199.99), clampf(j * 2.0 - 1200.0, -1199.99, 1199.99)), -30.0, 30.0) * 1000.0)
			bin.put_16((h & ~1) | strand[j * N + i])      # het laagste bit zegt of er een strandje bij is
	var wil := {}
	var erbij_ := func(a: Vector2, b: Vector2, r: float) -> void:
		var o := Vector2(minf(a.x, b.x) - r, minf(a.y, b.y) - r)
		var e := Vector2(maxf(a.x, b.x) + r, maxf(a.y, b.y) + r)
		for y in range(floori(o.y / 16.0), floori(e.y / 16.0) + 1):
			for x in range(floori(o.x / 16.0), floori(e.x / 16.0) + 1): wil[Vector2i(x, y)] = true
	for vak in site.havens._dek.values():
		for s in vak: erbij_.call(s["a"], s["b"], s["r"])
	for j: Array in site.jetties: erbij_.call(site.to_world(j[0], j[1]), site.to_world(j[2], j[3]), float(j[4]))
	if site is HarderhavenSite:
		for p: Dictionary in site.panden: erbij_.call(p["r"].position, p["r"].end, 1.0)
		for w: Array in site.lijnen: erbij_.call(w[0], w[1], float(w[2]) + 0.5)
	else: for a in range(int(site.A0) - 3, int(site.A1) + 4, 4):
		for d in range(int(site.D0) - 3, 16, 4): erbij_.call(site.to_world(a, d), site.to_world(a, d), 3.0)
	var tegels := []
	for t: Vector2i in wil:
		var b := StreamPeerBuffer.new()
		var iets := false
		for j in TEGEL:
			for i in TEGEL:
				var x := t.x * 16.0 + (i + 0.5) * VAK
				var z := t.y * 16.0 + (j + 0.5) * VAK
				var h := site.deck_h(x, z)
				var mm := NIETS
				if not is_nan(h): mm = roundi(h * 1000.0)
				elif site.near_inlet(x, z, 0.0): mm = roundi(site.slip_h(site.to_local(x, z).y) * 1000.0)
				elif site.voor_kade(x, z): mm = KADEWATER
				var muur := 1 if site.blocked(x, z) else 0
				if mm != NIETS or muur == 1: iets = true
				b.put_16((mm & ~1) | muur)
		if iets: tegels.append([t, b.data_array])
	bin.put_32(tegels.size())
	for q in tegels:
		bin.put_16(q[0].x)
		bin.put_16(q[0].y)
		bin.put_data(q[1])
	var f := FileAccess.open(UIT + "loopkaart.bin", FileAccess.WRITE)
	f.store_buffer(bin.data_array)
	f.close()
	var pb: Dictionary = site.player_berth
	print("loopkaart: ", tegels.size(), " tegels van ", wil.size(), ", ", bin.data_array.size(), " bytes, ligplaats ", site.to_world(pb["a"], pb["d"]))
	_boten(site)
	if v.lake.kaart == Kaart.PLAS: _ijk(site)

## Een zesde getal bij de obstakels van haven.gd: 1 = een boot, daar zwem je omheen; onder een steiger door kan wel.
func _boten(site: MaasgroepSite) -> void:
	var boot := {}
	var vormen: Array = site.obstacles(true)
	for vak in site.havens._botsing.values(): vormen.append_array(vak)
	for c in vormen:
		if c.has("boot"): boot[_sleutel([c["a"].x, c["a"].y, c["b"].x, c["b"].y])] = true
	var n := 0
	for q: Array in data["obstakels"]:
		q.resize(5)
		q.append(1 if boot.has(_sleutel(q)) else 0)
		n += q[5]
	print("boten ", n, " van ", data["obstakels"].size(), " obstakels, verwacht ", boot.size())

func _sleutel(q: Array) -> String:
	return ",".join(q.slice(0, 4).map(func(w): return "%.3f" % snappedf(w, 0.001)))

## Vierduizend willekeurige plekken met het antwoord van Godot, voor zeilkern/wal/test_wal.cpp.
func _ijk(site: MaasgroepSite) -> void:
	var w := Walker.new()
	w.site = site
	w.main = Hoofd.new()
	w.main.lake = v.lake
	w.main.env = v.env
	var rij := []
	var r := RandomNumberGenerator.new()
	r.seed = 95
	for i in 4000:
		var l := Vector2(r.randf_range(-60.0, 70.0), r.randf_range(-70.0, 60.0)) if i < 3000 else Vector2(r.randf_range(-900.0, 900.0), r.randf_range(-900.0, 900.0))
		var q: Vector2 = site.to_world(l.x, l.y) if i < 3000 else l
		var s := w.wal_op(q.x, q.y)
		rij.append([snappedf(q.x, 1e-3), snappedf(q.y, 1e-3), snappedf(s["h"], 1e-3), 1 if s["water"] else 0, 1 if site.blocked(q.x, q.y) else 0])
	w.main.free()
	w.free()
	var f := FileAccess.open("res://unreal/zeilkern/wal/plekken.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"plekken": rij}))
	f.close()

class Hoofd extends Node:
	var lake
	var env
