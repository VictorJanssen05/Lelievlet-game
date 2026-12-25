class_name Toetsen
extends RefCounted
## ALLE toetsen van het spel op één plek, en wat de speler eraan veranderde (Instellingen > Besturing).
##
## Spelcode gebruikt nooit rechtstreeks een toets, maar vraagt het hier:
##   vasthouden   Toetsen.ingedrukt("roer_bb")
##   één tik      match Toetsen.code(event): KEY_Z: ...     (code = de STANDAARDtoets van de actie)
##   in een tekst Toetsen.tekst("Haal het zwaard op (Z)")   (toont de toets die de speler koos)
## Door die standaardcode werkt de controller ook vanzelf: die maakt standaardtoetsen na (pad_controller.gd).
## Esc ligt vast: daarmee kom je altijd in het menu.

## groep -> [titel in het menu, waar de toets geldt]. "altijd" botst met alles; zeilen, wal en rib niet met elkaar.
const GROEPEN := {
	"zeilen": ["Zeilen", "zeilen"],
	"trim": ["Fijn afstellen en bemanning", "zeilen"],
	"uitleg": ["Uitleg en meten", "zeilen"],
	"wal": ["Aan wal", "wal"],
	"rib": ["RIB varen", "rib"],
	"schip": ["Avontuur varen", "schip"],
	"algemeen": ["Algemeen", "altijd"],
}

## id -> [groep, naam, standaardtoets, extra toetsen die ook werken, tik?]. tik = telt één keer per druk.
const ACTIES := {
	"roer_bb": ["zeilen", "Roer naar bakboord", KEY_A, [KEY_LEFT], false],
	"roer_sb": ["zeilen", "Roer naar stuurboord", KEY_D, [KEY_RIGHT], false],
	"roer_midden": ["zeilen", "Roer recht", KEY_0, [], false],
	"groot_aan": ["zeilen", "Grootschoot aantrekken", KEY_W, [KEY_UP], false],
	"groot_vier": ["zeilen", "Grootschoot vieren", KEY_S, [KEY_DOWN], false],
	"fok_aan": ["zeilen", "Fokkenschoot aantrekken", KEY_Q, [], false],
	"fok_vier": ["zeilen", "Fokkenschoot vieren", KEY_E, [], false],
	"fok_stand": ["zeilen", "Fok over: de andere fokkenschoot aantrekken", KEY_F, [], true],
	"zwaard": ["zeilen", "Zwaard op en neer", KEY_Z, [], true],
	"hijs_groot": ["zeilen", "Grootzeil strijken of hijsen", KEY_7, [], true],
	"hijs_fok": ["zeilen", "Fok strijken of hijsen", KEY_8, [], true],
	"reven": ["zeilen", "Reven: een slag erbij, na rif 6 alles eruit", KEY_PERIOD, [], true],
	"stormfok": ["zeilen", "Stormfok of gewone fok", KEY_SLASH, [], true],
	"hozen": ["zeilen", "Water hozen", KEY_L, [], true],
	"losgooien": ["zeilen", "Losgooien of vastmaken", KEY_9, [], true],
	"stootwillen": ["zeilen", "Stootwillen buiten of binnen", KEY_COMMA, [], true],
	"oefenen": ["zeilen", "Oefening kiezen bij een ponton", KEY_SPACE, [], true],

	"uitzit_auto": ["trim", "Vanzelf uitzitten aan of uit", KEY_U, [], true],
	"uitzit_bb": ["trim", "Uitzitten naar bakboord", KEY_N, [], false],
	"uitzit_sb": ["trim", "Uitzitten naar stuurboord", KEY_M, [], false],
	"bem_voor": ["trim", "Bemanning naar voren", KEY_I, [], false],
	"bem_achter": ["trim", "Bemanning naar achteren", KEY_J, [], false],
	"piekeval_min": ["trim", "Piekeval losser", KEY_1, [], false],
	"piekeval_plus": ["trim", "Piekeval strakker", KEY_2, [], false],
	"onderlijk_min": ["trim", "Onderlijk losser", KEY_3, [], false],
	"onderlijk_plus": ["trim", "Onderlijk strakker", KEY_4, [], false],
	"leioog_min": ["trim", "Fok-leioog naar voren", KEY_5, [], false],
	"leioog_plus": ["trim", "Fok-leioog naar achteren", KEY_6, [], false],
	"trimpaneel": ["trim", "Trim tonen of verbergen", KEY_B, [], true],

	"pijlen": ["uitleg", "Uitlegpijlen", KEY_X, [], true],
	"druk": ["uitleg", "Druk op het zeil in kleur", KEY_P, [], true],
	"stroom": ["uitleg", "Luchtstroom om de zeilen", KEY_O, [], true],
	"punten": ["uitleg", "Zeilpunt, lateraal punt en zwaartepunt", KEY_K, [], true],
	"data": ["uitleg", "Meetgegevens", KEY_T, [], true],
	"grafiek": ["uitleg", "Grafieken", KEY_G, [], true],

	"loop_voor": ["wal", "Vooruit lopen", KEY_W, [KEY_UP], false],
	"loop_achter": ["wal", "Achteruit lopen", KEY_S, [KEY_DOWN], false],
	"loop_links": ["wal", "Naar links lopen", KEY_A, [KEY_LEFT], false],
	"loop_rechts": ["wal", "Naar rechts lopen", KEY_D, [KEY_RIGHT], false],
	"rennen": ["wal", "Rennen", KEY_SHIFT, [], false],
	"bukken": ["wal", "Bukken (vasthouden)", KEY_CTRL, [], false],
	"springen": ["wal", "Springen", KEY_SPACE, [], true],
	"gebruiken": ["wal", "Deur openen of iets gebruiken", KEY_E, [], true],

	"rib_gas": ["rib", "Gas geven", KEY_W, [KEY_UP], false],
	"rib_achteruit": ["rib", "Achteruit", KEY_S, [KEY_DOWN], false],
	"rib_links": ["rib", "Naar links sturen", KEY_A, [KEY_LEFT], false],
	"rib_rechts": ["rib", "Naar rechts sturen", KEY_D, [KEY_RIGHT], false],
	"rib_trim_in": ["rib", "Motor intrimmen", KEY_Q, [], false],
	"rib_trim_uit": ["rib", "Motor uittrimmen", KEY_E, [], false],

	"schip_vooruit": ["schip", "Handel naar voren (vooruit, meer toeren)", KEY_W, [KEY_UP], false],
	"schip_achteruit": ["schip", "Handel naar achteren (minder toeren, achteruit)", KEY_S, [KEY_DOWN], false],
	"schip_bb": ["schip", "Stuurwiel naar bakboord", KEY_A, [KEY_LEFT], false],
	"schip_sb": ["schip", "Stuurwiel naar stuurboord", KEY_D, [KEY_RIGHT], false],
	"schip_neutraal": ["schip", "Handel in neutraal", KEY_Q, [], true],
	"schip_motor": ["schip", "Motor starten of stoppen", KEY_E, [], true],
	"schip_stuurhut": ["schip", "Stuurhut omhoog of omlaag", KEY_U, [], true],
	"schip_trossen": ["schip", "Alle landvasten los of vast", KEY_L, [], true],
	"schip_koplijn": ["schip", "Koplijn los of vast", KEY_1, [], true],
	"schip_voorspring": ["schip", "Voorspring los of vast", KEY_2, [], true],
	"schip_achterspring": ["schip", "Achterspring los of vast", KEY_3, [], true],
	"schip_achterlandvast": ["schip", "Achterlandvast los of vast", KEY_4, [], true],
	"schip_hoorn": ["schip", "Scheepshoorn", KEY_SPACE, [], false],

	"boordpaneel": ["algemeen", "Boordpaneel", KEY_TAB, [], true],
	"instappen": ["algemeen", "In- en uitstappen", KEY_ENTER, [KEY_KP_ENTER], true],
	"camera": ["algemeen", "Andere camera", KEY_C, [], true],
	"reset": ["algemeen", "Terug naar de start (even vasthouden)", KEY_R, [], true],
	"wind_meer": ["algemeen", "Meer wind", KEY_EQUAL, [KEY_KP_ADD], true],
	"wind_minder": ["algemeen", "Minder wind", KEY_MINUS, [KEY_KP_SUBTRACT], true],
	"wind_draai": ["algemeen", "Wind draaien", KEY_V, [], true],
	"hulp": ["algemeen", "Toetsenlijst openen", KEY_H, [], true],
	"parkoers": ["algemeen", "Parkoers kiezen", KEY_Y, [], true],
	"parkoers_maken": ["algemeen", "Parkoers maken", KEY_F4, [], true],
	"sluis": ["algemeen", "Sluis bedienen (als je ervoor of erin ligt)", KEY_F5, [], true],
	"rib_roep": ["algemeen", "RIB oproepen of wegsturen", KEY_F6, [], true],
}

## Toetsen in tips -> acties. Alleen deze vormen worden vervangen (zie tekst()).
const IN_TEKST := [
	["(S)", "(%s)", ["groot_vier"]], ["(W)", "(%s)", ["groot_aan"]], ["(Z)", "(%s)", ["zwaard"]], ["(F)", "(%s)", ["fok_stand"]],
	["(J)", "(%s)", ["bem_achter"]], ["(I)", "(%s)", ["bem_voor"]], ["(L)", "(%s)", ["hozen"]], ["(N/M)", "(%s/%s)", ["uitzit_bb", "uitzit_sb"]],
	["(P)", "(%s)", ["druk"]], ["(O)", "(%s)", ["stroom"]], ["(R)", "(%s)", ["reset"]], ["(F4)", "(%s)", ["parkoers_maken"]],
	["hoos met L", "hoos met %s", ["hozen"]], ["X = uitleg", "%s = uitleg", ["pijlen"]],
	["WASD, Shift = rennen, spatie = springen", "%s%s%s%s, %s = rennen, %s = springen", ["loop_voor", "loop_links", "loop_achter", "loop_rechts", "rennen", "springen"]],
	["Ctrl = bukken", "%s = bukken", ["bukken"]],
	["met Enter", "met %s", ["instappen"]], ["Enter bij", "%s bij", ["instappen"]], ["Enter =", "%s =", ["instappen"]], ["Enter:", "%s:", ["instappen"]],
]

const NAMEN := {KEY_SPACE: "Spatie", KEY_LEFT: "Links", KEY_RIGHT: "Rechts", KEY_UP: "Omhoog", KEY_DOWN: "Omlaag", KEY_EQUAL: "+",
	KEY_MINUS: "-", KEY_CTRL: "Ctrl", KEY_BACKSPACE: "Backspace", KEY_CAPSLOCK: "Caps Lock", KEY_KP_ENTER: "Num Enter",
	KEY_KP_ADD: "Num +", KEY_KP_SUBTRACT: "Num -", KEY_COMMA: ",", KEY_PERIOD: ".", KEY_SLASH: "/", KEY_SEMICOLON: ";",
	KEY_BRACKETLEFT: "[", KEY_BRACKETRIGHT: "]", KEY_BACKSLASH: "\\", KEY_APOSTROPHE: "'", KEY_QUOTELEFT: "`"}

## Wat de speler nu doet: "zeilen", "wal", "rib" of "schip" (de Avontuur). main.gd houdt dit bij.
static var waar := "zeilen"
## true = een menu ligt over het spel terwijl het doorloopt (samen zeilen): toetsen sturen de boot dan niet.
static var blok := false


# ---------------------------------------------------------------- opvragen

static func standaard(id: String) -> int:
	return int(ACTIES[id][2])


## De toets die nu bij een actie hoort (0 = geen).
static func toets(id: String) -> int:
	return int(Voorkeuren.toetsen().get(id, standaard(id)))


static func naam(id: String) -> String:
	return naam_van(toets(id))


static func naam_van(code: int) -> String:
	if code == 0:
		return "Geen"
	return str(NAMEN.get(code, OS.get_keycode_string(code as Key)))


## Wordt de toets van deze actie nu vastgehouden (toetsenbord of nagemaakt door de controller)?
static func ingedrukt(id: String) -> bool:
	if blok:
		return false
	var a: Array = ACTIES[id]
	var std := int(a[2])
	if Pad.toetsen.has(std):
		return true
	var k := toets(id)
	if k != 0 and Input.is_key_pressed(k as Key) and not Pad.toetsen.has(k):
		return true
	for x: int in a[3]:
		if Input.is_key_pressed(x as Key) and not _in_gebruik(x, _plek(id)):
			return true
	return false


## Welke standaardtoets hoort bij deze druk? Zo kan code gewoon `match ...: KEY_Z` blijven gebruiken.
static func code(ev: InputEventKey) -> int:
	if blok:
		return KEY_NONE
	var k := int(ev.keycode)
	if ev.device == PadController.APPARAAT:
		return k
	for id: String in ACTIES:
		if ACTIES[id][4] and _geldt(id) and toets(id) == k:
			return standaard(id)
	for id: String in ACTIES:
		if not ACTIES[id][4] or not _geldt(id):
			continue
		if k in ACTIES[id][3] and not _in_gebruik(k, _plek(id)):
			return standaard(id)
		if standaard(id) == k:      # deze actie zit nu onder een andere toets
			return KEY_NONE
	return k


## Tip of knoptekst met de toetsen die de speler koos.
static func tekst(t: String) -> String:
	if Voorkeuren.toetsen().is_empty():
		return t
	# in twee stappen, anders wordt een net ingevulde toets door een volgende regel nog eens vervangen
	for i in IN_TEKST.size():
		t = t.replace(IN_TEKST[i][0], char(0xE000 + i))
	for i in IN_TEKST.size():
		t = t.replace(char(0xE000 + i), IN_TEKST[i][1] % (IN_TEKST[i][2] as Array).map(naam))
	return t


# ---------------------------------------------------------------- wijzigen

## Geef een actie een andere toets. Was die al bezet, dan krijgt de andere actie jouw oude toets.
## Geeft de acties terug die daardoor veranderden.
static func zet(id: String, k: int) -> Array[String]:
	var oud := toets(id)
	var anders: Array[String] = []
	if k == oud or k == KEY_ESCAPE:
		return anders
	var bezet: Array[String] = []
	for b: String in ACTIES:
		if b != id and toets(b) == k and _botst(b, id):
			bezet.append(b)
	var w := Voorkeuren.toetsen().duplicate()
	_leg(w, id, k)
	for b in bezet:
		var vrij := true
		for c: String in ACTIES:
			if c != b and c != id and int(w.get(c, standaard(c))) == oud and _botst(b, c):
				vrij = false
		_leg(w, b, oud if vrij else 0)
		anders.append(b)
	Voorkeuren.zet_toetsen(w)
	return anders


static func herstel() -> void:
	Voorkeuren.zet_toetsen({})


static func in_groep(groep: String) -> Array[String]:
	var uit: Array[String] = []
	for id: String in ACTIES:
		if ACTIES[id][0] == groep:
			uit.append(id)
	return uit


# ---------------------------------------------------------------- intern

static func _leg(w: Dictionary, id: String, k: int) -> void:
	if k == standaard(id):
		w.erase(id)
	else:
		w[id] = k


static func _plek(id: String) -> String:
	return GROEPEN[ACTIES[id][0]][1]


static func _geldt(id: String) -> bool:
	return _plek(id) in ["altijd", waar]


static func _botst(a: String, b: String) -> bool:
	return _plek(a) == _plek(b) or _plek(a) == "altijd" or _plek(b) == "altijd"


static func _in_gebruik(k: int, plek: String) -> bool:
	for id: String in ACTIES:
		if toets(id) == k and (plek == "altijd" or _plek(id) in ["altijd", plek]):
			return true
	return false
