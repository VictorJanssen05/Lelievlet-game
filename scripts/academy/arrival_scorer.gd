class_name ArrivalScorer
extends RefCounted
## Beoordeelt een aanleg- of MOB-manoeuvre in de "Probeer zelf"-modus van Manoeuvre-Lab.
##
## Geeft:
##   - 1 t/m 5 sterren
##   - Binnen welk WSA-niveau de aanleg valt (WSA 1 = ruim/hard toegestaan, WSA 4 = superzacht & strak)
##   - Een aankomstsnelheid-score (0..100%)
##   - Concrete Nederlandstalige verbetertips ("Wat je nog verder kon verbeteren")

const WSA_LABELS: Dictionary = {
	1: "WSA 1 (Instap)",
	2: "WSA 2 (Basis)",
	3: "WSA 3 (Gevorderd)",
	4: "WSA 4 (Expert)",
}

const WSA_DESC: Dictionary = {
	1: "Je ligt bij de steiger — nu oefenen met rustiger en netter aankomen.",
	2: "Redelijk gecontroleerd! Goed op weg richting WSA 3.",
	3: "Netjes en beheerst aangelegd.",
	4: "Superzacht en strak onder controle — topniveau!",
}


static func star_text(stars: int) -> String:
	var s := clampi(stars, 1, 5)
	var out := ""
	for i in range(5):
		out += "★" if i < s else "☆"
	return out


## Beoordeelt een aanlegpoging bij een steiger (hogerwal / lagerwal / langs).
static func score_dock(m: Dictionary) -> Dictionary:
	var clearance := maxf(0.0, float(m.get("clearance_m", 0.0)))
	var speed_ms := maxf(0.0, float(m.get("speed_ms", 0.0)))
	var normal_ms := maxf(0.0, float(m.get("normal_speed_ms", 0.0)))
	var impact_ms := maxf(0.0, float(m.get("impact_ms", 0.0)))
	var angle_deg := absf(float(m.get("angle_deg", 0.0)))
	var wal := str(m.get("wal", "lager"))
	var main_hoist := float(m.get("main_hoist", 0.0))
	var jib_hoist := float(m.get("jib_hoist", 0.0))
	var hit_count := int(m.get("hit_count", 0))
	var elapsed_s := maxf(0.0, float(m.get("elapsed_s", 0.0)))
	var along_err_m := float(m.get("along_err_m", -1.0))
	var jetty_half_len := maxf(1.0, float(m.get("jetty_half_len", 14.0)))
	var tack_required := bool(m.get("tack_required", false))
	var tack_done := bool(m.get("tack_done", true))

	# Effectieve aankomstsnelheid (combineert botsing, loodrechte snelheid en 75% van langs-snelheid)
	var eff_ms := maxf(impact_ms, maxf(normal_ms, speed_ms * 0.75))

	# Hoekfout: bij hogerwal (sliplanding) is ~30°..55° juist ideaal; bij lagerwal/langs wil je parallel (0°).
	var angle_err := angle_deg
	if wal == "hoger":
		if angle_deg >= 25.0 and angle_deg <= 58.0:
			angle_err = 0.0
		elif angle_deg < 25.0:
			angle_err = 25.0 - angle_deg
		else:
			angle_err = angle_deg - 58.0

	# Snelheidsscore (0..100%)
	var speed_score := clampi(int(round(100.0 - maxf(0.0, eff_ms - 0.12) * 115.0)), 0, 100)

	# WSA-niveau & 1..5 sterren (WSA 1 = ruim/hard oké als je de steiger haalt, WSA 4 = superzacht!)
	# Belangrijk: wel bij de steiger aankomen (eventueel een beetje hard) is op lagere niveaus acceptabel,
	# maar ver vóór de steiger stilvallen (bv. 1–3 m tekort) is fout (1 ster).
	var wsa := 1
	var stars := 1
	var reached_dock := clearance <= 0.10 or hit_count >= 1
	if eff_ms <= 0.22 and impact_ms <= 0.20 and angle_err <= 8.0 and clearance <= 0.40 and hit_count <= 1:
		wsa = 4
		stars = 5
	elif eff_ms <= 0.35 and impact_ms <= 0.35 and angle_err <= 15.0 and clearance <= 0.70:
		wsa = 3
		stars = 4
	elif eff_ms <= 0.60 and impact_ms <= 0.65 and angle_err <= 25.0 and clearance <= 1.25:
		wsa = 2
		stars = 3 if (eff_ms <= 0.48 and angle_err <= 20.0) else 2
	elif reached_dock and impact_ms <= 0.95 and angle_err <= 25.0 and clearance <= 0.20:
		# Wel bij de steiger aangekomen, zij het iets te hard: acceptabel voor WSA 1 (beter dan ver tekort!)
		wsa = 1
		stars = 2
	else:
		wsa = 1
		stars = 1

	# Hogerwal mikpunt-eisen midden op de steiger:
	#   WSA 1: ergens op de steiger
	#   WSA 2: ±6,0 m uit het midden (12 m totaal)
	#   WSA 3: ±3,0 m uit het midden (6 m totaal)
	#   WSA 4: ±1,5 m uit het midden (3 m totaal)
	if wal == "hoger" and along_err_m >= 0.0:
		if along_err_m > jetty_half_len:
			wsa = 1
			stars = 1
		elif along_err_m > 6.0 and wsa > 1:
			wsa = 1
			stars = mini(stars, 2)
		elif along_err_m > 3.0 and wsa > 2:
			wsa = 2
			stars = mini(stars, 3)
		elif along_err_m > 1.5 and wsa > 3:
			wsa = 3
			stars = mini(stars, 4)

	# Hogerwal overstag-eis: zonder overstag vooraf max. 1 ster / WSA 1
	if tack_required and not tack_done:
		wsa = 1
		stars = 1

	# Concrete verbetertips
	var tips: Array[String] = []
	if impact_ms > 0.35:
		tips.append("Je kwam vrij hard tegen de steiger (%.2f m/s). Rem eerder af — voor WSA 4 wil je < 0,20 m/s!" % impact_ms)
	elif eff_ms > 0.35:
		tips.append("Aankomstsnelheid (%.2f m/s / %.1f km/u) is nog hoog. Eerder afremmen voor een zachtere aanleg." % [eff_ms, eff_ms * 3.6])
	elif eff_ms > 0.22:
		tips.append("Snelheid is al netjes (%.2f m/s); voor WSA 4 probeer je onder 0,22 m/s uit te komen." % eff_ms)

	if wal == "hoger":
		if angle_deg > 58.0:
			tips.append("Je kwam erg haaks op de hogerwal (%.0f°). Houd de sliplijn dichter bij ~40°–50°." % angle_deg)
		elif angle_deg < 25.0:
			tips.append("Hoek was erg vlak (%.0f°). Voor een sliplanding houd je ~40°–50° aan." % angle_deg)
		if main_hoist > 0.35 and eff_ms > 0.30:
			tips.append("Houd de zeilen eerder killend bij zodat je zachter stilvalt vóór de steiger.")
	else:
		if angle_err > 15.0:
			tips.append("Je ligt nog %.0f° scheef t.o.v. de steiger. Draai iets eerder/verder op tot parallel." % angle_deg)
		elif angle_err > 8.0:
			tips.append("Bijna parallel (%.0f° afwijking). Zet het roer net iets eerder recht voor WSA 4." % angle_deg)
		if main_hoist > 0.3:
			tips.append("Strijk bij lagerwal eerst het grootzeil (toets 7) voordat je op de steiger afdrijft.")
		if jib_hoist > 0.3:
			tips.append("Strijk de fok (toets 8) zodra je voor de wind genoeg vaart hebt.")

	if clearance > 1.25:
		tips.append("Je bent niet bij de steiger aangekomen (%.1f m ervoor gestopt). Dat is fout — beter iets te hard aankomen dan meters ervoor stilliggen!" % clearance)
	elif clearance > 0.70:
		tips.append("Je ligt nog vrij ver van de steiger (%.2f m). Mik echt tegen de steiger of binnen 2 cm ervoor." % clearance)
	elif clearance > 0.40:
		tips.append("Iets dichter bij de steiger (nu %.2f m) levert nog mooiere speling op." % clearance)

	if hit_count > 1:
		tips.append("Je raakte de steiger %d keer — probeer in één vloeiende beweging stil te vallen." % hit_count)

	if tack_required and not tack_done:
		tips.append("Maak bij de hogerwal eerst een overstag voordat je op de steiger aanlegt!")

	if wal == "hoger" and along_err_m >= 0.0:
		if along_err_m > 6.0:
			tips.append("Je kwam %.1f m naast het mikpunt aan (WSA 2: ±6 m · WSA 3: ±3 m · WSA 4: ±1,5 m)." % along_err_m)
		elif along_err_m > 3.0:
			tips.append("%.1f m uit het midden (binnen WSA 2). Voor WSA 3: binnen ±3 m." % along_err_m)
		elif along_err_m > 1.5:
			tips.append("%.1f m uit het midden (binnen WSA 3). Voor WSA 4: binnen ±1,5 m!" % along_err_m)

	if tips.is_empty():
		tips.append("Alles klopte: superzacht aangekomen, nette hoek en exact op afstand!")

	return {
		"kind": "dock",
		"stars": stars,
		"wsa_level": wsa,
		"wsa_label": str(WSA_LABELS[wsa]),
		"summary": str(WSA_DESC[wsa]),
		"speed_score_pct": speed_score,
		"eff_speed_ms": eff_ms,
		"speed_ms": speed_ms,
		"normal_speed_ms": normal_ms,
		"impact_ms": impact_ms,
		"angle_err_deg": angle_err,
		"angle_deg": angle_deg,
		"clearance_m": clearance,
		"along_err_m": along_err_m,
		"tack_done": tack_done,
		"elapsed_s": elapsed_s,
		"tips": tips,
	}


## Beoordeelt een MOB-oppakpoging naast de drenkeling.
static func score_mob(m: Dictionary) -> Dictionary:
	var dist_m := maxf(0.0, float(m.get("dist_m", 0.0)))
	var speed_ms := maxf(0.0, float(m.get("speed_ms", 0.0)))
	var windward_ok := bool(m.get("windward_ok", true))
	var elapsed_s := maxf(0.0, float(m.get("elapsed_s", 0.0)))

	var speed_score := clampi(int(round(100.0 - maxf(0.0, speed_ms - 0.20) * 95.0)), 0, 100)

	var wsa := 1
	var stars := 1
	if speed_ms <= 0.30 and dist_m <= 1.6 and windward_ok:
		wsa = 4
		stars = 5
	elif speed_ms <= 0.45 and dist_m <= 2.2 and windward_ok:
		wsa = 3
		stars = 4
	elif speed_ms <= 0.70 and dist_m <= 2.8:
		wsa = 2
		stars = 3 if windward_ok else 2
	else:
		wsa = 1
		stars = 1

	var tips: Array[String] = []
	if speed_ms > 0.45:
		tips.append("Je passeerde nog vrij snel (%.2f m/s). Houd de zeilen eerder killend bij op de sliplijn." % speed_ms)
	elif speed_ms > 0.30:
		tips.append("Mooie snelheid (%.2f m/s); voor WSA 4 lig je nog iets zachter stil (< 0,30 m/s)." % speed_ms)
	if dist_m > 2.2:
		tips.append("Afstand tot de drenkeling was %.1f m. Probeer dichter langs de boeg/zijstag uit te komen." % dist_m)
	if not windward_ok:
		tips.append("Probeer de drenkeling aan de loefzijde (hoge kant) achter de zijstag op te pakken.")
	if tips.is_empty():
		tips.append("Perfecte MOB-redding: rustig, dichtbij en aan de goede (loef)zijde!")

	return {
		"kind": "mob",
		"stars": stars,
		"wsa_level": wsa,
		"wsa_label": str(WSA_LABELS[wsa]),
		"summary": str(WSA_DESC[wsa]),
		"speed_score_pct": speed_score,
		"eff_speed_ms": speed_ms,
		"speed_ms": speed_ms,
		"normal_speed_ms": 0.0,
		"impact_ms": 0.0,
		"angle_err_deg": 0.0,
		"angle_deg": 0.0,
		"clearance_m": dist_m,
		"elapsed_s": elapsed_s,
		"tips": tips,
	}
