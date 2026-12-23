class_name HellingKar
extends Node3D
## De botenkar van de helling (naar de foto's van de groep): groen stalen frame met houten balken waar de vlet op rust,
## vier luchtbanden met rode velgen en vooraan het sleepoog. De vier paaltjes steken boven water uit, zodat je
## bij het aanvaren ziet waar de kar staat. Staat in de assen van MaasgroepBuilder.root (X = d, Z = a).

const D_ONDER := -2.0         # midden van de kar als hij klaarstaat onder water
const D_BOVEN := -16.9        # en op de kant, met de boeg net voor de vlaggenmast
const AS := 1.2               # m van het midden tot de voorste en achterste dwarsbalk
const HOOG := 0.62            # bovenkant van de balken boven het beton
const WIEL_R := 0.27
const OOG := Vector3(-1.36, 0.50, 0.0)

var d := D_ONDER
var _wielen: Array[Node3D] = []


## Hoogte van het beton onder de voorste (landkant) en achterste as, met het midden van de kar op d.
static func assen(op: float) -> Vector2:
	return Vector2(MaasgroepSite.slip_h(op - AS), MaasgroepSite.slip_h(op + AS))


func bouw(tm: TerreinMaterialen) -> void:
	name = "HellingKar"
	var groen := TerreinMaterialen.std(Color(0.07, 0.22, 0.16), 0.6, 0.3)
	var hout := tm.hout(Color(0.36, 0.25, 0.16), {"ruw": 0.9, "nerf": 1.6, "slijt": 0.4, "vuil_onder": 0.0})
	var geel := TerreinMaterialen.std(Color(0.85, 0.62, 0.05), 0.5, 0.4)
	var b := TerreinBouwer.new()
	b.facet = {hout: 0.008}
	var s := MaasgroepSite.SLIP_SPOOR
	for k in [-1.0, 1.0]:
		# dwarsbalken: hoekprofiel met een zware houten balk erop
		b.doos(AS * k - 0.06, AS * k + 0.06, HOOG - 0.17, HOOG - 0.09, -1.02, 1.02, groen)
		b.doos(AS * k - 0.055, AS * k + 0.055, HOOG - 0.09, HOOG, -0.95, 0.95, hout)
		# langsliggers met een balk voor de kimmen
		b.doos(-AS, AS, HOOG - 0.18, HOOG - 0.11, 0.58 * k - 0.04, 0.58 * k + 0.04, groen)
		b.doos(-AS + 0.12, AS - 0.12, HOOG - 0.11, HOOG + 0.11, 0.58 * k - 0.05, 0.58 * k + 0.05, hout)
		for j in [-1.0, 1.0]:
			# schoren in de hoeken en de wielvorken
			b.balk(Vector3(AS * j, HOOG - 0.14, 0.12 * k), Vector3((AS - 0.5) * j, HOOG - 0.14, 0.56 * k), 0.05, 0.05, groen)
			for r in [-0.1, 0.1]:
				b.doos(AS * j - 0.05, AS * j + 0.05, WIEL_R - 0.05, HOOG - 0.15, s * k + r - 0.012, s * k + r + 0.012, groen)
			# geleidepaaltjes
			b.buis(Vector3(AS * j, HOOG - 0.12, 1.06 * k), Vector3(AS * j, HOOG + 1.05, 1.06 * k), 0.025, 0.025, groen)
			b.buis(Vector3(AS * j, HOOG + 0.85, 1.06 * k), Vector3(AS * j, HOOG + 1.06, 1.06 * k), 0.034, 0.034, geel)
		b.buis(Vector3(AS * k, WIEL_R, -s - 0.12), Vector3(AS * k, WIEL_R, s + 0.12), 0.018, 0.018, groen)
	b.buis(Vector3(-AS - 0.05, OOG.y, 0), OOG, 0.03, 0.03, geel)
	b.klaar(self)
	var rood := TerreinMaterialen.std(Color(0.62, 0.05, 0.05), 0.5)
	for j in [-1.0, 1.0]:
		for k in [-1.0, 1.0]:
			var w := Node3D.new()
			w.position = Vector3(AS * j, WIEL_R, s * k)
			add_child(w)
			var wb := TerreinBouwer.new()
			wb.buis(Vector3(0, 0, -0.065), Vector3(0, 0, 0.065), WIEL_R, WIEL_R, tm.m.rubber, 24)
			wb.buis(Vector3(0, 0, 0.065), Vector3(0, 0, -0.065), WIEL_R, WIEL_R, tm.m.rubber, 24)
			for z in [-1.0, 1.0]:
				wb.buis(Vector3(0, 0, 0.05 * z), Vector3(0, 0, 0.072 * z), 0.14, 0.13, rood, 16)
				for i in 5:
					var h := TAU * i / 5.0
					var p := Vector3(cos(h), sin(h), 0) * 0.08
					wb.buis(p + Vector3(0, 0, 0.07 * z), p + Vector3(0, 0, 0.082 * z), 0.012, 0.012, tm.m.staal, 6)
			wb.klaar(w)
			_wielen.append(w)


## Zet de kar met zijn midden op afstand op (d); de wielen rollen mee.
func zet(op: float) -> void:
	var h := assen(op)
	for w in _wielen:
		w.rotate_z(-(op - d) / WIEL_R)
	d = op
	position = Vector3(d, (h.x + h.y) * 0.5, MaasgroepSite.SLIP_A)
	rotation = Vector3(0.0, 0.0, atan2(h.y - h.x, 2.0 * AS))


## Los van de rails, op de vlakke tegels: midden op (a, d), gedraaid over hoek (0 = zoals op de rails).
func zet_vrij(a: float, op: float, hoek: float, gereden: float) -> void:
	for w in _wielen:
		w.rotate_z(gereden / WIEL_R)
	d = op
	position = Vector3(op, MaasgroepSite.QUAY_H, a)
	rotation = Vector3(0.0, hoek, 0.0)


## Voorkant (de kant van het sleepoog) bij deze hoek, als (a, d).
static func voorkant(hoek: float) -> Vector2:
	return Vector2(sin(hoek), -cos(hoek))
