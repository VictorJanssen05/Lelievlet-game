class_name VletPaspoort
extends RefCounted
## Het bootpaspoort: wat je vlet heeft meegemaakt. Alleen voor jezelf; andere spelers zien alleen de boot.


static func bouw(doos: VBoxContainer) -> void:
	var v := SpelerProfiel.vlet()
	doos.add_child(InstelRegels.tekst(SpelerProfiel.toon_naam(), 27, Color("#fff4e0")))
	doos.add_child(InstelRegels.tekst("Lelievlet van %s, Maasgroep 18" % SailorStore.load_name(), 13, InstelRegels.GEEL))
	var rooster := GridContainer.new()
	rooster.columns = 2
	rooster.add_theme_constant_override("h_separation", 14)
	rooster.add_theme_constant_override("v_separation", 5)
	doos.add_child(rooster)
	var kleur := SpelerProfiel.KLEUREN.find(v["beslag"])
	var dag := Time.get_date_dict_from_unix_time(int(v["gemaakt"]))
	for r: Array in [["Zeilnummer", v["nummer"]], ["Beslag", SpelerProfiel.KLEUR_NAMEN[maxi(0, kleur)]], ["In de vaart sinds", "%d-%d-%d" % [dag["day"], dag["month"], dag["year"]]],
			["Gevaren", uren(v["uren"])], ["Afstand", ("%.1f km" % (float(v["meters"]) / 1000.0)).replace(".", ",")], ["Botsingen", str(int(v["botsingen"]))],
			["Reparaties", str(int(v["reparaties"]))], ["Nu te doen", te_doen(v)]]:
		rooster.add_child(InstelRegels.tekst(str(r[0]), 14, InstelRegels.DIM))
		var w := InstelRegels.alinea(str(r[1]), 15, InstelRegels.TEKST)
		rooster.add_child(w)
	doos.add_child(InstelRegels.alinea(SpelerProfiel.staat(), 16, InstelRegels.GEEL))
	doos.add_child(InstelRegels.tekst("Zeillessen", 15, InstelRegels.GEEL))
	var gehad := []
	for m: Dictionary in MenuCatalog.MANOEUVRES:
		if SpelerProfiel.d["lessen"].has(m["id"]):
			var l: Dictionary = SpelerProfiel.d["lessen"][m["id"]]
			gehad.append("%s: %d keer goed%s" % [m["naam"], int(l["keer"]), ", badge" if l.get("badge", false) else ""])
	doos.add_child(InstelRegels.alinea("\n".join(gehad) if not gehad.is_empty() else "Nog geen les gedaan. Begin bij Leren.", 14))
	var dip: Array = SpelerProfiel.d["diplomas"].keys()
	if not dip.is_empty():
		doos.add_child(InstelRegels.tekst("Speldiploma's", 15, InstelRegels.GEEL))
		doos.add_child(InstelRegels.alinea(", ".join(dip), 14))
	doos.add_child(InstelRegels.alinea("Speldiploma's zijn van dit spel. Een echt CWO-diploma haal je op het water, bij een instructeur.", 12))


static func uren(u: float) -> String:
	var m := int(u * 60.0)
	return "%d min" % m if m < 60 else "%d uur %d min" % [m / 60, m % 60]


static func te_doen(v: Dictionary) -> String:
	var d: int = v["deuken"].size()
	var p: int = v["plekken"].size()
	var uit := []
	if d > 0:
		uit.append("%d deuk%s" % [d, "" if d == 1 else "en"])
	if p > 0:
		uit.append("%d plek%s in de lak" % [p, "" if p == 1 else "ken"])
	if float(v["vuil"]) > 0.35:
		uit.append("wassen")
	return ", ".join(uit) if not uit.is_empty() else "niets"
