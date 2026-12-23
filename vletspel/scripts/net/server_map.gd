class_name ServerMap
extends RefCounted
## De map van een losse server (WP-8.5), normaal C:\ProgramData\Lelievlet Server. Via deze bestanden praten de
## dienst, de server en het beheervenster met elkaar, zodat het beheervenster geen beheerdersrechten nodig heeft.
##
##   server.json   instellingen, geschreven door het beheervenster (of met Kladblok)
##   status.json   wat de server nu doet, elke seconde
##   beheer.json   code en ingelogde apparaten van de beheerpagina, en de spellen die altijd open blijven (BeheerWeb)
##   hartslag.txt  teken van leven van de dienst; valt die weg, dan stopt de server ook
##   update/       gedownloade nieuwere versie (pck, versie.txt, kopie van het programma)
##   server.log    wanneer gestart, gestopt en bijgewerkt (geen namen of adressen)

const STANDAARD := {"aan": true, "naam": "Clubhuis", "max": NetProtocol.MAX_SPELERS, "wind": 2, "wind_van": 225, "poort": NetProtocol.POORT, "vindbaar": true, "eigen_spellen": true}

var pad := ""


func _init(args: PackedStringArray = OS.get_cmdline_user_args()) -> void:
	for a in args:
		if a.begins_with("--map="):
			pad = a.substr(6)
	if pad == "":
		var pd := OS.get_environment("ProgramData")
		pad = pd.path_join("Lelievlet Server") if pd != "" else ProjectSettings.globalize_path("user://server")
	DirAccess.make_dir_recursive_absolute(pad)


func bestand(naam: String) -> String:
	return pad.path_join(naam)


func lees(naam: String) -> Dictionary:
	if not FileAccess.file_exists(bestand(naam)):
		return {}
	var j := JSON.new()   # niet parse_string: half geschreven bestand is geen fout, straks lukt het wel
	return j.data if j.parse(FileAccess.get_file_as_string(bestand(naam))) == OK and j.data is Dictionary else {}


func schrijf(naam: String, d: Dictionary) -> bool:
	return schrijf_tekst(naam, JSON.stringify(d, "  "))


func schrijf_tekst(naam: String, t: String) -> bool:
	var f := FileAccess.open(bestand(naam), FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(t)
	f.close()
	return true


func lees_tekst(naam: String) -> String:
	return FileAccess.get_file_as_string(bestand(naam)) if FileAccess.file_exists(bestand(naam)) else ""


## Instellingen met overal een geldige waarde. Is het bestand even niet te lezen (half geschreven, of een
## tikfout in Kladblok), dan blijven de vorige gelden.
func instellingen(vorige := {}) -> Dictionary:
	var d := lees("server.json")
	return vorige if d.is_empty() and not vorige.is_empty() else nette_instellingen(d)


static func nette_instellingen(d: Dictionary) -> Dictionary:
	var uit := STANDAARD.duplicate()
	for k: String in ["aan", "vindbaar", "eigen_spellen"]:
		if d.get(k) is bool:
			uit[k] = d[k]
	for k: String in ["max", "wind", "wind_van", "poort"]:
		var v: Variant = d.get(k)
		if (v is float or v is int) and is_finite(float(v)):
			uit[k] = int(v)
	uit["max"] = clampi(uit["max"], 1, NetProtocol.MAX_SPELERS)
	uit["wind"] = clampi(uit["wind"], 0, NetWereld.WINDKRACHT.size() - 1)
	uit["wind_van"] = posmod(uit["wind_van"], 360)
	uit["poort"] = uit["poort"] if uit["poort"] >= 1024 and uit["poort"] <= 65535 else NetProtocol.POORT
	var naam := str(d.get("naam", "")).strip_edges()
	if naam != "":
		uit["naam"] = NetProtocol.nette_naam(naam)
	return uit


func log_regel(t: String) -> void:
	print(t)
	var p := bestand("server.log")
	var f := FileAccess.open(p, FileAccess.READ_WRITE if FileAccess.file_exists(p) else FileAccess.WRITE)
	if f == null:
		return
	if f.get_length() > 500000:   # niet eindeloos laten groeien
		f.close()
		f = FileAccess.open(p, FileAccess.WRITE)
	f.seek_end()
	f.store_line(Time.get_datetime_string_from_system(false, true) + "  " + t)
	f.close()
