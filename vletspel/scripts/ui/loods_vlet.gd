class_name LoodsVlet
extends SpelPaneel
## In de loods bij je eigen vlet: naam, nummer en beslag veranderen, het paspoort bekijken, of alles in één keer laten opknappen.

var main: Node
var formulier: VletFormulier


func _init(m: Node) -> void:
	super("Mijn Vlet", 400.0, 0.0)
	main = m
	var v := SpelerProfiel.vlet()
	formulier = VletFormulier.new({"naam": v["naam"] if SpelerProfiel.naam_goed() else "", "nummer": v["nummer"], "beslag": v["beslag"]})
	formulier.anders.connect(_toon)
	doos.add_child(formulier)
	knop("Bewaren", _bewaar, true)
	doos.add_child(InstelRegels.alinea("Krassen en deuken blijven zitten als je iets verandert.", 13))
	doos.add_child(InstelRegels.tekst("Onderhoud", 17, InstelRegels.GEEL))
	doos.add_child(InstelRegels.alinea("%s. Nu te doen: %s." % [SpelerProfiel.staat(), VletPaspoort.te_doen(v)], 15, InstelRegels.TEKST))
	doos.add_child(InstelRegels.alinea("Zelf klussen doe je met de spullen uit de verfhoek. Geen zin? Dan knapt de hele groep hem op: wassen, uitdeuken, schuren, gronden en verven.", 14))
	var b := knop("Volledige onderhoudsbeurt", _beurt)
	b.disabled = v["plekken"].is_empty() and v["deuken"].is_empty() and float(v["vuil"]) < 0.02
	knop("Sluiten", sluit)
	dicht.connect(func() -> void: _toon(Vloot.eigen_opties()))


func _toon(o: Dictionary) -> void:
	var i := Vloot.eigen_plek()
	if main.haven == null or i < 0:
		return
	if main.haven.mijn == i:
		main.boat_builder.restyle(main.player_boat, o)
	for l: Dictionary in main.haven.liggers:
		if int(l["i"]) == i:
			main.haven.bouwers[l["soort"]].restyle(l["boot"], o)


func _bewaar() -> void:
	if formulier.klopt() and SpelerProfiel.wijzig(formulier.naam.text, formulier.nummer.text, formulier.beslag):
		SpelerProfiel.schrijf()
		main.hud.flash_tip("%s staat erop." % SpelerProfiel.toon_naam(), 4.0)
		sluit()


func _beurt() -> void:
	main.klus.schade.alles_nieuw()
	SpelerProfiel.schrijf()
	main.hud.flash_tip("Gewassen, uitgedeukt, geschuurd, gegrond en geverfd. %s is weer als nieuw!" % SpelerProfiel.toon_naam(), 6.0)
	sluit()
