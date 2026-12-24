class_name NetMotorboot
extends RefCounted
## Een open motorboot (Bijboot.SOORTEN) op de server. Net als bij de Avontuur rekent wie stuurt hem uit; de server bewaart zijn
## laatste stand, geeft die door en rekent de vletten in de sleep erachter.

var soort := Bijboot.BALDUR
var schip: BaldurPhysics
var vast := true
var man := 0                       # id van wie stuurt, 0 = niemand
var gemeld := 0                    # bij welke stap we voor het laatst iets van hem hoorden
var stand_tik := 0                 # bij welke stap zijn stand hoort (klok van de stuurman, die loopt voor)
var sleep: Sleep
var krachten: Array = []
var thuis := Vector3.ZERO          # x, z, yaw


func _init(soort_ := Bijboot.BALDUR, thuis_ := Vector3.ZERO) -> void:
	soort = soort_
	thuis = thuis_
	schip = Bijboot.fysica(soort)
	sleep = Bijboot.sleep(soort, true)
	naar_huis()


func naar_huis() -> void:
	sleep.links.clear()
	schip.reset_state(thuis.x, thuis.y, PI * 0.5 - thuis.z)
	schip.running = false
	vast = true
	man = 0


## Uitgestapt of weg: de motor gaat uit en hij ligt stil waar hij is.
func laat() -> void:
	man = 0
	vast = true
	schip.running = false
	schip.vel = Vector3.ZERO
	for n: String in ["u", "speed", "rpm", "lever", "throttle", "rudder"]:
		schip.set(n, 0.0)


## De stand van wie hem stuurt. Harder dan 20 m/s verplaatsen kan niet.
func stand(s: Dictionary, zijn_tik: int, tik: int) -> bool:
	var ver := Vector2(float(s["x"]) - schip.pos.x, float(s["z"]) - schip.pos.z).length()
	if ver > 1.0 + 20.0 * NetProtocol.TIK * (tik - gemeld):
		return false
	gemeld = tik
	stand_tik = zijn_tik
	NetProtocol.zet_baldur(schip, s)
	vast = s["vast"]
	return true


## Waar hij bij deze stap is: zijn stuurman stuurt twintig keer per seconde een stand, van iets later of eerder.
func xf(tik: int) -> Transform3D:
	var uit := schip.get_transform()
	if not vast:
		uit.origin += schip.vel * Vector3(1, 0, 1) * clampf((tik - stand_tik) * NetProtocol.TIK, -0.25, 0.25)
	return uit


## [soort u8][stuurman s32][stand][de sleep erachter]
func pak() -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(5)
	b.encode_u8(0, Bijboot.SOORTEN.find(soort))
	b.encode_s32(1, man)
	b.append_array(NetProtocol.pak_baldur(NetProtocol.baldur_stand_van(schip, vast)))
	b.append_array(NetProtocol.pak_lijnen(sleep, krachten))
	return b
