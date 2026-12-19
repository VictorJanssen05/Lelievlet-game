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
		"uitleg": "Aan de wind op de steiger af en snelheid doseren door zeil te killen/aantrekken. Na aanleggen: zwaard op, eerst fok, dan grootzeil.",
		"opdracht": "Leg gecontroleerd aan op de steiger (hogerwal)."},
	{"id": "M12", "groep": "Aanleggen", "wsa": "WSA 3", "naam": "Lagerwal: Voor top en takel", "speelbaar": true,
		"uitleg": "Bovenwinds grootzeil strijken, op fok bak naar de wal, vlak ervoor fok strijken, dwars draaien en afstoppen met afstoplijn.",
		"opdracht": "Leg gecontroleerd aan op de steiger (lagerwal)."},
	{"id": "M14", "groep": "Veiligheid", "wsa": "WSA 3", "naam": "Man over boord (9-stappenplan)", "speelbaar": true,
		"uitleg": "Roep, wijs, 4-5 bootlengtes voor de wind zonder gijp, oploeven + dwarspeiling, overstag, loefzijde binnenhalen en bijliggen.",
		"opdracht": "Kom rustig langszij de dummy drenkeling (aan loef)."},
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
