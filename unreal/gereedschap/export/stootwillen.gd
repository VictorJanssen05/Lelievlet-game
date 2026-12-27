extends "onderdeel.gd"
# De vier stootwillen van de vlet, buitenboord en binnenboord: twee modellen in de assen van de boot.

func stootwillen(pal) -> void:
	var grp: Node3D = v.boat.group
	for buiten: bool in [true, false]:
		Stootwillen.zet(grp, buiten)
		var b := Bak.new()
		for n: MeshInstance3D in grp.get_node("vhull_stootwillen").find_children("*", "MeshInstance3D", true, false): erin(b, n, grp.global_transform.affine_inverse(), pal)
		bewaar(b, "vlet_stoot_" + ("buiten" if buiten else "binnen"))
	grp.get_node("vhull_stootwillen").free()
