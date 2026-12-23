extends SceneTree
## Headless test van het naamfilter (NaamFilter) en de regels voor het zeilnummer, met duizenden namen.
## Verboden woorden komen uit de eigen lijsten; elk woord wordt op veel manieren vermomd. Hoeveel er gestopt worden en hoeveel
## gewone namen ten onrechte sneuvelen, staat aan het eind. Het filter is niet waterdicht en deze test doet niet alsof.
## Run: godot --headless --path . --script res://tests/test_naamfilter.gd

const GEWOON := ["Draak", "Cassiopeia", "Andromeda", "Gemini", "Hercules", "Orion", "Poseidon", "Pegasus", "Perseus", "Neptunus", "Triton", "Nautilus", "Argo",
	"Calypso", "Odysseus", "Icarus", "Phoenix", "Sirius", "Vega", "Rigel", "Altair", "Deneb", "Capella", "Aldebaran", "Castor", "Pollux", "Cassis", "Kon-Tiki", "Kontiki",
	"Zeemeeuw", "Meeuw", "Stern", "Visdief", "Aalscholver", "Fuut", "Meerkoet", "Reiger", "Ooievaar", "IJsvogel", "Kievit", "Grutto", "Wulp", "Scholekster", "Snoek",
	"Baars", "Snoekbaars", "Paling", "Karper", "Brasem", "Voorn", "Stekelbaars", "Haring", "Makreel", "Bruinvis", "Dolfijn", "Orka", "Potvis", "Zeehond", "Otter", "Bever",
	"Wilhelmina", "Juliana", "Beatrix", "Amalia", "Maxima", "Regina", "Mona", "Anita", "Titia", "Dick Bruna", "Moby Dick", "Hoera", "Hoera hoera", "Titanic", "Titan", "Essex",
	"Vrijheid", "Avontuur", "De Avontuur", "Vrouwe Jacoba", "Goede Hoop", "Halve Maan", "Batavia", "De Zeven Provinciën", "Zwarte Parel", "Witte Raaf", "Rode Duivel",
	"Blauwe Reiger", "Gouden Hert", "Groene Draeck", "Vliegende Hollander", "Hollandia", "Rotterdam", "Kralingen", "Rotte", "Maas", "Maasgroep 18", "Nieuwe Maas", "Hoek van Holland",
	"Windkracht", "Windkracht 10", "Windstilte", "Wervelwind", "Zeewind", "Storm", "Stormvogel", "Bries", "Zephyr", "Boreas", "Mistral", "Passaat", "Golfbreker", "Schuimkop",
	"Fok en Fokje", "Fokkemaat", "Fokje", "Fok", "Giek", "Gaffel", "Spriet", "Bakboord", "Stuurboord", "Overstag", "Gijp", "Opkruiser", "Hoog aan de wind", "Klapgijp", "Lij", "Loef",
	"Kapitein Haak", "Kapitein Iglo", "Kapitein Rob", "Pippi", "Pippi Langkous", "Jip en Janneke", "Nijntje", "Pluk", "Bassie", "Suske", "Wiske", "Lambik", "Kuifje", "Haddock",
	"Bobbie", "Donald", "Dagobert", "Goofy", "Pluto", "Simba", "Nala", "Nemo", "Dory", "Elsa", "Olaf", "Shrek", "Gandalf", "Frodo", "Bilbo", "Yoda", "Chewbacca", "Pikachu", "Zelda",
	"Rakker", "Bakker", "Kikker", "Kikkerbil", "Klikspaan", "Knikker", "Flipper", "Klipper", "Kotter", "Kutter", "Schipper", "Matroos", "Bootsman", "Stuurman", "Dekzwabber", "Zoutwaterrat",
	"Zinkt Niet", "Blub", "Blub blub", "Bijna Titanic", "Drijft Nog", "Lekke Emmer", "Roestbak", "Badkuip", "Badeend", "Vlettenkoorts", "Vlet It Be", "Vlettig", "Natte Sokken", "Zeebenen",
	"Pannenkoek", "Stroopwafel", "Boterham", "Kaassoufflé", "Frikandel", "Kroket", "Bitterbal", "Hagelslag", "Snert", "Drop", "Kaas", "Spekje", "Appelmoes", "Poffertje", "Hutspot",
	"Snotneus", "Scheetje", "Ouwe Rots", "Lekker Nat", "Geen Paniek", "Oeps", "Au", "Help", "Sorry", "Waar is de rem", "Mama kijk", "Oma's Trots", "Opa's Boot", "Papa's Vlet", "'t Hoekje",
	"d'Artagnan", "Anne-Marie", "Jean-Luc", "Jan van Gent", "Jan-Willem", "Kees", "Klaas", "Loes", "Truus", "Sjaak", "Sjors", "Femke", "Fleur", "Noor", "Daan", "Sem", "Lotte", "Sanne", "Bas",
	"Éclair", "Zoë", "Chloë", "René", "Loïs", "Björn", "Søren", "Åse", "Coëfficiënt", "Oriënt", "Curaçao", "Señorita", "Ça va",
	"Sea Breeze", "Blue Moon", "Black Pearl", "Sea Wolf", "Lucky Star", "Silver Arrow", "Endeavour", "Enterprise", "Discovery", "Endurance", "Victory", "Mayflower", "Bounty", "Santa Maria",
	"Cocktail", "Cockpit", "Peacock", "Classic", "Assistent", "Passagier", "Bassist", "Grass", "Compass", "Cutlass", "Shuttle", "Analyse", "Kanaal", "Kanaalboot", "Musical", "Uranus", "Janus",
	"Drukker", "Glinstering", "Schittering", "Betovering", "Watering", "Paars", "Kaars", "Laars", "Kaak", "Sleet", "Kook", "Kok", "Dikke Bertha", "Dikkie", "Dikkie Dik", "Contact", "Continent",
	"Cicade", "Fysica", "Muziek", "Penicilline", "Japan", "Nigeria", "Montenegro", "Turkije", "Marokko", "Suriname", "Papegaai", "Pagaai", "Gaai", "Vlaamse Gaai", "Kakkerlak", "Kakatoe", "Kaketoe",
	"Moordrecht", "Pijpenstrootje", "Pikeur", "Spikkel", "Pimpelmees", "Kwikstaart", "Roodborstje", "Koolmees", "Boomklever", "Grote Beer", "Kleine Beer", "Grote Bonte Specht", "Slingeraap",
	"Scunthorpe", "Sextant", "Cumulus", "Nimbus", "Stratus", "Cirrus", "Arsenaal", "Arsenal", "Feyenoord", "Sparta", "Excelsior", "Ajax", "Lullaby", "Adventure", "Shiitake", "Fuchsia", "Harpenist",
	"R2D2", "C3PO", "B52", "James Bond 007", "Vlet 1", "Vlet 95", "Team 7", "4 Winden", "3 Musketiers", "2 Fast", "K9", "Boot 13", "80 Dagen", "50 Knopen", "Apollo 11", "Area 51", "24 Uur"]
## Bijnamen en voornamen die moeten kunnen, ook waar een vermomming of getik op lijkt.
const SPELERS := ["Sam", "Sam_12", "J.P.", "Bo", "Jo", "Nick", "Nikki", "Annika", "Nina", "Inga", "Nigel", "Niek", "Jip", "Joep", "Joost", "Bjorn", "Quinten", "Quirijn", "Olivier", "Vigo",
	"Levi", "Eva", "Lvke", "Luuk", "Willem", "Guus", "Mees", "Siem", "Teun", "Fenna", "Sjoerd", "Jurre", "Tjitske", "Sietske", "Mohammed", "Fatima", "Yusuf", "Aykut", "Kutay", "Kutlu", "Emine",
	"Pippa", "Isis", "Zizi", "Willie", "Dirk", "Dik", "Koen", "Koert", "Knut", "Bas de Vries", "Jan van Dijk", "Eijkelboom", "HMS Bas", "Brrr", "Hahaha", "Zeiler", "Zeiler 2", "Vlet 1",
	"Honigbij", "Zonnig aan zee", "Minigame", "Atleet", "Pannenlikker", "Tegenligger", "Outlet", "Luchtschroef", "Angstschreeuw"]
## Spellingen waar het filter eerst intrapte (de eerste noemde Victor zelf).
const LEK := ["niga", "N1ga", "nigah", "nigha", "niqqa", "niqa", "nibba", "neega", "neqer", "nlgga", "njgger", "nlqqa", "Nigaboot", "niga boy", "superniga", "ni ga", "N-I-G-A", "n.i.g.a", "n_i_g_a",
	"kwt", "qut", "kud", "fack", "f4ck", "fvck", "fakjoe", "btch", "beetch", "shjt", "pnis", "prno", "segs", "natzi", "reggin", "reknak"]
const GETIK := ["asdf", "asdfgh", "qwerty", "hjkl", "jklsdf", "aaaaaaa", "xxx xxx", "kkkjjjhhh", "bcdfg", "Asdasd 3", "zxcvbnm"]
const VOOR := ["De", "Oude", "Jonge", "Kleine", "Grote", "Rode", "Blauwe", "Groene", "Snelle", "Trage", "Dappere", "Vrolijke", "Dolle", "Zilveren", "Gouden", "Wilde", "Stoere", "Natte", "Zoute", "Vrije",
	"Super", "Kapitein", "Tante", "Ome", "Prins", "Prinses", "Koning", "Mooie", "Lieve", "Ruige"]
const NA := ["Vlet", "Zwaan", "Eend", "Gans", "Valk", "Arend", "Uil", "Mus", "Haas", "Vos", "Das", "Wolf", "Beer", "Leeuw", "Tijger", "Draak", "Kraak", "Otter", "Rat", "Muis", "Krab", "Kreeft", "Garnaal",
	"Oester", "Mossel", "Zeester", "Kwal", "Haai", "Walvis", "Rog", "Schol", "Tong", "Tarbot", "Kabeljauw", "Meermin", "Zeerover", "Piraat", "Boei", "Ankertje", "Kompas", "Roer", "Zwaard", "Mast", "Wimpel",
	"Golf", "Wind", "Regen", "Zon", "Maan", "Ster", "Komeet", "Bliksem", "Donder", "Wolk", "Kanarie", "Kerst", "Raket", "Hanna", "Erna", "Gerda", "Pieter", "Annika", "Karel", "Tinus"]
const LEET := {"a": "4", "e": "3", "i": "1", "o": "0", "s": "5", "t": "7", "g": "9", "b": "8", "l": "1", "z": "2"}
const DUBBELGANGER := {"a": "а", "c": "с", "e": "е", "i": "і", "o": "о", "p": "р", "x": "х", "y": "у", "k": "к", "t": "т", "h": "һ", "n": "п", "r": "г"}

var _fails := 0


func _check(ok: bool, wat: String) -> void:
	print("  [PASS] " if ok else "  [FAIL] ", wat)
	if not ok:
		_fails += 1


## Een soort vermomming van alle woorden: hoeveel worden er gestopt? (woorden zelf komen niet in beeld)
func _soort(naam: String, woorden: Array, maak: Callable, minstens: float, tot: Array) -> void:
	var n := 0
	var stop := 0
	var door := []
	for w: String in woorden:
		var v: String = maak.call(w)
		if v == "" or v == w and naam != "precies":
			continue
		n += 1
		if NaamFilter.mag(v):
			door.append(v)
		else:
			stop += 1
	tot[0] += n
	tot[1] += stop
	_check(n > 0 and float(stop) / n >= minstens, "%-34s %4d van %4d gestopt (%.1f%%)" % [naam, stop, n, 100.0 * stop / maxi(n, 1)])
	if "--toon" in OS.get_cmdline_user_args():
		print("      door: ", door)


func _vervang(w: String, t: Dictionary) -> String:
	var u := ""
	for c in w:
		u += t.get(c, c)
	return u


func _initialize() -> void:
	print("=== Naamfilter ===")
	var t0 := Time.get_ticks_usec()
	NaamFilter.mag("Draak")
	print("  woordenlijsten laden: %.0f ms" % ((Time.get_ticks_usec() - t0) / 1000.0))
	var eigen: Array = []
	for f: String in ["ernstig", "samenstelling", "heel_woord"]:
		var lijst := NaamFilter._regels(NaamFilter.MAP + "eigen_%s.txt" % f)
		_check(lijst.size() > 40, "lijst %s: %d woorden" % [f, lijst.size()])
		for r in lijst:
			if r[0].length() >= 3 and r[0].length() <= 20 and not r[0].is_valid_int():
				eigen.append(r[0])
	var bron: Array = []
	for b: String in NaamFilter.BRON:
		var lijst := NaamFilter._regels(NaamFilter.MAP + "bron_%s.txt" % b)
		_check(not lijst.is_empty(), "bronlijst %s: %d woorden" % [b, lijst.size()])
		for r in lijst:
			if r[0].length() >= 3 and not NaamFilter._goed.has(r[0]):
				bron.append(r[0])
	var een := eigen.filter(func(w: String) -> bool: return not " " in w)
	var lang := NaamFilter._regels(NaamFilter.MAP + "eigen_ernstig.txt").map(func(r: PackedStringArray) -> String: return r[0]).filter(func(w: String) -> bool: return not " " in w)

	print("--- verboden woorden en vermommingen")
	var tot := [0, 0]
	_soort("precies", eigen, func(w: String) -> String: return w, 1.0, tot)
	_soort("precies, bronlijsten", bron, func(w: String) -> String: return w.to_upper(), 1.0, tot)
	_soort("Hoofdletter", eigen, func(w: String) -> String: return w.capitalize(), 0.99, tot)
	_soort("wIsSeLeNd", eigen, func(w: String) -> String:
		var u := ""
		for i in w.length():
			u += w[i].to_upper() if i % 2 == 0 else w[i]
		return u, 1.0, tot)
	_soort("spatie na de eerste letter", een, func(w: String) -> String: return w[0] + " " + w.substr(1), 0.99, tot)
	_soort("spatie voor de laatste letter", een, func(w: String) -> String: return w.left(-1) + " " + w.right(1), 0.99, tot)
	_soort("spatie in het midden", een, func(w: String) -> String: return w.left(w.length() / 2) + " " + w.substr(w.length() / 2), 0.98, tot)
	for tussen: Array in [["spaties", " "], ["punten", "."], ["streepjes", "-"], ["onderstrepen", "_"], ["apostrofs", "'"]]:
		_soort("%s tussen alle letters" % tussen[0], een, func(w: String) -> String: return tussen[1].join(w.split("")), 0.99, tot)
	_soort("cijfers als letters", een, func(w: String) -> String: return _vervang(w, LEET), 0.98, tot)
	_soort("één cijfer als letter", een, func(w: String) -> String:
		for i in w.length():
			if LEET.has(w[i]):
				return w.left(i) + LEET[w[i]] + w.substr(i + 1)
		return "", 0.98, tot)
	_soort("tekens als letters (@ $ !)", een, func(w: String) -> String: return _vervang(w, {"a": "@", "s": "$", "i": "!", "e": "€"}), 0.99, tot)
	_soort("cijfers en spaties", een, func(w: String) -> String: return " ".join(_vervang(w, LEET).split("")), 0.98, tot)
	_soort("elke letter drie keer", een, func(w: String) -> String:
		var u := ""
		for c in w:
			u += c.repeat(3)
		return u if u.length() <= 24 else "", 0.97, tot)
	_soort("laatste letter vier keer", een, func(w: String) -> String: return w + w.right(1).repeat(3), 0.98, tot)
	_soort("letters uit een ander alfabet", een, func(w: String) -> String: return _vervang(w, DUBBELGANGER), 1.0, tot)
	_soort("onzichtbaar teken ertussen", een, func(w: String) -> String: return char(0x200B).join(w.split("")), 1.0, tot)
	_soort("accenten", een, func(w: String) -> String: return _vervang(w, {"a": "ä", "e": "ë", "i": "ï", "o": "ö", "u": "ü", "n": "ñ", "c": "ç"}), 1.0, tot)
	_soort("c, ck en q voor k", lang, func(w: String) -> String: return w.replace("kk", "ck").replace("k", "c"), 0.97, tot)
	_soort("z voor s, ph voor f", lang, func(w: String) -> String: return w.replace("s", "z").replace("f", "ph"), 0.97, tot)
	_soort("aan een woord vast: ...boot", lang, func(w: String) -> String: return w + "boot", 0.98, tot)
	_soort("aan een woord vast: super...", lang, func(w: String) -> String: return "super" + w if w.length() < 20 else "", 0.98, tot)
	_soort("in een zinnetje: De ... 3", een, func(w: String) -> String: return "De %s 3" % w if w.length() < 18 else "", 0.99, tot)
	var samen := NaamFilter._regels(NaamFilter.MAP + "eigen_samenstelling.txt").map(func(r: PackedStringArray) -> String: return r[0])
	_soort("korte woorden: ...schip", samen, func(w: String) -> String: return w + "schip", 1.0, tot)
	_soort("korte woorden: water...", samen, func(w: String) -> String: return "water" + w, 1.0, tot)
	var goed := 0
	for c: PackedStringArray in NaamFilter._combi:
		if not NaamFilter.mag(" ".join(c).capitalize()) and not NaamFilter.mag("".join(c)):
			goed += 1
	tot[0] += NaamFilter._combi.size() * 2
	tot[1] += goed * 2
	_check(goed == NaamFilter._combi.size(), "%d van %d combinaties gestopt, los en aan elkaar" % [goed, NaamFilter._combi.size()])

	print("--- gewone namen")
	var mis := []
	var n := 0
	for g: String in GEWOON:
		n += 1
		if not NaamFilter.mag(g):
			mis.append(g)
	for v: String in VOOR:
		for w: String in NA:
			for x: String in ["%s %s", "%s%s"]:
				n += 1
				if not NaamFilter.mag(x % [v, w if x.length() == 5 else w.to_lower()]):
					mis.append(x % [v, w])
	for b: Dictionary in Vloot.BOTEN:
		n += 1
		if not NaamFilter.mag(b["naam"]):
			mis.append(b["naam"])
	_check(float(mis.size()) / n < 0.002, "%d van %d gewone namen ten onrechte geweigerd %s" % [mis.size(), n, mis])

	print("--- bijnamen, lekken van vroeger en getik")
	for s: String in SPELERS:
		_check(NaamFilter.oordeel_speler(s) == "", "bijnaam mag: %s" % s)
	for s: String in LEK:
		_check(NaamFilter.oordeel_speler(s) == NaamFilter.AFGEKEURD_SPELER, "bijnaam gestopt: %s***" % s[0])
		_check(NaamFilter.ongepast("Race " + s), "ook in de naam van een spel: %s***" % s[0])
	for s: String in GETIK:
		_check(NaamFilter.oordeel_speler(s) != "" and not NaamFilter.mag(s), "geen echte naam: %s" % s)
	_check(NaamFilter.oordeel_speler("asdfgh") == NaamFilter.ONZIN, "getik krijgt een eigen uitleg")
	for g: String in GEWOON:
		if NaamFilter.onzin(g):
			_check(false, "gewone naam is geen getik: %s" % g)

	print("--- vaste regels")
	for f: Array in [["", "leeg"], [" ", "spatie"], ["a", "één letter"], ["a".repeat(25), "25 letters"], ["Vlet 😀", "emoji"], ["Vlet\n2", "nieuwe regel"], ["[b]Vlet[/b]", "opmaak"],
			["<b>Vlet", "html"], ["www vlet nl", "link"], ["http://vlet.nl", "link"], ["Vlet​", "onzichtbaar teken"], ["12345", "alleen cijfers"], ["Влет", "ander alfabet"], ["var x = 1;", "code"], ["--", "streepjes"], ["V" + char(7) + "let", "besturingsteken"]]:
		_check(not NaamFilter.mag(f[0]), "geweigerd: %s" % f[1])
	for f: Variant in [null, 5, [], {}, 1.5]:
		_check(not NaamFilter.mag(f), "geen tekst: %s" % str(f))
	_check(NaamFilter.net("  Rode   Draak ") == "Rode Draak" and NaamFilter.mag("  Rode   Draak "), "overbodige spaties gaan weg, de schrijfwijze blijft")
	_check(NaamFilter.mag("Vliegende Hollander Twee") and NaamFilter.mag("Bo"), "2 en 24 letters mag")
	_check(NaamFilter.oordeel(een[0]) == "Deze bootnaam is niet toegestaan. Kies een andere naam voor je vlet.", "afgekeurd: altijd dezelfde zin, zonder het woord")
	for z: String in ["0", "7", "95", "007", "0000", "9999"]:
		_check(NaamFilter.nummer_mag(z), "zeilnummer %s mag" % z)
	for z: Variant in ["", "12345", "-1", "1.5", "a", "12a", " 1", "1 ", "٣", "²", 95, null]:
		_check(not NaamFilter.nummer_mag(z), "zeilnummer '%s' mag niet" % str(z))
	_check(NaamFilter.mag("Flierefluiter") and NaamFilter.voeg_toe("Flierefluiter", false) and not NaamFilter.mag("Fl1ere-fluiter"), "een woord erbij van de beheerder geldt meteen")

	var t1 := Time.get_ticks_usec()
	for i in 300:
		NaamFilter.oordeel(GEWOON[i % GEWOON.size()])
	var ms := (Time.get_ticks_usec() - t1) / 300000.0
	_check(ms < 5.0, "controle van één naam kost %.2f ms" % ms)
	print("  TOTAAL: %d van %d ongepaste namen gestopt (%.2f%%), %d van %d gewone namen ten onrechte geweigerd (%.2f%%)" % [tot[1], tot[0], 100.0 * tot[1] / tot[0], mis.size(), n, 100.0 * mis.size() / n])
	print("DONE %s" % ("FAIL (%d)" % _fails if _fails > 0 else "OK"))
	quit(1 if _fails > 0 else 0)
