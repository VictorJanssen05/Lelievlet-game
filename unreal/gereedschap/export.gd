extends SceneTree
# godot --path . --resolution 320x180 --script res://unreal/gereedschap/export.gd -- --kwaliteit=hoog
# Haalt de hele plas en de vlet in losse delen uit het spel: glb's, scene.json en vlet.json voor Unreal.
#   delen=vlet,stootwillen,te_voet,motorboten,lopen,les,stad,haven,loods,klussen,route,grond,bomen,water   (alles als je dit weglaat)
#   --kaart=harderhaven   het andere vaargebied, naar Bron/harderhaven; alleen wat daar anders is dan op de plas
# De lelieschouw heeft een eigen begin: export_schouw.gd. Elk onderdeel staat in een eigen bestand in de map export.
const Gedeeld = preload("export/basis.gd")
const Vaart = preload("export/gebied_vaart.gd")
const Vlet = preload("export/vlet.gd")
const Stoot = preload("export/stootwillen.gd")
const Stad = preload("export/stad.gd")
const Haven = preload("export/haven.gd")
const Loods = preload("export/loods.gd")
const Klussen = preload("export/klussen.gd")
const Natuur = preload("export/natuur.gd")
const Les = preload("export/les.gd")
const Water = preload("export/water.gd")
const TeVoet = preload("export/te_voet.gd")
const Lopen = preload("export/lopen.gd")
const Bootjes = preload("export/bootjes.gd")
const Route = preload("export/route.gd")
const RouteSluis = preload("export/route_sluis.gd")
const Motorboten = preload("export/motorboten.gd")
const Groei = preload("export/groei.gd")
const Sierwerk = preload("export/sier.gd")

func _initialize():
	seed(95)
	Rekendraad.gebruik = false
	_go.call_deferred()

func _go():
	var L = load("res://scripts/ui/laadscherm.gd")
	L.actief = false
	var laden = L.new()
	root.add_child(laden)
	var kaart := Kaart.uit_startregel() if Kaart.uit_startregel() != "" else Kaart.PLAS
	var elders := kaart != Kaart.PLAS
	if elders: Gedeeld.UIT = Gedeeld.BRON + kaart + "/"
	DirAccess.make_dir_recursive_absolute(Gedeeld.UIT)
	var v = Vaart.new(kaart)
	Gedeeld.v = v
	root.add_child(v)
	await v.bouw(laden)
	laden.queue_free()
	RenderingServer.render_loop_enabled = false
	for i in 360: v.advance(1.0 / 30.0)
	print("klaar met laden ", Time.get_ticks_msec())
	await process_frame
	var wat := "bootjes,motorboten,stad,haven,lopen,grond,bomen,groei,sier" if elders else "vlet,stootwillen,te_voet,motorboten,lopen,les,stad,haven,loods,klussen,route,grond,bomen,groei,sier,water"
	for q in OS.get_cmdline_user_args():
		if q.begins_with("delen="): wat = q.trim_prefix("delen=")
	if FileAccess.file_exists(Gedeeld.UIT + "scene.json"): Gedeeld.data = JSON.parse_string(FileAccess.get_file_as_string(Gedeeld.UIT + "scene.json"))
	var basis_ := Gedeeld.new()
	var pal := basis_.maak_palet()
	var deel := wat.split(",")
	if "vlet" in deel: await Vlet.new().boot(pal)
	if "stootwillen" in deel: Stoot.new().stootwillen(pal)
	if "te_voet" in deel: TeVoet.new().te_voet(pal)
	if "bootjes" in deel: Bootjes.new().bootjes(pal)
	if "motorboten" in deel: await Motorboten.new().motorboten(pal)
	if "les" in deel: Les.new().les()
	if "stad" in deel: Stad.new().stad(pal)
	if "haven" in deel: await Haven.new().haven(pal)
	if "loods" in deel: await Loods.new().loods(pal)
	if "klussen" in deel: Klussen.new().klussen(pal)      # na de loods
	if "route" in deel:
		Route.new().route(pal)
		RouteSluis.new().sluis(pal)
	if "lopen" in deel: Lopen.new().lopen()      # na de haven: zet erbij welke obstakels boten zijn
	if "grond" in deel: Natuur.new().grond()
	if "bomen" in deel: Natuur.new().bomen(not elders)
	if "groei" in deel: Groei.new().groei(pal, not elders)
	if "sier" in deel: Sierwerk.new().sier(not elders)
	if "water" in deel: Water.new().water()
	if not elders: Water.new().ijk()
	Gedeeld.data["zon"] = basis_.arr3(v.light.direction)
	Gedeeld.data["start"] = {"plek": basis_.arr3(v._vaart["start"]), "koers": v._vaart["koers"], "wind": rad_to_deg(v.env.wind_base_from), "windsnelheid": v.env.wind_speed}
	var f := FileAccess.open(Gedeeld.UIT + "scene.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(Gedeeld.data))
	f.close()
	print("klaar ", Time.get_ticks_msec())
	quit()
