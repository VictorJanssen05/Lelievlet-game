class_name KlusSpullen
extends RefCounted
## Alles wat in de verfhoek ligt om mee te klussen. De plek in LIJST is ook de cijfertoets (1 t/m 9, dan 0).

const LIJST: Array[String] = ["p80", "p120", "p150", "p240", "ammonia", "water", "rood", "geel", "beige", "lak"]

## id -> [soort, naam, korte naam, kleur]
const INFO := {
	"p80": ["schuur", "Schuurpapier korrel 80 (grof)", "K80", Color(0.42, 0.20, 0.11)],
	"p120": ["schuur", "Schuurpapier korrel 120", "K120", Color(0.58, 0.29, 0.14)],
	"p150": ["schuur", "Schuurpapier korrel 150", "K150", Color(0.70, 0.42, 0.20)],
	"p240": ["schuur", "Schuurpapier korrel 240 (fijn)", "K240", Color(0.80, 0.62, 0.36)],
	"ammonia": ["sop", "Fles ammonia", "Ammonia", Color(0.55, 0.78, 0.62)],
	"water": ["water", "Emmer schoon water met spons", "Water", Color(0.30, 0.58, 0.85)],
	# zelfde kleuren als de romp, het berghout en het dolboord (materials/*.tres)
	"rood": ["verf", "Rode verf (romp)", "Rood", Color(0.36, 0.045, 0.075)],
	"geel": ["verf", "Gele verf (berghout)", "Geel", Color(0.98, 0.72, 0.08)],
	"beige": ["verf", "Beige verf (dolboord)", "Beige", Color(0.74, 0.54, 0.30)],
	"lak": ["verf", "Blanke lak (houtwerk)", "Lak", Color(0.62, 0.36, 0.12)],
}


## Wat je van een korrel mag verwachten.
const KORREL_TIP := {"p80": "Korrel 80: snel, maar er gaat ook goede verf af. Prima op staal.", "p120": "Korrel 120: vlot, met wat minder schade eromheen.",
	"p150": "Korrel 150: rustiger en netjes. Ook goed voor hout.", "p240": "Korrel 240: langzaam, maar er gaat niets extra stuk."}


static func soort(id: String) -> String:
	return str(INFO[id][0]) if INFO.has(id) else ""


static func naam(id: String) -> String:
	return str(INFO[id][1])


static func kort(id: String) -> String:
	return str(INFO[id][2])


static func kleur(id: String) -> Color:
	return INFO[id][3]


static func korrel(id: String) -> int:
	return int(id.substr(1)) if soort(id) == "schuur" else 0
