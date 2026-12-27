extends "haven.gd"
# De twee lampen van de seinen bij de sluizen: Bron/sluis_lamp_groen.glb en sluis_lamp_rood.glb.
# Al het andere van de sluizen komt niet meer uit Godot maar uit gereedschap/sluis/maak_sluis.py.

func sluis(_klein) -> void:
	var bol := SphereMesh.new()
	bol.radius = 0.16
	bol.height = 0.32
	bol.radial_segments = 24
	bol.rings = 12
	for licht: Array in [["groen", Color(0.05, 0.9, 0.25)], ["rood", Color(0.95, 0.06, 0.03)]]:
		var b := Bak.new()
		var m := vlak("lamp_" + licht[0], licht[1], 0.4)
		m.emission_enabled = true
		m.emission = licht[1].srgb_to_linear().srgb_to_linear()      # Godot schrijft deze kleur twee keer te licht weg: zonder dit is rood bijna roze
		m.emission_energy_multiplier = 1.0
		erbij(b, m, bol.get_mesh_arrays(), Transform3D.IDENTITY, PackedVector2Array())
		bewaar(b, "sluis_lamp_" + licht[0])
