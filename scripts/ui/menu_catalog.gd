class_name MenuCatalog
extends RefCounted
## Wat het hoofdmenu laat zien onder "Parkoers varen" en "CWO-oefenen" (WP-1.1).
## Voorlopige, ingebouwde lijst uit GAMEPLAN.md §3.2 en §4.2. Zodra WP-2.x / WP-3.x `data/manoeuvres/*.json`
## en `data/courses/*.json` maken, kan het menu die bestanden lezen in plaats van deze lijst.
## "speelbaar": true = je kunt nu al gaan oefenen (vrij varen met de opdracht in beeld, nog zonder automatische controle).

const WIND_BFT: Array[String] = ["2 Bft (zwak)", "3 Bft (matig)", "4 Bft (vrij krachtig)", "5 Bft (krachtig)", "6 Bft (stevig)"]

const MANOEUVRES: Array[Dictionary] = [
	{"id": "M01", "groep": "Basis", "wsa": "WSA 1", "naam": "De lelievlet verkennen", "speelbaar": true,
		"uitleg": "Een rondleiding langs casco, vlonders, doft, mast, mastkoker, giek, gaffel, zeilen, schoten, zwaard en helmstok.",
		"opdracht": "Wijs 5 onderdelen aan (of open het 3D Bootonderdelen-Lab hierboven!)."},
	{"id": "M02", "groep": "Basis", "wsa": "WSA 1", "naam": "Wind & schijnbare wind", "speelbaar": true,
		"uitleg": "Kijk naar de windvaan en de rimpels op het water. Als je harder vaart, draait de wind die je voelt naar voren.",
		"opdracht": "Draai de boot rond en zoek steeds waar de ware en de schijnbare wind vandaan komen."},
	{"id": "M03", "groep": "Basis", "wsa": "WSA 1", "naam": "De 5 zeilkoersen", "speelbaar": true,
		"uitleg": "In de wind, aan de wind, halve wind, ruime wind en voor de wind (incl. fok te loevert!).",
		"opdracht": "Zeil op elke koers 5 seconden rustig met de juiste schootstand (W/S en Q/E)."},
	{"id": "M04", "groep": "Basis", "wsa": "WSA 1", "naam": "Oploeven & afvallen", "speelbaar": true,
		"uitleg": "Helmstok naar lij = oploeven (naar de wind toe). Helmstok naar loef = afvallen (van de wind af). Laat de zeilen meebewegen.",
		"opdracht": "Wissel een paar keer soepel tussen aan de wind en ruime wind."},
	{"id": "M05", "groep": "Basis", "wsa": "WSA 2", "naam": "Zeiltrim, killen & wolletjes", "speelbaar": true,
		"uitleg": "Killen = te ver gevierd, knijpen = te scherp, overtrokken = te strak. Doorzetten, vieren en wolletjes groen houden.",
		"opdracht": "Houd de wolletjes 10 seconden aan beide kanten netjes achteruit wapperen."},
	{"id": "M20", "groep": "Basis", "wsa": "WSA 3", "naam": "Koppels, krachten & roer", "speelbaar": true,
		"uitleg": "Zeilpunt vs. lateraalpunt (loef-/lijgierig), waarom een boot schuin gaat en roerhoek 25°/45°/80°.",
		"opdracht": "Houd een goede balans en trim zonder onnodig veel roer te geven."},
	{"id": "M06", "groep": "Wenden", "wsa": "WSA 2", "naam": "Overstag gaan", "speelbaar": true,
		"uitleg": "Klaar om te wenden? -> Ree, fok los (10-15 cm) -> Fok bak -> Fok over (killend bij) -> Fok aan.",
		"opdracht": "Ga overstag zonder stil te vallen."},
	{"id": "M07", "groep": "Wenden", "wsa": "WSA 2", "naam": "Gecontroleerd gijpen", "speelbaar": true,
		"uitleg": "Stuurman aan lij, helmstok onder oksel, fok bak, iets binnen de wind, twee handen aan het zeil, direct vieren!",
		"opdracht": "Gijp zonder dat de giek hard overslaat (klapgijp)."},
	{"id": "M19", "groep": "Wenden", "wsa": "WSA 2", "naam": "Gijp vermijden: stormrondje", "speelbaar": true,
		"uitleg": "Bij harde wind geen gijp: rustig oploeven tot aan de wind, overstag op een rustig moment en weer afvallen.",
		"opdracht": "Maak een veilig stormrondje bij 5 Bft."},
	{"id": "M08", "groep": "Wenden", "wsa": "WSA 2", "naam": "Opkruisen (lange/korte slag)", "speelbaar": true,
		"uitleg": "Recht tegen de wind in kan niet. Zigzag aan de wind met lange slag (hoogte) en korte slag (snelheid).",
		"opdracht": "Kruis op naar een punt recht in de wind."},
	{"id": "M09", "groep": "Wenden", "wsa": "WSA 2", "naam": "Opstoppen", "speelbaar": true,
		"uitleg": "Draai in de wind en laat de schoten los. De boot glijdt nog even door en stopt dan.",
		"opdracht": "Kom vanuit volle vaart zo snel mogelijk tot stilstand."},
	{"id": "M10", "groep": "Wenden", "wsa": "WSA 3", "naam": "Bijliggen", "speelbaar": true,
		"uitleg": "Fok bak (F), grootschoot los en het roer plat van je af. De boot blijft dan rustig liggen.",
		"opdracht": "Lig rustig bij (langzamer dan 0,6 knoop)."},
	{"id": "M11", "groep": "Wal", "wsa": "WSA 2", "naam": "Hogerwal: Sliplanding", "speelbaar": true,
		"uitleg": "Aan de wind naderen en snelheid doseren door zeil te killen/aantrekken. Na aanleggen: zwaard op, eerst fok, dan grootzeil.",
		"opdracht": "Kom gecontroleerd aan de wind aan zonder in de wind op te loeven."},
	{"id": "M17", "groep": "Wal", "wsa": "WSA 2", "naam": "Hogerwal: Opschieter", "speelbaar": true,
		"uitleg": "Minder gecontroleerd dan een sliplanding, maar handig in smal water: op tijd in de wind oploeven en uitglijden.",
		"opdracht": "Stop met een opschieter in de wind."},
	{"id": "M18", "groep": "Wal", "wsa": "WSA 3", "naam": "Hogerwal: Aan-de-windse gebied", "speelbaar": true,
		"uitleg": "De 4 posities en dwarspeiling: wanneer ga je overstag zodat je precies op je aanlegplek uitkomt?",
		"opdracht": "Kies het juiste moment in het groene gebied en ga overstag."},
	{"id": "M12", "groep": "Wal", "wsa": "WSA 3", "naam": "Lagerwal: Voor top en takel", "speelbaar": true,
		"uitleg": "Bovenwinds grootzeil strijken, op fok bak naar de wal, vlak ervoor fok strijken, dwars draaien en afstoppen met afstoplijn.",
		"opdracht": "Strijk bovenwinds en nader gecontroleerd zonder harde klap."},
	{"id": "M13", "groep": "Wal", "wsa": "WSA 3", "naam": "Afvaren (deinzen & fok bak)", "speelbaar": true,
		"uitleg": "Hogerwal: recht achteruit afduwen, averechtse roerwerking + fok bak. Lagerwal: voorspring of vaarboom.",
		"opdracht": "Vaar vrij van de steiger zonder de wal te raken."},
	{"id": "M14", "groep": "Veiligheid", "wsa": "WSA 3", "naam": "Man over boord (9-stappenplan)", "speelbaar": true,
		"uitleg": "Roep, wijs, 4-5 bootlengtes voor de wind zonder gijp, oploeven + dwarspeiling, overstag, loefzijde binnenhalen en bijliggen.",
		"opdracht": "Kom rustig langszij met de drenkeling aan loef."},
	{"id": "M15", "groep": "Veiligheid", "wsa": "WSA 3", "naam": "Helling, reven, onweer & hozen", "speelbaar": true,
		"uitleg": "Uitzitten, vieren in vlaag, hozen (L), rolrif/bindrif, reddingsvest-eisen en onweer (sec / 3 = km).",
		"opdracht": "Blijf overeind bij 5 Bft en hoos leeg als je water maakt."},
	{"id": "M21", "groep": "Veiligheid", "wsa": "WSA 3", "naam": "Afmeren, peilingen & grote schepen", "speelbaar": true,
		"uitleg": "3 landvasten (incl. spring, eerst loefkant!), achtergrond-/aanvaringspeiling, dode hoek en zuiging van grote schepen.",
		"opdracht": "Los de 4 vragen over afmeren, peilingen en grote schepen op."},
	{"id": "M16", "groep": "Verkeer", "wsa": "WSA 3", "naam": "Voorrangsregels (BPR)", "speelbaar": true,
		"uitleg": "Rangorde 0-6: goed zeemanschap, stuurboordwal, hoofdvaarwater, groot, zeil/spier/motor, BB/SB-zeil, loef/lij.",
		"opdracht": "Los 7 BPR-kruisingen goed op."},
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
