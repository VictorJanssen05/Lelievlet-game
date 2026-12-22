class_name VletDek
extends RefCounted
## Staan en lopen op afgemeerde lelievletten en -schouwen: onze eigen vloot (VlootHaven), je eigen boot en de blauwe vletten van
## Stella Maris. Je stapt van de steiger op het achterdek, over de doften en de vlonders naar het voordek; de mast houdt
## je tegen en je deint met de boot mee. Zelfde functies als ThorMode, aangeroepen door Walker. Enter blijft instappen.
## De hoogtes komen uit data/vlet_dek.json en data/schouw_dek.json (tools/maak_vlet_dek.gd meet ze aan het 3D-model).

const CEL := 0.05
const X0 := -2.95                  # boot-lokaal: +x = boeg, +z = stuurboord
const Z0 := -1.0
const NX := 121
const NZ := 41
const LEEG := -99                  # cm: hier is geen boot
const STAP := 0.55                 # m, zo hoog stap je op
const MAST_R := 0.22               # m, mast plus je lijf
const BEREIK := 3.2

static var _h := {}               # soort boot -> hoogtes

var main: Node
var aan_boord := {}                # {"i": index in boten(), "lok": plek in de boot, "yaw"} of leeg


func setup(m: Node) -> void:
	main = m


## Hoogte (m, boot-lokaal) van dek, doft of vlonder op (x, z); NAN = overboord.
static func hoogte(x: float, z: float, soort := BootType.VLET) -> float:
	if not _h.has(soort):
		_h[soort] = PackedInt32Array(JSON.parse_string(FileAccess.get_file_as_string(BootType.van(soort)["dek"]))["h"])
	var hs: PackedInt32Array = _h[soort]
	var ix := roundi((x - X0) / CEL)
	var iz := roundi((z - Z0) / CEL)
	if ix < 0 or iz < 0 or ix >= NX or iz >= NZ or hs[ix * NZ + iz] == LEEG:
		return NAN
	return hs[ix * NZ + iz] * 0.01


## Soort van een getekende boot (BoatBuilder zet het erop).
static func soort_van(g: Node3D) -> String:
	return g.get_meta("soort", BootType.VLET)


## Alle vletten waar je nu op kunt staan. De eerste is je eigen boot (null op de kar of in de loods), daarna op vaste
## volgorde de rest.
func boten() -> Array:
	var h: HellingMode = main.helling
	var uit: Array = [null if h != null and (h.droog or h.vast) else main.player_boat["group"]]
	if main.haven != null:
		for l: Dictionary in main.haven.liggers:
			uit.append(null if VlootHaven.in_loods(l) else l["group"])
	uit += main.world_builder.moored
	if main.net_spel != null:      # samen zeilen: ook bij een ander aan boord
		for v: Dictionary in main.net_spel.vloot.values():
			uit.append(v["groep"] if (v["groep"] as Node3D).visible and not bool(v.get("droog", false)) else null)
	return uit


func _boot_bij(x: float, z: float) -> int:
	var b := boten()
	for i in b.size():
		if b[i] == null:
			continue
		var o: Vector3 = (b[i] as Node3D).position
		if Vector2(x - o.x, z - o.z).length_squared() < BEREIK * BEREIK:
			var l := _lokaal(b[i], Vector3(x, o.y, z))
			if not is_nan(hoogte(l.x, l.z, soort_van(b[i]))):
				return i
	return -1


static func _lokaal(g: Node3D, p: Vector3) -> Vector3:
	return g.transform.affine_inverse() * p


## Vloer van een vlet op wereldplek (x, z) voor iemand met zijn voeten op hoogte y, of NAN.
func dek_op(x: float, z: float, y: float, zwemt: bool) -> float:
	if zwemt:
		return NAN
	var i := _boot_bij(x, z)
	if i < 0:
		return NAN
	var g: Node3D = boten()[i]
	var l := _lokaal(g, Vector3(x, y, z))
	var h := (g.transform * Vector3(l.x, hoogte(l.x, l.z, soort_van(g)), l.z)).y
	return h if h <= y + STAP else NAN


## Mag je van p naar (x, z) lopen? Niet door de mast, en niet van onderaf door de romp.
func mag(p: Vector3, x: float, z: float, zwemt: bool) -> bool:
	if zwemt:
		return true
	var i := _boot_bij(x, z)
	if i < 0:
		return true
	var g: Node3D = boten()[i]
	var l := _lokaal(g, Vector3(x, p.y, z))
	if is_nan(dek_op(x, z, p.y, false)):
		return false
	var van := _lokaal(g, p)
	var mast: Vector2 = BootType.van(soort_van(g))["mast"]
	var af := Vector2(l.x, l.z).distance_to(mast)
	return af > MAST_R or af > Vector2(van.x, van.z).distance_to(mast)


## Tegen de mast: schuif erlangs, in de richtingen van de boot.
func schuif(p: Vector3, x: float, z: float, zwemt: bool) -> Vector2:
	var i := _boot_bij(x, z)
	if i >= 0:
		var g: Node3D = boten()[i]
		var van := _lokaal(g, p)
		var naar := _lokaal(g, Vector3(x, p.y, z))
		for q: Vector3 in [Vector3(naar.x, van.y, van.z), Vector3(van.x, van.y, naar.z)]:
			var w := g.transform * q
			if mag(p, w.x, w.z, zwemt):
				return Vector2(w.x, w.z)
	return Vector2(p.x, p.z)


## Vóór het lopen: neem de zeiler mee met de boot.
func draag(w: Walker) -> void:
	if aan_boord.is_empty():
		return
	var b := boten()
	var i: int = aan_boord["i"]
	var g: Node3D = b[i] if i < b.size() else null
	if g == null or w.swim or (g.transform * (aan_boord["lok"] as Vector3)).distance_to(w.p) > 1.0:
		aan_boord = {}      # weggehaald: van boot gewisseld of terug naar de steiger
		return
	w.p = g.transform * (aan_boord["lok"] as Vector3)
	w.hdg -= angle_difference(aan_boord["yaw"], g.rotation.y)


## Na het lopen: onthoud waar hij in de boot staat.
func onthoud(w: Walker) -> void:
	aan_boord = {}
	if w.swim or not w.on_foot:
		return
	var i := _boot_bij(w.p.x, w.p.z)
	if i < 0:
		return
	var g: Node3D = boten()[i]
	var l := _lokaal(g, w.p)
	var los := l.y - hoogte(l.x, l.z, soort_van(g))
	if los > -0.1 and los < 1.0:
		aan_boord = {"i": i, "lok": l, "yaw": g.rotation.y}
