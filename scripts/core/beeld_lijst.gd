class_name BeeldLijst
extends RefCounted
## ALLE beeldinstellingen van het spel op één plek. Een instelling toevoegen of een niveau bijstellen doe je hier.
## Opvragen, wijzigen en bewaren gaat via Grafisch (scripts/core/grafisch.gd). Uitleg: BEELDINSTELLINGEN.md.
##
## Velden per instelling:
##   groep    sleutel uit GROEPEN
##   naam     tekst voor in het menu
##   uitleg   korte uitleg voor in het menu
##   soort    "aanuit" (bool), "keuze" (één van opties) of "schuif" (min, max, stap)
##   opties   alleen bij "keuze": [[waarde, tekst], ...]
##   eenheid  alleen bij "schuif": "%" (waarde 1.0 = 100%), "m", "graden" of ""
##   niveaus  waarde per niveau [Zeer laag, Laag, Normaal, Hoog, Ultra]: verandert mee met het niveau
##   vast     in plaats van niveaus: persoonlijke keuze, het niveau laat hem met rust
##   direct   true: meteen zichtbaar. false: pas na opnieuw laden van de wereld
##   gepland  true: werkt nog niet (ONDERZOEK-BOS.md). Het menu slaat deze over
##   kosten   zwaarte voor de videokaart: 0 = niets, 1 = licht, 2 = merkbaar, 3 = zwaar

const GROEPEN := {
	"scherm": "Scherm",
	"scherpte": "Scherpte en randen",
	"schaduw": "Schaduwen",
	"licht": "Licht",
	"sfeer": "Nevel en gloed",
	"water": "Water",
	"natuur": "Bomen en gras",
	"details": "Details en spiegeling",
	"kleur": "Kleur",
}

const LIJST := {
	# ------------------------------------------------------------ scherm
	"venster": {"groep": "scherm", "naam": "Weergave", "uitleg": "In een venster of op het hele scherm.",
		"soort": "keuze", "opties": [[0, "Venster"], [1, "Volledig scherm"], [2, "Exclusief volledig scherm"]], "vast": 0, "direct": true, "kosten": 0},
	"vsync": {"groep": "scherm", "naam": "Beeld gelijk laten lopen (vsync)", "uitleg": "Voorkomt scheuren in het beeld. Uit geeft iets snellere besturing.",
		"soort": "keuze", "opties": [[0, "Uit"], [1, "Aan"], [2, "Adaptief"], [3, "Snel (mailbox)"]], "vast": 1, "direct": true, "kosten": 0},
	"max_fps": {"groep": "scherm", "naam": "Maximum beelden per seconde", "uitleg": "Een grens houdt je laptop koeler en stiller.",
		"soort": "keuze", "opties": [[0, "Geen grens"], [30, "30"], [60, "60"], [90, "90"], [120, "120"], [144, "144"]], "vast": 0, "direct": true, "kosten": 0},
	"kijkhoek": {"groep": "scherm", "naam": "Kijkhoek", "uitleg": "Groter is meer overzicht, kleiner is meer ingezoomd.",
		"soort": "schuif", "min": 45.0, "max": 90.0, "stap": 1.0, "eenheid": "graden", "vast": 55.0, "direct": true, "kosten": 1},

	# ------------------------------------------------------------ scherpte en randen
	"schaal": {"groep": "scherpte", "naam": "Rendergrootte", "uitleg": "Lager is veel sneller maar minder scherp. Het beste wat je kunt verlagen als het spel hapert.",
		"soort": "schuif", "min": 0.5, "max": 1.5, "stap": 0.05, "eenheid": "%", "niveaus": [0.6, 0.75, 1.0, 1.0, 1.0], "direct": true, "kosten": 3},
	"auto_schaal": {"groep": "scherpte", "naam": "Vlot houden (automatisch)", "uitleg": "Maakt het beeld even iets minder scherp als je videokaart het niet bijhoudt, en weer scherp als het kan.",
		"soort": "aanuit", "vast": true, "direct": true, "kosten": 0},
	"schaalmethode": {"groep": "scherpte", "naam": "Opschalen", "uitleg": "Hoe een beeld met een rendergrootte onder 100% scherp wordt gemaakt. FSR 2 maakt ook randen glad, maar kan sporen achter bewegende dingen geven.",
		"soort": "keuze", "opties": [[0, "Eenvoudig"], [1, "FSR 1"], [2, "FSR 2"]], "niveaus": [1, 1, 1, 1, 1], "direct": true, "kosten": 1},
	"verscherpen": {"groep": "scherpte", "naam": "Verscherpen", "uitleg": "Extra scherpte. Werkt alleen met FSR en een rendergrootte onder 100%.",
		"soort": "schuif", "min": 0.0, "max": 1.0, "stap": 0.05, "eenheid": "%", "vast": 0.6, "direct": true, "kosten": 0},
	"msaa": {"groep": "scherpte", "naam": "Gladde randen (MSAA)", "uitleg": "Mooiste gladde randen voor masten, touwen en boten.",
		"soort": "keuze", "opties": [[0, "Uit"], [1, "2x"], [2, "4x"], [3, "8x"]], "niveaus": [0, 0, 1, 1, 2], "direct": true, "kosten": 2},
	"randfilter": {"groep": "scherpte", "naam": "Randen nabewerken", "uitleg": "Goedkope gladde randen. SMAA is scherper dan FXAA.",
		"soort": "keuze", "opties": [[0, "Uit"], [1, "FXAA"], [2, "SMAA"]], "niveaus": [1, 1, 2, 2, 0], "direct": true, "kosten": 1},
	"taa": {"groep": "scherpte", "naam": "Gladde randen over tijd (TAA)", "uitleg": "Rustiger bladeren en gras, maar kan sporen op het water geven.",
		"soort": "aanuit", "niveaus": [false, false, false, false, false], "direct": true, "kosten": 1},
	"anisotropie": {"groep": "scherpte", "naam": "Scherpe texturen in de verte", "uitleg": "Houdt tegels, steigers en gras scherp als je er schuin op kijkt.",
		"soort": "keuze", "opties": [[0, "Uit"], [1, "2x"], [2, "4x"], [3, "8x"], [4, "16x"]], "niveaus": [1, 2, 2, 2, 2], "direct": true, "kosten": 1},
	"textuur": {"groep": "scherpte", "naam": "Scherpte van texturen", "uitleg": "Lager is sneller op een videokaart met weinig geheugen.",
		"soort": "keuze", "opties": [[1.5, "Laag"], [0.7, "Normaal"], [0.0, "Hoog"]], "niveaus": [1.5, 0.7, 0.0, 0.0, 0.0], "direct": true, "kosten": 1},

	# ------------------------------------------------------------ schaduwen
	"schaduwen": {"groep": "schaduw", "naam": "Schaduwen", "uitleg": "Schaduw van de zon.",
		"soort": "aanuit", "niveaus": [true, true, true, true, true], "direct": true, "kosten": 3},
	"schaduw": {"groep": "schaduw", "naam": "Schaduwscherpte", "uitleg": "Grootte van de schaduwkaart. Hoger geeft fijnere schaduwen.",
		"soort": "keuze", "opties": [[1024, "Laag"], [2048, "Normaal"], [4096, "Hoog"], [8192, "Ultra"]], "niveaus": [1024, 1024, 2048, 4096, 8192], "direct": true, "kosten": 2},
	"schaduw_ver": {"groep": "schaduw", "naam": "Schaduwafstand", "uitleg": "Tot hoe ver je schaduwen ziet. Verder maakt schaduwen dichtbij grover.",
		"soort": "schuif", "min": 30.0, "max": 400.0, "stap": 10.0, "eenheid": "m", "niveaus": [40.0, 60.0, 100.0, 140.0, 140.0], "direct": true, "kosten": 2},
	"schaduw_delen": {"groep": "schaduw", "naam": "Schaduwstappen", "uitleg": "Meer stappen geeft dichtbij scherpere schaduw.",
		"soort": "keuze", "opties": [[0, "1"], [1, "2"], [2, "4"]], "niveaus": [0, 1, 2, 2, 2], "direct": true, "kosten": 2},
	"schaduw_filter": {"groep": "schaduw", "naam": "Zachte schaduwen", "uitleg": "Hoe glad de rand van een schaduw is.",
		"soort": "keuze", "opties": [[0, "Hard"], [1, "Zeer laag"], [2, "Laag"], [3, "Normaal"], [4, "Hoog"], [5, "Ultra"]], "niveaus": [1, 2, 2, 3, 3], "direct": true, "kosten": 2},
	"zongrootte": {"groep": "schaduw", "naam": "Schaduw vervaagt met afstand", "uitleg": "De schaduw van een masttop wordt vager dan die van je voeten, zoals in het echt. 0 is uit.",
		"soort": "schuif", "min": 0.0, "max": 2.0, "stap": 0.1, "eenheid": "graden", "niveaus": [0.0, 0.0, 0.0, 0.0, 0.0], "direct": true, "kosten": 2},

	# ------------------------------------------------------------ licht
	"tijdstip": {"groep": "licht", "naam": "Tijdstip", "uitleg": "Kies het licht op de plas. De wind en de zeilfysica blijven gelijk.",
		"soort": "keuze", "opties": [[0, "Overdag"], [1, "Golden hour"], [2, "Schemering"], [3, "Donker"]], "vast": 1, "direct": true, "kosten": 0},
	"ssao": {"groep": "licht", "naam": "Schaduw in hoeken (SSAO)", "uitleg": "Donkere randjes waar dingen elkaar raken.",
		"soort": "aanuit", "niveaus": [false, false, true, true, true], "direct": true, "kosten": 2},
	"ssil": {"groep": "licht", "naam": "Kleur die weerkaatst (SSIL)", "uitleg": "Een rood zeil geeft een rode gloed op wat ernaast staat.",
		"soort": "aanuit", "niveaus": [false, false, false, false, true], "direct": true, "kosten": 2},
	"ao_kwaliteit": {"groep": "licht", "naam": "Kwaliteit van SSAO en SSIL", "uitleg": "Hoger geeft minder korrel.",
		"soort": "keuze", "opties": [[0, "Zeer laag"], [1, "Laag"], [2, "Normaal"], [3, "Hoog"], [4, "Ultra"]], "niveaus": [0, 2, 2, 2, 2], "direct": true, "kosten": 2},
	"gi": {"groep": "licht", "naam": "Weerkaatst licht (SDFGI)", "uitleg": "Licht dat van muren en gras terugkaatst. Zwaar.",
		"soort": "aanuit", "niveaus": [false, false, false, false, true], "direct": true, "kosten": 3},

	"wolken": {"groep": "licht", "naam": "Fijnheid van de wolken", "uitleg": "Lager is sneller en geeft gladdere wolken.",
		"soort": "keuze", "opties": [[2, "Laag"], [3, "Normaal"], [5, "Hoog"]], "niveaus": [2, 3, 5, 5, 5], "direct": true, "kosten": 1},

	# ------------------------------------------------------------ nevel en gloed
	"nevel": {"groep": "sfeer", "naam": "Nevel in de verte", "uitleg": "Standaard uit (0%), dan zie je de skyline het best. Hoger laat de overkant vervagen.",
		"soort": "schuif", "min": 0.0, "max": 5.0, "stap": 0.1, "eenheid": "%", "vast": 0.0, "direct": true, "kosten": 0},
	"nevel_lucht": {"groep": "sfeer", "naam": "Verte kleurt mee met de lucht", "uitleg": "Verre bomen en water krijgen de kleur van de lucht erachter.",
		"soort": "schuif", "min": 0.0, "max": 1.0, "stap": 0.05, "eenheid": "%", "vast": 0.75, "direct": true, "kosten": 0},
	"mist": {"groep": "sfeer", "naam": "Zonnestralen en mist", "uitleg": "Echte mist waar de zon doorheen schijnt (volumetrisch). Standaard uit.",
		"soort": "aanuit", "niveaus": [false, false, false, false, false], "direct": true, "kosten": 3},
	"mist_dicht": {"groep": "sfeer", "naam": "Dikte van de mist", "uitleg": "Werkt alleen als Zonnestralen en mist aan staat.",
		"soort": "schuif", "min": 0.0, "max": 10.0, "stap": 0.25, "eenheid": "%", "vast": 1.0, "direct": true, "kosten": 0},
	"mist_ver": {"groep": "sfeer", "naam": "Afstand van de mist", "uitleg": "Tot hoe ver de zonnestralen te zien zijn. Verder wordt grover.",
		"soort": "schuif", "min": 60.0, "max": 1000.0, "stap": 20.0, "eenheid": "m", "niveaus": [240.0, 240.0, 240.0, 240.0, 240.0], "direct": true, "kosten": 1},
	"gloed": {"groep": "sfeer", "naam": "Gloed", "uitleg": "Zachte gloed rond fel licht, zoals zon op het water.",
		"soort": "aanuit", "niveaus": [false, true, true, true, true], "direct": true, "kosten": 1},
	"gloed_sterk": {"groep": "sfeer", "naam": "Sterkte van de gloed", "uitleg": "100% is zoals het spel bedoeld is.",
		"soort": "schuif", "min": 0.0, "max": 3.0, "stap": 0.1, "eenheid": "%", "vast": 1.0, "direct": true, "kosten": 0},

	# ------------------------------------------------------------ water
	"waterspiegel": {"groep": "water", "naam": "Weerspiegeling in het water", "uitleg": "Boten, bomen en steigers spiegelen in de plas. Uit: alleen de lucht.",
		"soort": "aanuit", "niveaus": [false, true, true, true, true], "direct": true, "kosten": 3},
	"waterspiegel_schaal": {"groep": "water", "naam": "Scherpte van de weerspiegeling", "uitleg": "Deel van de schermgrootte.",
		"soort": "schuif", "min": 0.2, "max": 1.0, "stap": 0.05, "eenheid": "%", "niveaus": [0.25, 0.35, 0.4, 0.5, 0.5], "direct": true, "kosten": 2},
	"waterspiegel_ver": {"groep": "water", "naam": "Afstand van de weerspiegeling", "uitleg": "Hoe ver weg dingen nog spiegelen.",
		"soort": "keuze", "opties": [[150.0, "150 m"], [400.0, "400 m"], [1000.0, "1 km"], [12000.0, "Alles"]], "niveaus": [400.0, 12000.0, 12000.0, 12000.0, 12000.0], "direct": true, "kosten": 2},
	"golfdetail": {"groep": "water", "naam": "Fijnheid van de golven", "uitleg": "Aantal vakjes in het water rond je boot.",
		"soort": "keuze", "opties": [[100, "Laag"], [160, "Normaal"], [220, "Hoog"], [320, "Ultra"]], "niveaus": [100, 160, 220, 320, 320], "direct": false, "kosten": 1},
	"golfsoort": {"groep": "water", "naam": "Soort golven", "uitleg": "Echt: de golven van de Kralingse Plas. Woest: grote rollende golven met schuimkoppen; de boot voelt ze ook. Alleen als je alleen vaart.",
		"soort": "keuze", "opties": [[0, "Echt"], [1, "Woest"], [2, "Woest: storm"]], "vast": 0, "direct": true, "kosten": 0},
	"watereffecten": {"groep": "water", "naam": "Schuim en rimpels bij woeste golven", "uitleg": "Schuimdraden, rimpels en kleine golfjes in de verte. Lager is sneller.",
		"soort": "keuze", "opties": [[0, "Laag"], [1, "Normaal"], [2, "Hoog"], [3, "Ultra"]], "niveaus": [0, 0, 1, 2, 3], "direct": true, "kosten": 2},
	"bootgolven": {"groep": "water", "naam": "Golven van de boot", "uitleg": "Boeggolf en kielzog (Kelvin-golven), uitgerekend uit de natuurkunde van watergolven. Lager is sneller.",
		"soort": "keuze", "opties": [[0, "Uit"], [128, "Laag"], [192, "Normaal"], [256, "Hoog"]], "niveaus": [128, 128, 192, 192, 256], "direct": false, "kosten": 2},
	"spetters": {"groep": "water", "naam": "Spetters bij de boeg", "uitleg": "Druppels als de boot door een golf slaat.",
		"soort": "aanuit", "niveaus": [false, true, true, true, true], "direct": true, "kosten": 1},
	"windstrepen": {"groep": "water", "naam": "Windstrepen", "uitleg": "Dunne strepen in de lucht die de windrichting laten zien.",
		"soort": "aanuit", "vast": true, "direct": true, "kosten": 0},

	# ------------------------------------------------------------ bomen en gras
	"sprieten": {"groep": "natuur", "naam": "Grassprieten", "uitleg": "Echte sprieten per vierkante meter vlak bij je.",
		"soort": "keuze", "opties": [[0, "Uit"], [1800, "Laag"], [5200, "Hoog"], [11000, "Ultra"]], "niveaus": [0, 0, 1800, 5200, 11000], "direct": false, "kosten": 3},
	"gras_ver": {"groep": "natuur", "naam": "Grasafstand", "uitleg": "Tot hoe ver er sprieten staan.",
		"soort": "schuif", "min": 0.0, "max": 120.0, "stap": 5.0, "eenheid": "m", "niveaus": [0.0, 0.0, 24.0, 45.0, 70.0], "direct": false, "kosten": 2},
	"bloemen": {"groep": "natuur", "naam": "Bloemetjes en klaver", "uitleg": "Madeliefjes, paardenbloemen en klaver in het gras. Alleen te zien als er grassprieten zijn.",
		"soort": "aanuit", "niveaus": [false, true, true, true, true], "direct": false, "kosten": 1},
	"bladeren": {"groep": "natuur", "naam": "Bladeren aan de terreinbomen", "uitleg": "Deel van alle bladeren.",
		"soort": "schuif", "min": 0.1, "max": 1.0, "stap": 0.05, "eenheid": "%", "niveaus": [0.15, 0.22, 0.45, 0.75, 1.0], "direct": false, "kosten": 3},
	# --- bos rond de plas: volledige bomen dichtbij, fotokaartjes verder weg (scripts/world/terrein/bos.gd)
	"bos_dichtbij": {"groep": "natuur", "naam": "Volledige bomen om je heen", "uitleg": "Straal rond jou waarin bomen echte takken en losse bladeren hebben. Daarbuiten staan foto's van bomen. 0 is uit.",
		"soort": "schuif", "min": 0.0, "max": 120.0, "stap": 5.0, "eenheid": "m", "niveaus": [0.0, 0.0, 20.0, 30.0, 45.0], "direct": true, "kosten": 3},
	"bos_schaduw": {"groep": "natuur", "naam": "Schaduw van het bos", "uitleg": "De volledige bomen om je heen werpen schaduw op de oever en op elkaar.",
		"soort": "aanuit", "niveaus": [false, false, false, true, true], "direct": true, "kosten": 2},
	"oever_ver": {"groep": "natuur", "naam": "Riet en gras langs de oever", "uitleg": "Tot hoe ver je riet langs de oever ziet. Gras en bloemen staan tot minder dan de helft daarvan.",
		"soort": "schuif", "min": 0.0, "max": 400.0, "stap": 10.0, "eenheid": "m", "niveaus": [80.0, 120.0, 180.0, 260.0, 340.0], "direct": true, "kosten": 2},
	"oever_dicht": {"groep": "natuur", "naam": "Dichtheid van het riet", "uitleg": "Hoeveel riet en gras er per meter oever staat.",
		"soort": "schuif", "min": 0.2, "max": 1.0, "stap": 0.1, "eenheid": "%", "niveaus": [0.3, 0.5, 0.7, 1.0, 1.0], "direct": true, "kosten": 2},
	"ondergroei_ver": {"groep": "natuur", "naam": "Varens en struikjes onder de bomen", "uitleg": "Tot hoe ver er varens, hoog gras en lage struiken op de bosgrond staan. 0 is uit.",
		"soort": "schuif", "min": 0.0, "max": 160.0, "stap": 10.0, "eenheid": "m", "niveaus": [0.0, 30.0, 50.0, 80.0, 120.0], "direct": true, "kosten": 2},
	"dwarrelblad": {"groep": "natuur", "naam": "Dwarrelende blaadjes", "uitleg": "Blaadjes in de wind bij de oever.",
		"soort": "aanuit", "niveaus": [false, false, true, true, true], "direct": true, "kosten": 1, "gepland": true},

	# ------------------------------------------------------------ details en spiegeling
	"detail": {"groep": "details", "naam": "Fijne details", "uitleg": "Reliëf en vuil op muren, tegels en boten.",
		"soort": "aanuit", "niveaus": [false, false, true, true, true], "direct": false, "kosten": 1},
	"modeldetail": {"groep": "details", "naam": "Detail van boten en gebouwen in de verte", "uitleg": "Lager gebruikt eerder een eenvoudiger model.",
		"soort": "keuze", "opties": [[6.0, "Zeer laag"], [3.0, "Laag"], [1.0, "Hoog"]], "niveaus": [6.0, 3.0, 1.0, 1.0, 1.0], "direct": true, "kosten": 2},
	"zicht": {"groep": "details", "naam": "Afstand van kleine dingen", "uitleg": "Tot hoe ver je bolders, lampen en de details van andere zeilers ziet. Boten en boeien blijven altijd zichtbaar.",
		"soort": "schuif", "min": 0.3, "max": 2.0, "stap": 0.1, "eenheid": "%", "niveaus": [0.5, 0.7, 1.0, 1.0, 1.3], "direct": false, "kosten": 1},
	"spiegel": {"groep": "details", "naam": "Spiegeling in de ramen", "uitleg": "De omgeving is te zien in de ramen op het terrein.",
		"soort": "aanuit", "niveaus": [false, false, false, true, true], "direct": false, "kosten": 1},
	"bootspiegel": {"groep": "details", "naam": "Spiegeling in je eigen boot", "uitleg": "Water en oever zijn te zien in de glanzende romp. Zwaar.",
		"soort": "aanuit", "niveaus": [false, false, false, false, true], "direct": false, "kosten": 3},

	# ------------------------------------------------------------ kleur
	"belichting": {"groep": "kleur", "naam": "Belichting", "uitleg": "Hoe licht het hele beeld is.",
		"soort": "schuif", "min": 0.5, "max": 2.0, "stap": 0.05, "eenheid": "%", "vast": 1.0, "direct": true, "kosten": 0},
	"contrast": {"groep": "kleur", "naam": "Contrast", "uitleg": "Verschil tussen licht en donker.",
		"soort": "schuif", "min": 0.7, "max": 1.3, "stap": 0.02, "eenheid": "%", "vast": 1.0, "direct": true, "kosten": 0},
	"verzadiging": {"groep": "kleur", "naam": "Kleurkracht", "uitleg": "0% is zwart-wit.",
		"soort": "schuif", "min": 0.0, "max": 1.5, "stap": 0.05, "eenheid": "%", "vast": 1.0, "direct": true, "kosten": 0},
	"kleurbanden": {"groep": "kleur", "naam": "Strepen in de lucht verminderen", "uitleg": "Maakt kleurovergangen in de lucht gladder.",
		"soort": "aanuit", "vast": false, "direct": true, "kosten": 0},
}
