class_name Buitenboordmotor
extends RefCounted
## Zwarte buitenboordmotor van de RIB: "Game-ready-outboard-motor" van Dakta.Grower.Nzl
## (Sketchfab, CC BY 4.0, zie assets/rib/LICENTIE.md), door ons in bewegende delen verdeeld:
##   * de klem en de klemschroeven zitten vast aan de boot
##   * de rest hangt onder `tilt` (sturen en trimmen), met daarin de schroef en de helmstok
## De staart is verlengd, zodat de schroef net zo diep zit als waar de fysica rekent (RibPhysics.SCHROEF).
## Assen (boot-lokaal): +X = boeg, +Y = omhoog, +Z = stuurboord.

const SCENE := preload("res://assets/rib/buitenboordmotor.glb")
const SCHAAL := 1.1
const LANGER := 0.2086           # m (in het model): zoveel zakt de staart; schroef op RibPhysics.SCHROEF.y
const HAAK := Vector3(0.0885, 0.637, 0.0)     # in het model: hier ligt de spiegel in de klem
const ZWENKAS := Vector3(0.039, 0.637, 0.0)   # hart van de stuurbuis
const HELMSTOK := Vector3(0.2111, 0.7215, 0.0)
const GREEP := Vector3(0.075, 0.31, 0.0)      # midden van het draaigas, vanaf het scharnier

var pivot: Node3D
var tilt: Node3D
var prop: Node3D
var tiller_grip: Node3D


## Hangt de motor aan `boot`; `spiegel` = bovenkant van de achterkant van de spiegel.
func build(boot: Node3D, spiegel: Vector3) -> void:
	var delen := SCENE.instantiate()
	var naar_boot := Transform3D(Basis.from_scale(Vector3.ONE * SCHAAL), spiegel - HAAK * SCHAAL)
	var vast := Node3D.new()
	vast.name = "Klem"
	vast.transform = naar_boot
	boot.add_child(vast)
	pivot = Node3D.new()
	pivot.name = "Motor"
	pivot.position = naar_boot * ZWENKAS
	boot.add_child(pivot)
	tilt = Node3D.new()
	pivot.add_child(tilt)
	var los := Node3D.new()
	los.scale = Vector3.ONE * SCHAAL
	los.position = -ZWENKAS * SCHAAL
	tilt.add_child(los)
	# helmstok omlaag geklapt en iets naar bakboord, waar de bestuurder zit
	var stok := Node3D.new()
	stok.name = "Helmstok"
	stok.position = HELMSTOK
	stok.basis = Basis(Vector3.UP, 0.42) * Basis(Vector3.BACK, -1.22)
	los.add_child(stok)
	tiller_grip = Node3D.new()
	tiller_grip.position = GREEP
	stok.add_child(tiller_grip)

	for d in delen.get_children():
		var deel := d as Node3D
		delen.remove_child(deel)
		deel.owner = null
		match String(deel.name):
			"part_13":
				vast.add_child(deel)
			"part_14", "part_15":
				deel.position.x += 0.0245     # schroeven aangedraaid tegen onze spiegel
				vast.add_child(deel)
			"part_17", "part_18":
				deel.position -= HELMSTOK
				stok.add_child(deel)
			"part_3":
				deel.position.y -= LANGER
				los.add_child(deel)
				prop = deel
			"part_1", "part_2":
				deel.position.y -= LANGER
				los.add_child(deel)
			"part_4":
				var k := (0.19 + LANGER) / 0.19
				deel.scale.y = k
				deel.position.y = 0.49 * (1.0 - k)
				los.add_child(deel)
			_:
				los.add_child(deel)
	delen.free()
