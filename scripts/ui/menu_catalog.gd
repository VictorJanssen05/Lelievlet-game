class_name MenuCatalog
extends RefCounted
## Wat het hoofdmenu laat zien onder "Parkoers varen" en "CWO-oefenen" (WP-1.1).
## Voorlopige, ingebouwde lijst uit GAMEPLAN.md §3.2 en §4.2. Zodra WP-2.x / WP-3.x `data/manoeuvres/*.json`
## en `data/courses/*.json` maken, kan het menu die bestanden lezen in plaats van deze lijst.
## "speelbaar": true = je kunt nu al gaan oefenen (vrij varen met de opdracht in beeld, nog zonder automatische controle).

const WIND_BFT: Array[String] = ["2 Bft (zwak)", "3 Bft (matig)", "4 Bft (vrij krachtig)", "5 Bft (krachtig)", "6 Bft (stevig)"]

const MANOEUVRES: Array[Dictionary] = [
	{"id": "M06", "groep": "Wenden", "wsa": "WSA 2", "naam": "Overstag gaan", "speelbaar": true,
		"uitleg": "Klaar om te wenden? -> Ree, fok los (10-15 cm) -> Fok bak -> Fok over (killend bij) -> Fok aan.",
		"opdracht": "Ga overstag zonder stil te vallen."},
	{"id": "M07", "groep": "Wenden", "wsa": "WSA 2", "naam": "Gecontroleerd gijpen", "speelbaar": true,
		"uitleg": "Stuurman aan lij, helmstok onder oksel, fok bak, iets binnen de wind, twee handen aan het zeil, direct vieren!",
		"opdracht": "Gijp zonder dat de giek hard overslaat (klapgijp)."},
	{"id": "M11", "groep": "Aanleggen", "wsa": "WSA 2", "naam": "Hogerwal: Sliplanding", "speelbaar": true,
		"uitleg": "Steiger loodrecht op de wind: rechte aan-de-windse lijn (hoek 30°, TWA 60°), killend bij remmen, aanspringen, klein boogje tot punt in de wind.",
		"opdracht": "Leg met een sliplanding stil met de punt in de wind aan de steiger."},
	{"id": "M12", "groep": "Aanleggen", "wsa": "WSA 3", "naam": "Lagerwal: Aanleggen zonder zeilen", "speelbaar": true,
		"uitleg": "Halve wind langs steiger → 10° van de wind grootzeil strijken (7) → fok bak naar voor de wind → fok strijken (8) → dobberen & roer plat remmen!",
		"opdracht": "Strijk bovenwinds en dobber zonder zeilen zacht naar de steiger."},
	{"id": "M14", "groep": "Veiligheid", "wsa": "WSA 3", "naam": "Man over boord (3 fasen)", "speelbaar": true,
		"uitleg": "Fok bak + loefgewicht + grootzeil los + roer plat naar voor de wind (4-5 lengtes) → oploeven & dwarspeiling → overstag & aanspringen → killend bij aan loef oppakken.",
		"opdracht": "Kom met een rustige aan-de-windse aanloop stil naast de drenkeling (aan loef achter zijstag)."},
]

## Korte namen voor op de knoppen; de volledige naam staat in de les zelf.
const KORT := {"M01": "De vlet leren kennen", "M02": "Waar komt de wind vandaan?", "M03": "De 5 koersen", "M04": "Oploeven en afvallen",
	"M05": "Zeilen goed zetten", "M20": "Waarom de boot draait", "M06": "Overstag gaan", "M07": "Gijpen", "M08": "Opkruisen",
	"M09": "Opstoppen", "M10": "Even stilliggen", "M19": "Stormrondje", "M11": "Hogerwal: sliplanding", "M12": "Lagerwal: zonder zeilen",
	"M13": "Wegvaren", "M17": "Hogerwal: opschieter", "M18": "Hogerwal: wanneer overstag?", "M14": "Man over boord",
	"M15": "Harde wind en hozen", "M21": "Afmeren en grote schepen", "M16": "Voorrang"}

## De knoppen onder Leren: categorie in de les, naam, plaatje.
const LES_KNOPPEN: Array[Array] = [["Basis", "De basis", "kompas"], ["Wenden", "Sturen en wenden", "bocht"], ["Wal", "Aanleggen", "steiger"],
	["Veiligheid", "Veilig varen", "boei"], ["Verkeer", "Voorrang", "voorrang"]]

## De knoppen onder Parkoersen: niveau, naam, aantal sterren (0 = geen). Een niveau zonder banen staat er niet bij.
const NIVEAUS: Array[Array] = [[1, "Eerste banen", 1], [2, "Aanleggen", 2], [3, "Smal water", 3], [4, "Stromend water", 4], [5, "Druk water", 5],
	[9, "Zelfgemaakt", 0], [0, "Uitproberen", 0]]

const WIND_KORT: Array[String] = ["Weinig (2)", "Gewoon (3)", "Flink (4)", "Hard (5)", "Heel hard (6)"]


static func wind_kort() -> Array:
	return range(WIND_KORT.size()).map(func(i: int) -> Array: return [i, WIND_KORT[i]])


static func kaarten() -> Array:
	return Kaart.LIJST.keys().map(func(id: String) -> Array: return [id, Kaart.LIJST[id]["naam"]])


static func richting_kort() -> Array:
	return range(8).map(func(i: int) -> Array: return [i, str(Boordpaneel.RICHTINGEN[i]).capitalize()])


## Lessen in een categorie, de kernmanoeuvres eerst: [{id, naam, uitleg, ...}].
static func lessen(categorie: String) -> Array[Dictionary]:
	var uit: Array[Dictionary] = []
	for m in MANOEUVRES:
		if m["speelbaar"] and str(DemoAutopilot.load_manoeuvre(m["id"]).get("categorie", "")) == categorie:
			uit.append(m)
	for groep in LES_GROEPEN:
		if groep[0] == categorie:
			uit.append_array(extra_lessen().filter(func(l: Dictionary) -> bool: return l["groep"] == groep[1]))
	return uit


## Volgorde en kopjes van de overige lessen (theorie en extra oefeningen); de lessen zelf komen uit data/manoeuvres/.
const LES_GROEPEN: Array[Array] = [["Basis", "Basis"], ["Wenden", "Koers en wenden"], ["Wal", "Aanleggen en wegvaren"], ["Veiligheid", "Veiligheid"], ["Verkeer", "Voorrang"]]


## Alle lessen die niet bij de vijf kernmanoeuvres staan: [{id, naam, uitleg, groep}] op volgorde van groep en nummer.
static func extra_lessen() -> Array[Dictionary]:
	var kern := MANOEUVRES.map(func(m: Dictionary) -> String: return m["id"])
	var uit: Array[Dictionary] = []
	for groep in LES_GROEPEN:
		for id: String in DemoAutopilot.list_manoeuvre_ids():
			var les := DemoAutopilot.load_manoeuvre(id)
			if id not in kern and str(les.get("categorie", "")) == groep[0]:
				uit.append({"id": id, "naam": str(les["titel"]), "uitleg": str(les["korte_uitleg"]), "groep": groep[1]})
	return uit


const TIERS: Array[Dictionary] = [
	{"naam": "Tier 1: Basis (CWO 1)", "parkoersen": ["Eerste rak over de plas", "Oploeven & afvallen slalom", "Opkruisen naar de loefboei", "Veilig gijpen & finish"]},
	{"naam": "Tier 2: Aanleggen & precisie", "parkoersen": ["Aanleggen aan hoger wal", "Aanleggen aan lager wal", "Afvaren vanaf lager wal", "Man-over-boord reddingsactie"]},
	{"naam": "Tier 3: Nauw vaarwater", "parkoersen": ["De smalle vaargeul", "Korte slagen", "Steigerlabyrint & havenuitgang"]},
	{"naam": "Tier 4: Stromend water", "parkoersen": ["De stromende rivier oversteken", "Stroom mee, stroom tegen", "Aanleggen op stromend water", "De stromende geul & kribben"]},
	{"naam": "Tier 5: BPR & druk vaarwater", "parkoersen": ["Bakboord vs. stuurboord", "Loef wijkt voor lij & inhalen", "Drukke vaargeul", "Eindexamen: zondagmiddag op de plas"]},
]

## Wedstrijdzeilen (GAMEPLAN.md §6.1 / Fase 7): WedstrijdBaan legt de boeien, WedstrijdMode regelt de race.
const RACES: Array[Dictionary] = [
	{"id": "R-UPDOWN", "kort": "Heen en terug, 2 rondes.", "naam": "Up-and-down", "speelbaar": true, "aftellen": 30.0,
		"uitleg": "Kruisen naar de loefboei, voor de wind terug naar de lijboei. 2 rondes.",
		"opdracht": "Blijf achter de startlijn tot de toeter. Houd alle boeien links van je."},
	{"id": "R-DRIEHOEK", "kort": "Een grote driehoek.", "naam": "Olympische driehoek", "speelbaar": true, "aftellen": 30.0,
		"uitleg": "Kruisen naar de loefboei, over de gijpboei naar de lijboei en kruisen naar de finish.",
		"opdracht": "Blijf achter de startlijn tot de toeter. Houd alle boeien links van je."},
	{"id": "R-PLAS", "kort": "Zes boeien, de hele plas rond.", "naam": "Rondje Kralingse Plas", "speelbaar": true, "aftellen": 30.0,
		"uitleg": "Lange baan van zes boeien over de hele plas, met elke koers een keer.",
		"opdracht": "Blijf achter de startlijn tot de toeter. Houd alle boeien links van je."},
]
