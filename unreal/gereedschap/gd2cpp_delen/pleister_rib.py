"""De RIB: golven van andere boten, sluizen en de druk voor zijn eigen golven gaan niet mee."""
import re


def rib(s, pleister, zonder):
    s = zonder(s, "# Per langssectie de eerste momenten", "var speed := 0.0")
    s = zonder(s, "	# Filter de pulserende puntlasten", "	wet_frac = float(wet)")
    s = zonder(s, "		# Reactie op het water, inclusief", "		# wrijving langs de bodem")
    s = s[:s.index("## Drukmiddelpunt per sectie")]
    s, n = re.subn(r" \+ \(golf\.hoogte\([^()]*\) if golf != null else 0\.0\)", "", s)
    if n != 3:
        raise SystemExit("rib_physics.gd: golven van andere boten staan er %d keer in plaats van 3" % n)
    for i, as_ in enumerate("xyz"):
        s = re.sub(r"\bbasis\.%s\b" % as_, "basis.kolom(%d)" % i, s)
    return pleister(s, [
        ("Basis.from_scale(", "basis_schaal(", 1),
        ("	var last := PackedVector4Array()\n	last.resize(SECTIES)\n", "", 1), ("	_druk.resize(nx)\n", "", 1), ("	_druk.fill(Vector4.ZERO)\n", "", 1),
        ("	var sluis := lake != null and lake.route != null and pos.x < Vaarroute.BRUG_OOST      # zie BoatPhysics.step\n	if sluis:\n		pos.y -= lake.peil(pos.x, pos.z, env.sim_time)\n", "", 1),
        ("	if sluis:\n		pos.y += lake.peil(pos.x, pos.z, env.sim_time + dt)\n", "", 1),
        ("func get_transform() -> Transform3D:\n	return Transform3D(basis, pos)\n\n\n", "", 1),
        ("var cp := BoatPhysics.", "var cp: Array = BoatPhysics.", 1),
        ("var dv: Vector2 = cp[0] - cp[1]", "var dv: Vector2 = (cp[0] as Vector2) - (cp[1] as Vector2)", 1),
        ("Vector3(cp[0].x - pos.x, 0.0, cp[0].y - pos.z)", "Vector3((cp[0] as Vector2).x - pos.x, 0.0, (cp[0] as Vector2).y - pos.z)", 1),
    ], "rib_physics.gd")
