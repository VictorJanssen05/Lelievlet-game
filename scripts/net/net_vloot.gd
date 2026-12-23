class_name NetVloot
extends RefCounted
## De vletten en schouwen van Maasgroep 18 bij samen zeilen: wie welke boot heeft en waar de rest ligt. De server beslist;
## in het spel tekent VlootHaven ze, en die regelt hetzelfde als je alleen speelt.

var site: MaasgroepSite
var liggers := {}            # index in Vloot.BOTEN -> {x, z, hdg, loods}: de boten die niemand heeft
var van := {}                # id van de speler -> index in Vloot.BOTEN
var loods := {}              # id -> plek in de botenloods waar zijn boot staat (alleen als dat zo is)
var anders := true           # er is iets om rond te sturen


func _init(s: MaasgroepSite) -> void:
	site = s
	naar_huis()


## Alles in zijn eigen box, de reservevlet in de loods.
func naar_huis() -> void:
	liggers.clear()
	van.clear()
	loods.clear()
	for i in Vloot.BOTEN.size():
		liggers[i] = VlootHaven.plek_binnen(site, 0) if i == Vloot.IN_LOODS and site.heeft_loods else VlootHaven.plek_box(site, site.vloot_berth(i))
	anders = true


## Een speler komt binnen: zijn eigen boot als die er nog ligt, anders een andere vlet. persoonlijk = plekken met de
## eigen vlet van een ander: die geven we niet weg, ook al zit de eigenaar er nu niet in.
func geef(id: int, wens: int, persoonlijk: Array = []) -> void:
	var keus := [wens] + range(Vloot.BOTEN.size()).filter(func(i: int) -> bool: return Vloot.soort(i) == BootType.VLET and i != Vloot.IN_LOODS) + [Vloot.IN_LOODS]
	for i: int in keus:
		if liggers.has(i) and not i in persoonlijk and Vloot.soort(i) == BootType.VLET:
			van[id] = i
			liggers.erase(i)
			anders = true
			return


## Een speler gaat weg: zijn boot gaat naar een vrije box. plekken = waar de boten van de anderen liggen.
func terug(id: int, plekken: Array[Vector2]) -> void:
	if not van.has(id):
		return
	var i: int = van[id]
	liggers[i] = VlootHaven.plek_binnen(site, loods[id]) if loods.has(id) else box_voor(i, plekken)
	van.erase(id)
	loods.erase(id)
	anders = true


func box_voor(i: int, plekken: Array[Vector2]) -> Dictionary:
	for l: Dictionary in liggers.values():
		if int(l["loods"]) < 0:
			plekken.append(Vector2(l["x"], l["z"]))
	var b := VlootHaven.box_vrij(site, i, plekken)
	return VlootHaven.plek_box(site, b).merged({"wal": VlootHaven.wal_bij(site, b)})


## Waar in de loods staat de boot van deze speler? -1 = niet.
func binnen(id: int, plek: int) -> void:
	if int(loods.get(id, -1)) == plek:
		return
	loods.erase(id)
	if plek >= 0 and plek < MaasgroepSite.LOODS_PLEKKEN.size():
		loods[id] = plek
	anders = true


func wissel(id: int, naar: int, moor: Dictionary) -> void:
	liggers[van[id]] = {"x": moor["x"], "z": moor["z"], "hdg": moor["hdg"], "loods": int(loods.get(id, -1))}
	van[id] = naar
	liggers.erase(naar)
	loods.erase(id)
	anders = true


func randen() -> Array:
	var uit := []
	for i: int in liggers:
		var l: Dictionary = liggers[i]
		if int(l["loods"]) < 0:
			uit.append(MaasgroepSite.vlet_cap(l["x"], l["z"], l["hdg"], Vloot.soort(i)))
	return uit


## nrs = id -> volgnummer van zijn ligplaats.
func bericht(boten: Dictionary, tik: int) -> Dictionary:
	var eigen := {}
	for id: int in van:
		eigen[id] = [van[id], int(boten[id]["nr"]) if boten.has(id) else 0, int(loods.get(id, -1))]
	var l := {}
	for i: int in liggers:
		l[i] = [liggers[i]["x"], liggers[i]["z"], liggers[i]["hdg"], liggers[i]["loods"]]
	return {"tik": tik, "liggers": l, "eigen": eigen}
