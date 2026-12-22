class_name SchipBotsing
extends RefCounted
## Botsen van een motorschip (Avontuur, Thor) met kade, steigers, boten en de wal: veer + demping + wrijving op
## punten langs de romp. Alles in bootassen: x = vooruit, y = stuurboord.


## Punten langs de rand van een romp met lengte `len`, breedte `br` en afgeronde kop en kont over `rond` meter.
static func omtrek(len_: float, br: float, rond_voor: float, rond_achter: float, x_mid := 0.0) -> Array:
	var out := []
	for k in 13:
		var x := lerpf(-len_ * 0.5, len_ * 0.5, k / 12.0)
		var ro := rond_voor if x > 0.0 else rond_achter
		var f := 1.0
		if ro > 0.0 and absf(x) > len_ * 0.5 - ro:
			f = sqrt(maxf(1.0 - pow((absf(x) - (len_ * 0.5 - ro)) / ro, 2.0), 0.0))
		out.append(Vector2(x + x_mid, br * 0.5 * f))
		out.append(Vector2(x + x_mid, -br * 0.5 * f))
	return out


## -> {x, y, n: kracht en moment, raak: bool, klap: m/s}. `v` = (u, v, r); r positief = naar stuurboord draaien.
static func krachten(pos: Vector3, f3: Vector3, s3: Vector3, v: Vector3, pts: Array, obstakels: Array, lake: LakeData, stijf: float, demp: float) -> Dictionary:
	var uit := {"x": 0.0, "y": 0.0, "n": 0.0, "raak": false, "klap": 0.0}
	for p: Vector2 in pts:
		var wp := Vector2(pos.x, pos.z) + Vector2(f3.x, f3.z) * p.x + Vector2(s3.x, s3.z) * p.y
		var push := Vector2.ZERO
		var depth := 0.0
		var ander := Vector2.ZERO          # snelheid van waar je tegenaan komt
		for ob: Dictionary in obstakels:
			var a: Vector2 = ob["a"]
			var ab: Vector2 = ob["b"] - a
			var tt := clampf((wp - a).dot(ab) / maxf(ab.length_squared(), 1e-6), 0.0, 1.0)
			var dv := wp - (a + ab * tt)
			var dd := dv.length()
			var rr := float(ob["r"])
			if dd < rr and dd > 1e-5 and rr - dd > depth:
				depth = rr - dd
				push = dv / dd
				ander = ob.get("v", Vector2.ZERO)
		if lake != null:
			var sdf := lake.land_sdf(wp.x, wp.y)
			if sdf > -0.6 and sdf + 0.6 > depth:
				depth = sdf + 0.6
				var gr := lake.land_grad(wp.x, wp.y)
				ander = Vector2.ZERO
				push = -gr.normalized() if gr.length() > 1e-5 else Vector2.ZERO
		if depth <= 0.0 or push == Vector2.ZERO:
			continue
		uit["raak"] = true
		# snelheid van dit punt (bootassen) langs de normaal
		var pvx := v.x - v.z * p.y - (ander.x * f3.x + ander.y * f3.z)
		var pvy := v.y + v.z * p.x - (ander.x * s3.x + ander.y * s3.z)
		var nb := Vector2(push.x * f3.x + push.y * f3.z, push.x * s3.x + push.y * s3.z)
		var vn := pvx * nb.x + pvy * nb.y
		uit["klap"] = maxf(uit["klap"], -vn)
		var fm := maxf(0.0, stijf * depth - demp * vn)
		# wrijving langs de wand (stootkussens, wrijfhout)
		var vt := Vector2(pvx, pvy) - nb * vn
		var f := nb * fm - vt * minf(0.3 * fm, demp / 3.0 * vt.length()) / maxf(vt.length(), 1e-4)
		uit["x"] += f.x
		uit["y"] += f.y
		uit["n"] += p.x * f.y - p.y * f.x
	return uit
