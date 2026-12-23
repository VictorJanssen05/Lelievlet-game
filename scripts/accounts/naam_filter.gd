class_name NaamFilter
extends RefCounted
## Mag deze bootnaam of bijnaam? Draait helemaal op de eigen computer: bij het typen, bij het laden, en nog een keer op de server
## (die vertrouwt de speler niet). De woorden staan in data/naamfilter/*.txt; een serverbeheerder kan er eigen woorden bij
## zetten (voeg_toe). Geen filter vangt alles: daarnaast kan een beheerder een naam afkeuren (NetVloot).
##
## Een naam wordt op meer manieren gelezen: kleine letters zonder accenten, cijfers en tekens als letters (1 = i of l),
## onzichtbare tekens weg, letters uit andere alfabetten die er hetzelfde uitzien, dubbele letters, en op klank (ck = k, z = s).
## Per soort woord een andere manier van zoeken:
##   ernstig       overal, ook over spaties heen; met ~ ook met een tikfout
##   samenstelling aan het begin of eind van een woord, of in losse stukken ("lu l")
##   heel woord    alleen als woord op zichzelf (de grote bronlijsten)
##   combinatie    gewone woorden die samen niet kunnen
## Ernstige woorden en samenstellingen worden ook gezocht met letters die er alleen op lijken (niqqa, fvck, njgger), en lange
## ernstige woorden ook achterstevoren. Los daarvan: getik zonder betekenis ("asdfgh", "aaaa") is geen naam (onzin).

const MIN := 2
const MAX := 24
const NEUTRAAL := "Naamloos"        # wat anderen zien zolang een naam niet mag
const AFGEKEURD := "Deze bootnaam is niet toegestaan. Kies een andere naam voor je vlet."
const AFGEKEURD_SPELER := "Deze bijnaam is niet toegestaan. Kies een andere, bijvoorbeeld je voornaam."
const ONZIN := "Dit lijkt geen echte naam. Kies een naam die je hardop kunt zeggen."
const MAP := "res://data/naamfilter/"
const BRON := ["ldnoobw_en", "ldnoobw_nl", "ldnoobw_de", "ldnoobw_fr", "ldnoobw_es", "ldnoobw_it", "ldnoobw_pt", "ldnoobw_da",
	"ldnoobw_no", "ldnoobw_sv", "ldnoobw_fi", "ldnoobw_pl", "ldnoobw_cs", "ldnoobw_tr", "ldnoobw_hu", "ldnoobw_fil", "profanities_en"]
const EXTRA := "user://naamfilter_extra.txt"      # eigen woorden van een serverbeheerder

const ALS_LETTER := {"0": "o", "1": "il", "2": "z", "3": "e", "4": "a", "5": "s", "6": "gb", "7": "tl", "8": "b", "9": "gp",
	"@": "a", "$": "s", "!": "il", "|": "li", "€": "e", "£": "l", "+": "t", "(": "c", "¡": "i", "§": "s", "µ": "u"}
const ACCENT := {"àáâãäåāăą": "a", "çćĉċč": "c", "ďđð": "d", "èéêëēĕėęě": "e", "ĝğġģ": "g", "ĥħ": "h", "ìíîïĩīĭįı": "i", "ĵ": "j",
	"ķ": "k", "ĺļľŀł": "l", "ñńņňŉ": "n", "òóôõöøōŏő": "o", "ŕŗř": "r", "śŝşšș": "s", "ţťŧț": "t", "ùúûüũūŭůűų": "u", "ŵ": "w",
	"ýÿŷ": "y", "źżž": "z", "æ": "ae", "œ": "oe", "ß": "ss", "þ": "th", "ĳ": "ij"}
## Cyrillisch en Grieks dat op onze letters lijkt.
const LIJKT_OP := {"аαɑ": "a", "вβь": "b", "сϲ": "c", "ԁ": "d", "еёєε": "e", "ɡ": "g", "нһη": "h", "іїιӏ": "i", "јϳ": "j", "кκ": "k", "ⅼ": "l",
	"мμ": "m", "пո": "n", "оοσөо": "o", "рρ": "p", "ԛ": "q", "гя": "r", "ѕ": "s", "тτ": "t", "υцս": "u", "ѵν": "v", "ԝωш": "w", "хχ": "x",
	"уүγ": "y", "зᴢ": "z"}

## Letters die in een vermomming voor een andere staan: niqqa, fvck. En op de plek van een i: njgger, nlgger.
const VERMOMD := {"q": "g", "v": "u"}
const VERMOMDE_I := "jl"
## Toetsen naast elkaar, en stukjes die kinderen intikken als ze geen naam willen kiezen.
const GETIK: Array[String] = ["asdf", "sdfg", "dfgh", "fghj", "ghjk", "hjkl", "lkjh", "kjhg", "jhgf", "hgfd", "gfds", "fdsa", "qwer", "zxcv", "xcvb", "cvbn",
	"vbnm", "wertyu", "rtyu", "tyui", "yuiop", "poiuy", "trewq", "azerty", "asdasd", "sdasda", "dsadsa", "qweqwe", "jkljkl", "fgfgf", "abcabc"]

static var _klaar := false
static var _teken := {}              # teken -> letters
static var _ernstig: Array = []      # [woord op klank of gewoon, tabel]
static var _samen: Array = []
static var _heel := {}
static var _plat := {}               # eigen woorden zonder dubbele letters
static var _tik: Array[String] = []
static var _combi: Array = []
static var _goed := {}
static var _goed_begin: Array[String] = []
static var _slot := Mutex.new()


# ------------------------------------------------------------------ vragen
## Overbodige spaties weg; verder blijft een naam precies zoals je hem schrijft.
static func net(naam: String) -> String:
	var s := naam.replace("’", "'").replace("‘", "'").replace("`", "'").strip_edges()
	while s.contains("  "):
		s = s.replace("  ", " ")
	return s


## "" als de naam mag, anders wat je tegen de speler zegt. Bij een verboden woord altijd dezelfde zin: nooit welk woord.
static func oordeel(naam: Variant) -> String:
	return _oordeel(naam, AFGEKEURD, " '-")


## Hetzelfde voor de bijnaam van een speler. Daarin mogen ook een punt en een laag streepje.
static func oordeel_speler(naam: Variant) -> String:
	return _oordeel(naam, AFGEKEURD_SPELER, " '-._")


static func _oordeel(naam: Variant, afgekeurd: String, tekens: String) -> String:
	if not naam is String or (naam as String).length() > 200:
		return afgekeurd
	var s := net(naam)
	if s.length() < MIN:
		return "Een naam heeft minstens %d letters." % MIN
	if s.length() > MAX:
		return "Een naam heeft hoogstens %d letters." % MAX
	var letters := 0
	for i in s.length():
		var c := s[i]
		if _is_letter(s.unicode_at(i)):
			letters += 1
		elif not (c >= "0" and c <= "9" or c in tekens):
			# een vermomd woord krijgt de gewone afwijzing, een vergissing krijgt uitleg
			return afgekeurd if ongepast(s) else "Gebruik alleen gewone letters, cijfers en spaties."
	if letters == 0:
		return "Er moet minstens één letter in de naam staan."
	if ongepast(s):
		return afgekeurd
	return ONZIN if onzin(s) else ""


## Getik zonder betekenis: één letter herhaald, toetsen naast elkaar, of een woord zonder één klinker.
static func onzin(naam: String) -> bool:
	for w in _stukken(naam, false):
		if _goed.has(w):
			continue
		var enkel := _enkel(w)
		if enkel.length() == 1 and w.length() >= 3 and not enkel.is_valid_int():
			return true
		for g in GETIK:
			if w.contains(g):
				return true
		var zonder := 0      # medeklinkers op rij
		for c in enkel:
			zonder = 0 if c in "aeiouy" or c.is_valid_int() else zonder + 1
			if zonder >= 7 and not w.contains("sch") or zonder == enkel.length() and (zonder >= 5 or w.length() >= 7):
				return true
	return false


static func mag(naam: Variant) -> bool:
	return oordeel(naam) == ""


## Zeilnummer: 1 tot en met 4 cijfers, als tekst ("007" blijft "007").
static func nummer_mag(n: Variant) -> bool:
	if not n is String or (n as String).length() < 1 or (n as String).length() > 4:
		return false
	for i in (n as String).length():
		var u := (n as String).unicode_at(i)
		if u < 48 or u > 57:
			return false
	return true


static func _is_letter(u: int) -> bool:      # a-z en letters met een accent (Latijns), geen andere alfabetten
	return u >= 65 and u <= 90 or u >= 97 and u <= 122 or u >= 0xC0 and u <= 0x17F and u != 0xD7 and u != 0xF7


## Staat er iets in dat niet kan? (Ook voor spelersnamen en eigen woorden van een beheerder: elk teken mag erin zitten.)
static func ongepast(naam: String) -> bool:
	_laad()
	var heel_plat := " ".join(_stukken(naam, false))
	if _goed.has(heel_plat):
		return false
	for woorden: PackedStringArray in _lezingen(naam):
		if _lees(woorden):
			return true
		for als_i: bool in [false, true]:      # j en l zijn te gewoon om ze ook in de korte woorden als i te lezen
			var v := _vermomd(woorden, als_i)
			if v != woorden and _zoek_overal(v, not als_i):
				return true
	return false


static func _vermomd(woorden: PackedStringArray, als_i: bool) -> PackedStringArray:
	var uit := PackedStringArray()
	for w in woorden:
		var u := ""
		for i in w.length():
			var naast_i := i > 0 and w[i - 1] == "i" or i + 1 < w.length() and w[i + 1] == "i"      # ij, li: gewoon Nederlands
			u += "i" if als_i and w[i] in VERMOMDE_I and not naast_i else VERMOMD.get(w[i], w[i])
		uit.append(w if _toegestaan(w) else u)
	return uit


# ------------------------------------------------------------------ lezen
## De naam in woorden van alleen a-z en 0-9. letters = cijfers en tekens die een letter kunnen zijn als letter lezen.
static func _stukken(naam: String, letters: bool, keus := 0) -> PackedStringArray:
	var uit := PackedStringArray()
	var w := ""
	for i in naam.length():
		var c := naam[i].to_lower()
		var u := c.unicode_at(0)
		if u >= 0xFF01 and u <= 0xFF5E:      # brede letters
			c = String.chr(u - 0xFEE0).to_lower()
			u = c.unicode_at(0)
		if u >= 97 and u <= 122:
			w += c
		elif ALS_LETTER.has(c) and (letters or not (u >= 48 and u <= 57)):
			var kan: String = ALS_LETTER[c]
			w += kan[0] if kan.length() == 1 else kan[keus & 1]
			if kan.length() > 1:
				keus >>= 1
		elif u >= 48 and u <= 57:
			w += c
		elif _teken.has(c):
			w += _teken[c]
		elif u < 32 or u == 0xAD or u == 0x34F or u == 0x61C or u >= 0x115F and u <= 0x1160 or u >= 0x300 and u <= 0x36F or u >= 0x180B and u <= 0x180E \
				or u >= 0x200B and u <= 0x200F or u >= 0x202A and u <= 0x202E or u >= 0x2060 and u <= 0x206F or u >= 0xFE00 and u <= 0xFE0F or u == 0xFEFF or u >= 0xE0000:
			pass      # onzichtbaar, of een los accent: hoort bij het woord
		elif w != "":
			uit.append(w)
			w = ""
	if w != "":
		uit.append(w)
	return uit


static func _lezingen(naam: String) -> Array:
	var uit: Array = [_stukken(naam, false)]
	var dubbel := 0
	var iets := false
	for i in naam.length():
		if ALS_LETTER.has(naam[i]):
			iets = true
			if (ALS_LETTER[naam[i]] as String).length() > 1:
				dubbel += 1
	if iets:
		for k in 1 << mini(dubbel, 5):
			uit.append(_stukken(naam, true, k))
	return uit


## Zelfde klank, zelfde letters. Bewaart de woordgrenzen; dubbele letters blijven (die regelt het zoeken).
static func _klank(w: String) -> String:
	for r: Array in [["z", "s"], ["ph", "f"], ["sch", "sg"], ["ck", "k"], ["qu", "kw"], ["q", "k"], ["c", "k"], ["sgh", "sg"],
			["x", "ks"], ["v", "f"], ["y", "i"], ["uh", "u"], ["dt", "t"]]:
		w = w.replace(r[0], r[1])
	return w


static func _toegestaan(w: String) -> bool:
	if _goed.has(w):
		return true
	for b in _goed_begin:
		if w.begins_with(b):
			return true
	return false


static func _lees(w: PackedStringArray) -> bool:
	if w.is_empty():
		return false
	# losse woorden, en stukken die samen precies een woord zijn
	for i in w.size():
		var s := ""
		var kort := false
		for j in range(i, w.size()):
			s += w[j]
			kort = kort or w[j].length() <= 2
			if s.length() > 40:
				break
			if j == i:
				if _toegestaan(s):
					continue
				if _heel_woord(s) or _tikfout(s):
					return true
			elif (kort or j - i == w.size() - 1 or _heel.get(s, 0) == 2) and _heel_woord(s):
				return true
	return _zoek_overal(w) or _combinatie(w)


## De ernstige woorden en de samenstellingen, waar ze ook in de naam staan.
static func _zoek_overal(w: PackedStringArray, samen := true) -> bool:
	for klank: bool in [false, true]:
		var t := ""
		var begin := PackedInt32Array()      # per letter: begint hier een woord (index), anders -1
		var lang := PackedInt32Array()
		var ok := PackedByteArray()          # per letter: hoort bij een woord dat gewoon mag
		for woord in w:
			var q := _klank(woord) if klank else woord
			var g := int(_toegestaan(woord))
			for i in q.length():
				begin.append(0 if i == 0 else 1)
				lang.append(q.length() - i)
				ok.append(g)
			t += q
		if _zoek(t, begin, lang, ok, _ernstig, klank, true) or samen and not klank and _zoek(t, begin, lang, ok, _samen, false, false):
			return true
	return false


## Zoek de woorden van lijst in t. Elke letter van een woord mag in de naam vaker achter elkaar staan (kuuut).
static func _zoek(t: String, begin: PackedInt32Array, lang: PackedInt32Array, ok: PackedByteArray, lijst: Array, klank: bool, overal: bool) -> bool:
	var n := t.length()
	var c := PackedInt32Array()
	for i in n:
		var u := t.unicode_at(i) - 97
		c.append(u if u >= 0 and u < 26 else 26)
	for e: Array in lijst:
		var tabel: PackedInt64Array = e[1 if klank else 0]
		var m: int = e[3 if klank else 2]
		var eind := 1 << m
		for s in n - m + 1:
			if tabel[c[s]] & 1 == 0:
				continue
			var d := 1
			for i in range(s, n):
				var p := tabel[c[i]]
				d = ((d & p) << 1) | (d & (p << 1))
				if d == 0:
					break
				if d & eind and _telt(s, i, begin, lang, ok, m, overal):
					return true
	return false


## Telt een vondst van letter a t/m b mee?
static func _telt(a: int, b: int, begin: PackedInt32Array, lang: PackedInt32Array, ok: PackedByteArray, m: int, overal: bool) -> bool:
	var aan_begin := begin[a] == 0
	var aan_eind := lang[b] == 1
	if b < a + lang[a]:      # binnen één woord
		return ok[a] == 0 and (overal or aan_begin or aan_eind)
	if aan_begin and aan_eind:
		return true
	var los := false         # een los letterstukje ertussen wijst op opzet: "h oerschip"
	var i := a
	while i <= b:
		if begin[i] == 0 and lang[i] <= (2 if overal else 1) and i + lang[i] - 1 <= b:
			los = true
		i += lang[i]
	if los:
		return overal or aan_begin or aan_eind
	return overal and m >= 6 and (aan_begin or aan_eind)


static func _enkel(s: String) -> String:
	var uit := ""
	for i in s.length():
		if i == 0 or s[i] != s[i - 1]:
			uit += s[i]
	return uit


static func _heel_woord(s: String) -> bool:
	if _heel.has(s):
		return true
	var enkel := _enkel(s)   # te veel dezelfde letters: "kaaak", "pikk". Een gewone dubbele klinker betekent iets anders (kaak).
	var dubbel := ""
	var klinker := false
	var rek := false         # drie of meer keer dezelfde letter: dat doe je niet per ongeluk
	for i in s.length():
		if i == 0 or s[i] != s[i - 1]:
			dubbel += s[i]
		elif i < 2 or s[i] != s[i - 2]:
			dubbel += s[i]
			klinker = klinker or s[i] in "aeiou"
		else:
			rek = true
	if dubbel != s and (_heel.has(dubbel) or _heel.has(enkel)):
		return true
	return rek and _plat.has(enkel) or not klinker and enkel.length() >= 3 and _heel.get(enkel, 0) == 2


## Eén letter fout, te veel, te weinig of omgedraaid; alleen voor de ergste woorden en alleen als woord op zichzelf.
static func _tikfout(s: String) -> bool:
	for w in _tik:
		if absi(w.length() - s.length()) <= 1 and w[0] == s[0] and _bijna(s, w):
			return true
	return false


static func _bijna(a: String, b: String) -> bool:
	var i := 0
	while i < a.length() and i < b.length() and a[i] == b[i]:
		i += 1
	if a.length() == b.length():
		return a.substr(i + 1) == b.substr(i + 1) or i + 1 < a.length() and a[i] == b[i + 1] and a[i + 1] == b[i] and a.substr(i + 2) == b.substr(i + 2)
	return a.substr(i + 1) == b.substr(i) if a.length() > b.length() else a.substr(i) == b.substr(i + 1)


static func _combinatie(w: PackedStringArray) -> bool:
	var plat := "".join(w)
	for c: PackedStringArray in _combi:
		if "".join(c) == plat:
			return true
		var k := 0
		for woord in w:
			if woord == c[k] or c[k].length() >= 4 and woord.begins_with(c[k]):
				k += 1
				if k == c.size():
					return true
	return false


# ------------------------------------------------------------------ woorden laden
static func _laad() -> void:
	if _klaar:
		return
	_slot.lock()
	if not _klaar:
		for t: Dictionary in [ACCENT, LIJKT_OP]:
			for k: String in t:
				for c in k:
					_teken[c] = t[k]
		for naam: String in BRON:
			for r in _regels(MAP + "bron_%s.txt" % naam):
				_heel[r[0].replace(" ", "")] = 1
		for r in _regels(MAP + "eigen_heel_woord.txt"):
			_heel[r[0].replace(" ", "")] = 2
		for r in _regels(MAP + "eigen_ernstig.txt"):
			_zet_ernstig(r[0].replace(" ", ""), r.size() > 2 and r[2] == "~")
		for r in _regels(MAP + "eigen_samenstelling.txt"):
			_samen.append(_patroon(r[0]))
			_heel[r[0]] = 2
		for r in _regels(MAP + "eigen_combinaties.txt"):
			var delen := PackedStringArray()
			for d in r[0].split("+"):
				delen.append(d.strip_edges())
			_combi.append(delen)
		for r in _regels(MAP + "toegestaan.txt"):
			if r[0].ends_with("*"):
				_goed_begin.append(r[0].trim_suffix("*"))
			else:
				_goed[r[0]] = true
		for r in _regels(EXTRA):
			_zet_ernstig(r[0].replace(" ", ""), false)
		for w: String in _heel:
			if _heel[w] == 2:
				_plat[_enkel(w)] = true
		_klaar = true
	_slot.unlock()


static func _zet_ernstig(w: String, tik: bool) -> void:
	if w.length() < 3 or w.length() > 40:
		return
	_ernstig.append(_patroon(w))
	_heel[w] = 2
	_plat[_enkel(w)] = true
	if tik:
		_tik.append(w)
	if w.length() >= 5 and not _heel.has(w.reverse()):
		_heel[w.reverse()] = 1


## [tabel, tabel op klank, lengte, lengte op klank]: per letter op welke plaatsen hij in het woord staat (bits).
static func _patroon(w: String) -> Array:
	var uit := []
	for q: String in [w, _klank(w)]:
		var t := PackedInt64Array()
		t.resize(27)
		for i in q.length():
			var u := q.unicode_at(i) - 97
			if u >= 0 and u < 26:
				t[u] |= 1 << i
		uit.append(t)
	return uit + [w.length(), _klank(w).length()]


static func _regels(pad: String) -> Array[PackedStringArray]:
	var uit: Array[PackedStringArray] = []
	if not FileAccess.file_exists(pad):
		return uit
	for r in FileAccess.get_file_as_string(pad).split("\n"):
		r = r.strip_edges().to_lower()
		if r == "" or r.begins_with("#"):
			continue
		var d := PackedStringArray()
		for x in r.split(";"):
			d.append(x.strip_edges())
		uit.append(d)
	return uit


## Een serverbeheerder zet er een woord bij. Bewaard op deze computer; geldt meteen. false = te kort of te lang.
static func voeg_toe(woord: String, bewaren := true) -> bool:
	_laad()
	var w := "".join(_stukken(woord, false))
	if w.length() < 3 or w.length() > MAX:
		return false
	_zet_ernstig(w, false)
	if bewaren:
		var oud := FileAccess.get_file_as_string(EXTRA) if FileAccess.file_exists(EXTRA) else "# Eigen woorden van de beheerder van deze server, één per regel.\n"
		var f := FileAccess.open(EXTRA, FileAccess.WRITE)
		if f != null:
			f.store_string(oud + w + "\n")
	return true


## De eigen woorden van de beheerder van deze server.
static func eigen_woorden() -> Array[String]:
	var uit: Array[String] = []
	for r in _regels(EXTRA):
		uit.append(r[0])
	return uit


## Een eigen woord mag toch weer. Daarna laadt het filter alles opnieuw.
static func haal_weg(woord: String) -> void:
	var over := eigen_woorden().filter(func(w: String) -> bool: return w != woord)
	var f := FileAccess.open(EXTRA, FileAccess.WRITE)
	if f == null:
		return
	f.store_string("# Eigen woorden van de beheerder van deze server, één per regel.\n" + "".join(over.map(func(w: String) -> String: return w + "\n")))
	f.close()
	_slot.lock()
	for l: Variant in [_ernstig, _samen, _tik, _combi, _goed_begin, _heel, _plat, _goed]:
		l.clear()
	_klaar = false
	_slot.unlock()
