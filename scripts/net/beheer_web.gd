class_name BeheerWeb
extends Node
## De beheerpagina van de losse server: http://<adres van de server>:48790. Alleen voor wie de code heeft; die staat in het
## venster "Lelievlet Server" en in beheer.json. De pagina zelf staat in data/beheer/, de daden in BeheerDaden.
##
## Veiligheid: alleen van het eigen netwerk (of Tailscale), nooit van internet. Vijf keer een foute code = een minuut wachten.
## Elke opdracht heeft een eigen kopregel nodig, zodat een andere website er geen kan sturen. Het is gewoon http: wie op
## dezelfde wifi kan afluisteren, kan de code zien. De router krijgt deze poort daarom niet door (ServerRouter).

const POORT := 48790               # TCP
const MAX_VRAAG := 16384           # bytes
const MAX_LIJNEN := 24
const GEDULD := 5000               # ms voor een hele vraag of een heel antwoord
const DAGEN := 30                  # zo lang blijft een apparaat ingelogd
const POGINGEN := 5
const WACHT := 60000               # ms na te veel foute codes
const TEKENS := "abcdefghjkmnpqrstuvwxyz23456789"      # zonder tekens die op elkaar lijken
const BESTAND := "beheer.json"
const PAGINA := {"/": ["index.html", "text/html"], "/beheer.js": ["beheer.js", "text/javascript"], "/beheer.css": ["beheer.css", "text/css"]}
const KOP := "Cache-Control: no-store\r\nX-Content-Type-Options: nosniff\r\nX-Frame-Options: DENY\r\nReferrer-Policy: no-referrer\r\nContent-Security-Policy: default-src 'none'; script-src 'self'; style-src 'self'; connect-src 'self'; form-action 'none'; base-uri 'none'; frame-ancestors 'none'\r\nConnection: close\r\n"

var daden: BeheerDaden
var poort := 0                     # 0 = de pagina is er niet
var _map: ServerMap
var _tcp := TCPServer.new()
var _lijnen: Array[Dictionary] = []      # {p: StreamPeerTCP, in, uit: PackedByteArray, sinds}
var _gegevens := {}                # {code, sessies: {hash: verloopt (unix)}, spellen}
var _fout := {}                    # ip -> [aantal, tijd van de laatste]
var _opnieuw := 0


func setup(server: NetServer, map: ServerMap, op_poort := POORT) -> void:
	_map = map
	_gegevens = map.lees(BESTAND)
	if not _gegevens.get("sessies") is Dictionary:
		_gegevens["sessies"] = {}
	if not _gegevens.get("spellen") is Array:
		_gegevens["spellen"] = []
	if not _gegevens.get("code") is String or (_gegevens["code"] as String).length() < 10:
		nieuwe_code()
	daden = BeheerDaden.new(server, map)
	daden.gegevens = _gegevens
	daden.bewaar = _bewaar
	_luister(op_poort)


func nieuwe_code() -> void:
	var c := ""
	var b := Crypto.new().generate_random_bytes(64)
	for x in b:
		if c.length() < 12 and x < 256 - 256 % TEKENS.length():      # anders komen de eerste letters vaker voor
			c += TEKENS[x % TEKENS.length()]
	_gegevens["code"] = c
	_gegevens["sessies"] = {}
	_bewaar()


func _bewaar() -> void:
	_map.schrijf(BESTAND, _gegevens)


func _luister(op_poort: int) -> void:
	_opnieuw = Time.get_ticks_msec() + 10000
	poort = op_poort if _tcp.listen(op_poort, "0.0.0.0") == OK else 0
	set_meta("poort", op_poort)


func _exit_tree() -> void:
	_tcp.stop()


func _process(_dt: float) -> void:
	var nu := Time.get_ticks_msec()
	if not _tcp.is_listening():
		if _map != null and nu > _opnieuw:
			_luister(get_meta("poort"))
		return
	while _tcp.is_connection_available():
		var p := _tcp.take_connection()
		if _lijnen.size() >= MAX_LIJNEN or not ServerRouter.geen_eigen_adres(p.get_connected_host()):
			p.disconnect_from_host()
			continue
		_lijnen.append({"p": p, "in": PackedByteArray(), "uit": PackedByteArray(), "sinds": nu})
	for l: Dictionary in _lijnen.duplicate():
		if nu - int(l["sinds"]) > GEDULD or not _verder(l):
			(l["p"] as StreamPeerTCP).disconnect_from_host()
			_lijnen.erase(l)


## Eén stap met deze verbinding; false = klaar of kapot.
func _verder(l: Dictionary) -> bool:
	var p: StreamPeerTCP = l["p"]
	p.poll()
	if p.get_status() != StreamPeerTCP.STATUS_CONNECTED:
		return false
	if (l["uit"] as PackedByteArray).is_empty():
		var n := mini(p.get_available_bytes(), MAX_VRAAG + 1)
		if n > 0:
			l["in"] += p.get_partial_data(n)[1] as PackedByteArray
		if (l["in"] as PackedByteArray).size() > MAX_VRAAG:
			l["uit"] = _antwoord(413, {"fout": "Te groot."})
		else:
			var v := _lees(l["in"])
			if v.is_empty():
				return true      # nog niet alles binnen
			l["uit"] = _handel(v, p.get_connected_host())
	var r := p.put_partial_data(l["uit"])
	if r[0] != OK:
		return false
	l["uit"] = (l["uit"] as PackedByteArray).slice(r[1])
	return not (l["uit"] as PackedByteArray).is_empty()


## {} zolang de vraag niet compleet is, anders {doe, pad, kop, lijf}.
static func _lees(b: PackedByteArray) -> Dictionary:
	var eind := -1
	for i in range(0, b.size() - 3):
		if b[i] == 13 and b[i + 1] == 10 and b[i + 2] == 13 and b[i + 3] == 10:
			eind = i
			break
	if eind < 0:
		return {}
	var regels := b.slice(0, eind).get_string_from_ascii().split("\r\n")
	var eerste := regels[0].split(" ")
	if eerste.size() != 3:
		return {"doe": "?", "pad": "", "kop": {}, "lijf": ""}
	var kop := {}
	for r in regels.slice(1):
		kop[r.get_slice(":", 0).strip_edges().to_lower()] = r.substr(r.find(":") + 1).strip_edges()
	var lang := str(kop.get("content-length", "0")).to_int()
	if lang < 0 or lang > MAX_VRAAG:
		return {"doe": "?", "pad": "", "kop": {}, "lijf": ""}
	if b.size() < eind + 4 + lang:
		return {}
	return {"doe": eerste[0], "pad": eerste[1].get_slice("?", 0), "kop": kop, "lijf": b.slice(eind + 4, eind + 4 + lang).get_string_from_utf8()}


func _handel(v: Dictionary, ip: String) -> PackedByteArray:
	var pad: String = v["pad"]
	if v["doe"] == "GET" and PAGINA.has(pad):
		return _pak(200, PAGINA[pad][1], FileAccess.get_file_as_bytes("res://data/beheer/" + PAGINA[pad][0]))
	var kop: Dictionary = v["kop"]
	if kop.get("x-lelievlet", "") != "beheer":
		return _antwoord(404, {"fout": "Niet gevonden."})
	var j := JSON.new()
	var d: Dictionary = j.data if v["doe"] == "POST" and j.parse(v["lijf"]) == OK and j.data is Dictionary else {}
	if v["doe"] == "POST" and pad == "/api/in":
		return _log_in(str(d.get("code", "")), ip)
	var sleutel := _sessie(str(kop.get("cookie", "")))
	if sleutel == "":
		return _antwoord(401, {"fout": "Log eerst in."})
	match [v["doe"], pad]:
		["GET", "/api/stand"]:
			return _antwoord(200, daden.stand())
		["POST", "/api/doe"]:
			var fout := daden.doe(d)
			return _antwoord(200 if fout == "" else 400, {"fout": fout})
		["POST", "/api/uit"]:
			_gegevens["sessies"].erase(sleutel)
			_bewaar()
			return _antwoord(200, {}, _koek("", 0))
		["POST", "/api/code"]:      # nieuwe code: elk ander apparaat is uitgelogd, dit blijft binnen
			nieuwe_code()
			return _antwoord(200, {"code": _gegevens["code"]}, _nieuwe_sessie())
	return _antwoord(404, {"fout": "Niet gevonden."})


func _log_in(code: String, ip: String) -> PackedByteArray:
	var nu := Time.get_ticks_msec()
	var f: Array = _fout.get(ip, [0, 0])
	if nu - int(f[1]) > WACHT:
		f = [0, 0]
	if int(f[0]) >= POGINGEN:
		return _antwoord(429, {"fout": "Te vaak een verkeerde code. Wacht een minuut en probeer het dan opnieuw."})
	if code.to_lower().replace(" ", "").replace("-", "").sha256_text() != (_gegevens["code"] as String).sha256_text():
		if _fout.size() > 1000:
			_fout.clear()
		_fout[ip] = [int(f[0]) + 1, nu]
		return _antwoord(403, {"fout": "Die code klopt niet."})
	_fout.erase(ip)
	return _antwoord(200, {}, _nieuwe_sessie())


## In het bestand staat alleen een afdruk van de sleutel, want andere gebruikers van deze computer kunnen dat lezen.
func _nieuwe_sessie() -> String:
	var nu := int(Time.get_unix_time_from_system())
	var s: Dictionary = _gegevens["sessies"]
	for k: String in s.keys():
		if int(s[k]) < nu:
			s.erase(k)
	while s.size() >= 20:
		s.erase(s.keys()[0])
	var sleutel := Crypto.new().generate_random_bytes(32).hex_encode()
	s[sleutel.sha256_text()] = nu + DAGEN * 86400
	_bewaar()
	return _koek(sleutel, DAGEN * 86400)


static func _koek(waarde: String, sec: int) -> String:
	return "Set-Cookie: beheer=%s; Max-Age=%d; Path=/; HttpOnly; SameSite=Strict\r\n" % [waarde, sec]


## De afdruk van de sessie in deze koekjes, of "" als die er niet is.
func _sessie(koekjes: String) -> String:
	for k in koekjes.split(";"):
		if k.strip_edges().begins_with("beheer="):
			var h := k.strip_edges().substr(7).sha256_text()
			if float(_gegevens["sessies"].get(h, 0)) > Time.get_unix_time_from_system():
				return h
	return ""


static func _antwoord(code: int, d: Dictionary, extra := "") -> PackedByteArray:
	return _pak(code, "application/json", JSON.stringify(d).to_utf8_buffer(), extra)


static func _pak(code: int, soort: String, lijf: PackedByteArray, extra := "") -> PackedByteArray:
	var b := ("HTTP/1.1 %d %s\r\nContent-Type: %s; charset=utf-8\r\nContent-Length: %d\r\n%s%s\r\n" % [code, "OK" if code == 200 else "Fout", soort, lijf.size(), extra, KOP]).to_utf8_buffer()
	b.append_array(lijf)
	return b
