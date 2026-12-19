class_name MenuCatalog
extends RefCounted
## Wat het hoofdmenu laat zien onder "Parkoers varen" en "CWO-oefenen" (WP-1.1).
## Voorlopige, ingebouwde lijst uit GAMEPLAN.md §3.2 en §4.2. Zodra WP-2.x / WP-3.x `data/manoeuvres/*.json`
## en `data/courses/*.json` maken, kan het menu die bestanden lezen in plaats van deze lijst.
## "speelbaar": true = je kunt nu al gaan oefenen (vrij varen met de opdracht in beeld, nog zonder automatische controle).

const WIND_BFT: Array[String] = ["2 Bft (zwak)", "3 Bft (matig)", "4 Bft (vrij krachtig)", "5 Bft (krachtig)", "6 Bft (stevig)"]

const MANOEUVRES: Array[Dictionary] = [
	{"id": "M01", "groep": "Basis", "naam": "De lelievlet verkennen", "speelbaar": false,
		"uitleg": "Een rondleiding langs romp, mast, giek, gaffel, zeilen, schoten, zwaard en helmstok.",
		"opdracht": "Wijs 5 onderdelen aan."},
	{"id": "M02", "groep": "Basis", "naam": "Wind & schijnbare wind", "speelbaar": true,
		"uitleg": "Kijk naar de windvaan en de rimpels op het water. Als je harder vaart, draait de wind die je voelt naar voren.",
		"opdracht": "Draai de boot rond en zoek steeds waar de ware en de schijnbare wind vandaan komen."},
	{"id": "M03", "groep": "Basis", "naam": "De 5 zeilkoersen", "speelbaar": true,
		"uitleg": "In de wind, aan de wind, halve wind, ruime wind en voor de wind. Bij elke koers hoort een andere schootstand.",
		"opdracht": "Zeil op elke koers 5 seconden rustig met de juiste schootstand (W/S en Q/E)."},
	{"id": "M04", "groep": "Basis", "naam": "Oploeven & afvallen", "speelbaar": true,
		"uitleg": "Helmstok naar lij = oploeven (naar de wind toe). Helmstok naar loef = afvallen (van de wind af). Laat de zeilen meebewegen.",
		"opdracht": "Wissel een paar keer soepel tussen aan de wind en ruime wind."},
	{"id": "M05", "groep": "Basis", "naam": "Zeiltrim & wolletjes", "speelbaar": true,
		"uitleg": "Klapperen = te ver gevierd, overtrokken = te strak. Goed getrimd stromen de wolletjes aan beide kanten mooi mee.",
		"opdracht": "Houd de wolletjes 10 seconden aan beide kanten netjes achteruit wapperen."},
	{"id": "M06", "groep": "Wenden", "naam": "Overstag gaan", "speelbaar": true,
		"uitleg": "Eerst vaart maken. \"Klaar om te wenden?\" ... \"Ree!\" Rustig roer, door de wind, en de fok aan de andere kant aanhalen.",
		"opdracht": "Ga overstag zonder stil te vallen (snelheid blijft boven 1 knoop)."},
	{"id": "M07", "groep": "Wenden", "naam": "Gecontroleerd gijpen", "speelbaar": true,
		"uitleg": "Voor de wind de grootschoot inhalen, rustig sturen tot de giek overkomt, daarna weer vieren. Zo voorkom je een klapgijp!",
		"opdracht": "Gijp een paar keer zonder dat de giek hard overslaat."},
	{"id": "M08", "groep": "Wenden", "naam": "Opkruisen", "speelbaar": true,
		"uitleg": "Recht tegen de wind in kan niet. Je zigzagt met slagen aan de wind naar een punt bovenwinds.",
		"opdracht": "Kruis op naar een punt recht in de wind, met zo min mogelijk wendingen."},
	{"id": "M09", "groep": "Wenden", "naam": "Opstoppen", "speelbaar": true,
		"uitleg": "Draai in de wind en laat de schoten los. De boot glijdt nog even door en stopt dan.",
		"opdracht": "Kom vanuit volle vaart zo snel mogelijk tot stilstand."},
	{"id": "M10", "groep": "Wenden", "naam": "Bijliggen", "speelbaar": true,
		"uitleg": "Fok bak (F), grootschoot los en het roer naar lij. De boot blijft dan rustig liggen.",
		"opdracht": "Lig 8 seconden stil bij (langzamer dan 0,6 knoop)."},
	{"id": "M11", "groep": "Wal", "naam": "Aanleggen aan hoger wal", "speelbaar": true,
		"uitleg": "De wind waait van de wal af. Kom onder een hoek aan, loef op tijd op en schiet in de wind uit naast de steiger.",
		"opdracht": "Leg rustig aan bij de steiger van Maasgroep 18."},
	{"id": "M12", "groep": "Wal", "naam": "Aanleggen aan lager wal", "speelbaar": true,
		"uitleg": "De wind waait naar de wal toe: pas op! Haal op tijd de vaart eruit en laat de zeilen helemaal los.",
		"opdracht": "Leg aan zonder hard tegen de steiger te botsen."},
	{"id": "M13", "groep": "Wal", "naam": "Afvaren", "speelbaar": true,
		"uitleg": "Bij hoger wal rustig afvallen. Bij lager wal eerst ruimte maken, fok bak en de boeg vrij sturen.",
		"opdracht": "Vaar 20 meter vrij van de steiger zonder de wal te raken."},
	{"id": "M14", "groep": "Veiligheid", "naam": "Man over boord", "speelbaar": false,
		"uitleg": "Blijf de drenkeling aanwijzen, vaar een halve-windkoers weg en kom met weinig vaart naast hem terug.",
		"opdracht": "Kom langzamer dan 0,5 m/s bij de MOB-pop."},
	{"id": "M15", "groep": "Veiligheid", "naam": "Helling, vollopen & hozen", "speelbaar": true,
		"uitleg": "Uitzitten, schoot vieren in een vlaag en hozen met L als er water in de boot staat.",
		"opdracht": "Zet de wind op 5 Bft en blijf overeind. Hoos leeg als je water maakt."},
	{"id": "M16", "groep": "Verkeer", "naam": "Voorrangsregels (BPR)", "speelbaar": false,
		"uitleg": "Stuurboordwal, klein voor groot, bakboord- en stuurboordboeg, loef wijkt voor lij en oplopen.",
		"opdracht": "Los 5 kruisingen goed op."},
]

const TIERS: Array[Dictionary] = [
	{"naam": "Tier 1: Basis (CWO 1)", "parkoersen": ["Eerste rak over de plas", "Oploeven & afvallen slalom", "Opkruisen naar de loefboei", "Veilig gijpen & finish"]},
	{"naam": "Tier 2: Aanleggen & precisie", "parkoersen": ["Aanleggen aan hoger wal", "Aanleggen aan lager wal", "Afvaren vanaf lager wal", "Man-over-boord reddingsactie"]},
	{"naam": "Tier 3: Nauw vaarwater", "parkoersen": ["De smalle vaargeul", "Korte slagen", "Steigerlabyrint & havenuitgang"]},
	{"naam": "Tier 4: Stromend water", "parkoersen": ["De stromende rivier oversteken", "Stroom mee, stroom tegen", "Aanleggen op stromend water", "De stromende geul & kribben"]},
	{"naam": "Tier 5: BPR & druk vaarwater", "parkoersen": ["Bakboord vs. stuurboord", "Loef wijkt voor lij & inhalen", "Drukke vaargeul", "Eindexamen: zondagmiddag op de plas"]},
]

## Wedstrijdzeilen (GAMEPLAN.md §6.1 / Fase 7). Nu: aftellen + wedstrijdklok, nog zonder boeien en tegenstanders.
const RACES: Array[Dictionary] = [
	{"id": "R-UPDOWN", "naam": "Up-and-down", "speelbaar": true, "aftellen": 30.0,
		"uitleg": "Kruisen naar de loefboei, voor de wind terug naar de lijboei. 2 rondes.",
		"opdracht": "Wacht het aftellen af en ga pas op de toeter van start."},
	{"id": "R-DRIEHOEK", "naam": "Olympische driehoek", "speelbaar": true, "aftellen": 30.0,
		"uitleg": "Kruisrak, ruim rak, voor de wind en weer een kruisrak.",
		"opdracht": "Wacht het aftellen af en ga pas op de toeter van start."},
	{"id": "R-PLAS", "naam": "Rondje Kralingse Plas", "speelbaar": true, "aftellen": 30.0,
		"uitleg": "Lange baan langs de molens, eilandjes en windschaduw.",
		"opdracht": "Wacht het aftellen af en ga pas op de toeter van start."},
]

const RACE_OPPONENTS: Array[Dictionary] = [
	{"naam": "Tegen AI-vletten", "uitleg": "3 computer-vletten op echte fysica (WP-7.2 en WP-7.3)."},
	{"naam": "Tegen de snelste tijd (ghost)", "uitleg": "Race tegen het baanrecord (WP-6.3)."},
	{"naam": "Met vrienden (LAN of online)", "uitleg": "Samen op het water in het clubhuis of via een kamercode (Fase 8)."},
]
