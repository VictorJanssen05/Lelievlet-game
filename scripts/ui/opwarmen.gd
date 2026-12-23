extends RefCounted
## Alles wat achter het laadscherm op de hoofddraad moet, in stukjes: de wereld in de scèneboom hangen en de eerste keer
## tekenen. Zo blijft de film lopen.
const Laadscherm := preload("res://scripts/ui/laadscherm.gd")
const HAP := 6             # ms werk per beeld op de hoofddraad
const GROOT := 40          # takken met meer nodes dan dit gaan in stukken de boom in
const RUSTIG := 16         # ms, kosten nieuwe vormen minder dan dit, dan mogen er meer tegelijk


## Hang kind onder ouder. Een grote tak gaat er leeg in, daarna komen de kinderen er één voor één bij.
static func hang(ouder: Node, kind: Node) -> void:
	if Laadscherm.nu == null or not Laadscherm.actief:
		ouder.add_child(kind)
		return
	await _hang(ouder, kind, [Time.get_ticks_msec()])


static func _hang(ouder: Node, kind: Node, klok: Array) -> void:
	# een node die zelf iets doet als hij de boom in gaat, wil zijn kinderen er dan al bij hebben
	if kind.get_child_count() == 0 or kind.has_method("_ready") or kind.has_method("_enter_tree") or _aantal(kind, GROOT) < GROOT:
		ouder.add_child(kind)
	else:
		var kinderen := kind.get_children()
		for i in range(kinderen.size() - 1, -1, -1):
			kind.remove_child(kinderen[i])
		ouder.add_child(kind)
		for k in kinderen:
			await _hang(kind, k, klok)
	await even(klok)


## Nodes in deze tak, tellen stopt bij tot.
static func _aantal(n: Node, tot: int) -> int:
	var tel := 1
	for k in n.get_children():
		tel += _aantal(k, tot - tel)
		if tel >= tot:
			break
	return tel


## Eén beeld wachten als deze klok ([begin in ms]) langer dan HAP loopt.
static func even(klok: Array) -> void:
	if Time.get_ticks_msec() - int(klok[0]) >= HAP:
		await Laadscherm.adem()
		klok[0] = Time.get_ticks_msec()


## Teken alles onder wortel een eerste keer, een paar soorten vormen per beeld. De videokaart maakt voor elke soort (shader,
## opbouw van de vorm) iets klaar en zolang staat het beeld stil: alles tegelijk duurt seconden, per soort bijna niets.
## teken zet het 3D-beeld klaar voor het volgende beeld; pas dan mag het 3D-beeld aan, want eerst gaat alles op onzichtbaar.
static func teken_eerst(wortel: Node, teken: Callable) -> void:
	if Laadscherm.nu == null or not Laadscherm.actief:
		return
	var klok := [Time.get_ticks_msec()]
	var groepen := {}
	for g in wortel.find_children("*", "GeometryInstance3D", true, false):      # tussendoor kan er iets opgeruimd worden
		if is_instance_valid(g) and g.visible:
			var s := _soort(g)
			if not groepen.has(s):
				groepen[s] = []
			groepen[s].append(g)
		await even(klok)
	for s: int in groepen:
		_toon(groepen, [s], false)
		await even(klok)
	var sleutels := groepen.keys()
	teken.call()
	await Laadscherm.adem()      # de lucht en de nabewerking
	teken.call()
	await Laadscherm.adem()
	var leeg := Time.get_ticks_msec()      # zo lang duurt een beeld hier zonder nieuwe vormen
	teken.call()
	await Laadscherm.adem()
	leeg = Time.get_ticks_msec() - leeg
	var aantal := 1
	var i := 0
	while i < sleutels.size():
		var nu := sleutels.slice(i, i + aantal)
		i += aantal
		_toon(groepen, nu, true)
		teken.call()
		var b := Time.get_ticks_msec()
		await Laadscherm.adem()
		await Laadscherm.adem()
		aantal = mini(aantal * 2, 8) if Time.get_ticks_msec() - b < leeg * 2 + RUSTIG else 1
		_toon(groepen, nu, false)      # weer weg, dan blijft het volgende beeld ook licht
	_toon(groepen, sleutels, true)
	teken.call()
	await Laadscherm.adem()


static func _toon(groepen: Dictionary, welke: Array, aan: bool) -> void:
	for s: int in welke:
		for g in groepen[s]:
			if is_instance_valid(g):
				g.visible = aan


## Vormen met hetzelfde getal delen wat de videokaart ervoor klaarmaakt.
static func _soort(g: GeometryInstance3D) -> int:
	var w: Array = [g.get_class(), g.layers, g.cast_shadow]
	var mesh: Mesh = null
	if g is MeshInstance3D:
		mesh = (g as MeshInstance3D).mesh
	elif g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh != null:
		mesh = (g as MultiMeshInstance3D).multimesh.mesh
	w.append(_verf(g.material_override))
	if mesh != null:
		for i in mesh.get_surface_count():
			w.append((mesh as ArrayMesh).surface_get_format(i) if mesh is ArrayMesh else 0)
			var m := mesh.surface_get_material(i)
			if g is MeshInstance3D:
				m = (g as MeshInstance3D).get_active_material(i)
			w.append(_verf(m))
	return w.hash()


static func _verf(m: Material) -> int:
	if m == null:
		return 0
	if m is ShaderMaterial:
		var s := (m as ShaderMaterial).shader
		return s.get_instance_id() if s != null else 0
	if m is BaseMaterial3D:
		var b := m as BaseMaterial3D
		return [b.transparency, b.cull_mode, b.shading_mode, b.normal_enabled, b.clearcoat_enabled, b.emission_enabled, b.albedo_texture != null].hash()
	return 1
