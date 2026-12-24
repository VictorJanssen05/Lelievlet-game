class_name Pad
extends RefCounted
## Stand van de controller (Xbox, PlayStation, Switch Pro, ...) voor de rest van het spel. PadController vult dit elke
## frame; spelcode leest alleen: Pad.links.x voor sturen, Pad.gas / Pad.rem voor de triggers, Pad.naam() voor teksten.
## Zonder controller of met een menu open staat alles op nul.

const TRIGGER_L := 100      # geen echte knop: voor naam()
const TRIGGER_R := 101
const DPAD := 102
const STICK_L := 103
const STICK_R := 104

static var actief := false          # laatst gebruikte invoer is de controller
static var apparaat := 0
static var links := Vector2.ZERO    # x rechts, y omlaag, dode zone er al af
static var stuur := 0.0             # roer -1..1 uit de linkerstick, exponentiele kromme (stuurkromme)
static var gas := 0.0               # rechter trigger 0..1
static var rem := 0.0               # linker trigger 0..1
static var rennen := false
static var trillen := true
static var muis_vast := false       # muis vangen om rond te kijken (klussen in first person); een menu laat hem weer los
static var toetsen := {}            # standaardtoetsen die de controller nu nagemaakt ingedrukt houdt
static var stijl := "xbox"          # "xbox" | "ps" | "nintendo"

const NAMEN := {
	"xbox": {0: "A", 1: "B", 2: "X", 3: "Y", 4: "View", 6: "Menu", 7: "L3", 8: "R3", 9: "LB", 10: "RB", TRIGGER_L: "LT", TRIGGER_R: "RT"},
	"ps": {0: "Kruisje", 1: "Rondje", 2: "Vierkant", 3: "Driehoek", 4: "Share", 6: "Options", 7: "L3", 8: "R3", 9: "L1", 10: "R1", TRIGGER_L: "L2", TRIGGER_R: "R2"},
	"nintendo": {0: "B", 1: "A", 2: "Y", 3: "X", 4: "−", 6: "+", 7: "L3", 8: "R3", 9: "L", 10: "R", TRIGGER_L: "ZL", TRIGGER_R: "ZR"},
}


## Naam van een knop zoals die op deze controller staat.
static func naam(knop: int) -> String:
	match knop:
		DPAD: return "Pijltjes"
		STICK_L: return "Linkerstick"
		STICK_R: return "Rechterstick"
	return str(NAMEN[stijl].get(knop, "?"))


static func stijl_van(joy_naam: String) -> String:
	var n := joy_naam.to_lower()
	for k: String in ["playstation", "dualsense", "dualshock", "ps3", "ps4", "ps5", "sony"]:
		if n.contains(k):
			return "ps"
	for k: String in ["nintendo", "switch", "joy-con", "joycon"]:
		if n.contains(k):
			return "nintendo"
	return "xbox"


## Dode zone eraf en een zachte kromme, zodat klein sturen ook echt klein is.
static func stick(v: Vector2) -> Vector2:
	const DOOD := 0.18
	var l := v.length()
	if l <= DOOD:
		return Vector2.ZERO
	var r := minf((l - DOOD) / (0.95 - DOOD), 1.0)
	return v / l * pow(r, 1.35)


## Sturen: exponentiele kromme. Rond het midden fijn (25% uitslag = 5% roer, halverwege 18%),
## vol roer pas als je de stick helemaal opzij duwt.
const STUUR_EXPO := 3.0


static func stuurkromme(x: float) -> float:
	const DOOD := 0.12
	var a := absf(x)
	if a <= DOOD:
		return 0.0
	var r := minf((a - DOOD) / (0.95 - DOOD), 1.0)
	return signf(x) * (exp(STUUR_EXPO * r) - 1.0) / (exp(STUUR_EXPO) - 1.0)


static func tril(zwak: float, sterk: float, duur: float) -> void:
	if actief and trillen:
		Input.start_joy_vibration(apparaat, clampf(zwak, 0.0, 1.0), clampf(sterk, 0.0, 1.0), duur)


## Toets in een aanwijzing ("E", "Enter") omzetten naar de knop op de controller.
static func toets(t: String) -> String:
	if t == "Ctrl":
		return naam(TRIGGER_L) if actief else Toetsen.naam("bukken")
	if actief and t in ["E", "Enter"]:
		return naam(JOY_BUTTON_X)
	return Toetsen.naam({"E": "gebruiken", "Enter": "instappen"}[t]) if t in ["E", "Enter"] else t


## Tip met toetsen omzetten naar een tip met controllerknoppen.
static func tekst(t: String) -> String:
	if not actief:
		return Toetsen.tekst(t)
	var x := naam(JOY_BUTTON_X)
	var wiel := naam(JOY_BUTTON_LEFT_STICK) + " vasthouden"
	for r: Array in [
			["9 = losgooien, dan wrikken met W (A/D sturen). Hijs de zeilen met 7 (grootzeil) en 8 (fok).", "%s = losgooien, wrikken en zeilen hijsen." % wiel],
			["Wrik weg met W en stuur met A/D, S = achteruit of afduwen. Op open water: 7 = grootzeil hijsen, 8 = fok hijsen.", "Wrik weg met %s en stuur met de linkerstick, %s = achteruit of afduwen. Op open water: %s = zeilen hijsen." % [naam(TRIGGER_R), naam(TRIGGER_L), wiel]],
			["Wrikken: W = vooruit, S = achteruit, A/D = sturen.", "Wrikken: %s = vooruit, %s = achteruit, linkerstick = sturen." % [naam(TRIGGER_R), naam(TRIGGER_L)]],
			["Houd S ingedrukt: je duwt", "Houd %s ingedrukt: je duwt" % naam(TRIGGER_L)],
			["Houd S ingedrukt om af te duwen.", "Houd %s ingedrukt om af te duwen." % naam(TRIGGER_L)],
			["Strijk de zeilen (7 en 8) en houd S ingedrukt om af te duwen.", "Kies Wrikken in het actiewiel (%s) en houd %s ingedrukt om af te duwen." % [wiel, naam(TRIGGER_L)]],
			["E = motor starten, L = trossen los, W = vooruit, U = stuurhut.", "%s = motor starten, trossen los, stuurhut. %s = vooruit." % [wiel, naam(TRIGGER_R)]],
			["E = motor starten, L = trossen los, W = vooruit.", "%s = motor starten, trossen los. %s = vooruit." % [wiel, naam(TRIGGER_R)]],
			["E = motor starten, W = vooruit, A/D = sturen.", "%s = motor starten, %s = vooruit, linkerstick = sturen." % [wiel, naam(TRIGGER_R)]],
			["in neutraal (Q)", "in neutraal (%s)" % naam(JOY_BUTTON_LEFT_SHOULDER)], ["9 = ", wiel + " = "], ["los met 9", "los met het actiewiel (%s)" % wiel],
			["X = uitleg-pijlen · scrollen = zoomen", "%s = zoomen" % naam(JOY_BUTTON_RIGHT_STICK)],
			["WASD, Shift = rennen, spatie = springen", "linkerstick, %s = rennen" % naam(JOY_BUTTON_B)],
			["(N/M)", "(pijltjes links/rechts)"], ["(S)", "(%s)" % naam(JOY_BUTTON_RIGHT_SHOULDER)], ["(W)", "(%s)" % naam(TRIGGER_R)],
			["(Z)", "(%s)" % naam(JOY_BUTTON_B)], ["(J)", "(pijltje omlaag)"], ["(I)", "(pijltje omhoog)"], ["hoos met L", "hoos (%s, boordpaneel)" % naam(JOY_BUTTON_START)],
			["met Enter", "met " + x], ["Enter bij", x + " bij"], ["Enter =", x + " ="], ["Enter:", x + ":"]]:
		t = t.replace(r[0], r[1])
	return t
