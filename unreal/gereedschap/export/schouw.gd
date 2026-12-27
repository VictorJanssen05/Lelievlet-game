extends "vlet.gd"
# De lelieschouw: twee zijzwaarden, en naam en nummer als letters op het boeisel. De rest gaat zoals bij de vlet.

const EERSTE := 9      # Vloot.BOTEN: Poseidon, Neptunes, Njord; de eerste drie boten na de zes vletten in zeilkern/boten/vloot.h
const AANTAL := 3

func _init() -> void:
	soort = "schouw"
	voor = "schouw_"
	zit = [-0.75, 0.35, -0.25]      # de fokkenmaat midden, dicht bij het leioog
	fok_oog = Vector3(1.1, 0.654, 0.893)      # tuig.fokleioog in data/schouw_physics.json

func scharnieren(P: Dictionary, grp: Node3D) -> Array:
	return [["vaan", P["vane"]["vane"]]] + mast(P, grp) + [["gaffel", P["gaff_mi"]], ["rijglijn", P["rijglijn"]], ["giek", P["boom"]], ["roer", P["rud"]],
		["zwaard", P["zwaarden"][0]], ["zwaard_bb", P["zwaarden"][1]], ["romp", grp]]

## In Godot zijn het Label3D's, die gaan niet mee in een glb: hier dezelfde letters als plat model.
func namen(grp: Node3D, pal) -> void:
	var platen: Dictionary = v.boat.parts["naamplaten"]
	var verf := vlak("letter", ModelData.COL_STRIPE, 0.4)
	for i in AANTAL:
		var b := Bak.new()
		for vak: String in platen:
			for lab: Label3D in platen[vak]:
				var tm := TextMesh.new()
				tm.text = Vloot.BOTEN[EERSTE + i]["naam" if vak == "voor" else "nummer"]
				tm.font_size = lab.font_size
				tm.pixel_size = lab.pixel_size
				tm.depth = 0.0
				var plek := lab.transform * Transform3D(Basis.IDENTITY, Vector3(0.0, lab.offset.y * lab.pixel_size, 0.004))
				erbij(b, verf, tm.get_mesh_arrays(), plek, PackedVector2Array())
		bewaar(b, "schouw_naam_%d" % i)
