extends Node
## Autoload "GameState" (WP-1.1): onthoudt welke spelmodus gekozen is en wisselt tussen hoofdmenu en spel.
## Puur state + scènewissel, geen UI. Het hoofdmenu zet de modus, `main.gd` leest hem bij het starten.

enum Mode { VRIJ_VAREN, PARKOERS, MANOEUVRE_LAB, RACE, SAMEN, WSA }

const Laadscherm := preload("res://scripts/ui/laadscherm.gd")
const MENU_SCENE := "res://scenes/menus/main_menu.tscn"
const GAME_SCENE := "res://scenes/main.tscn"
const LAB_SCENE := "res://scenes/academy/manoeuvre_lab.tscn"
const PARTS_SCENE := "res://scenes/academy/boat_parts_lab.tscn"
const MODE_NAMES := {
	Mode.VRIJ_VAREN: "Vrij rondzeilen",
	Mode.PARKOERS: "Parkoers varen",
	Mode.MANOEUVRE_LAB: "WSA-oefenen",
	Mode.RACE: "Racen",
	Mode.WSA: "Zeilles",           # diplomalijn WSA 1 tot en met 4, scripts/academy/wsa/
	Mode.SAMEN: "Samen zeilen",   # multiplayer, scripts/net/ (WP-8.1)
}

var mode: Mode = Mode.VRIJ_VAREN
## Gekozen parkoers-id (bv. "T1-01") of manoeuvre-id (bv. "M06"); leeg bij vrij varen.
var selection: String = ""
## Extra info over de keuze (naam, uitleg, opdracht) zodat de spelscène niets hoeft op te zoeken.
var selection_info: Dictionary = {}
## Windkracht-stand 0..4 (zie main.gd WIND_LEVELS), wordt bewaard tussen potjes.
var wind_level: int = 2
## Waar de wind vandaan komt (rad, 0 = noord, PI/2 = oost) en hoeveel scouts er aan boord zijn.
var wind_van: float = deg_to_rad(225.0)
var scouts: int = 2
## Vaargebied voor vrij zeilen en voor een spel dat je zelf openzet (Kaart). Lessen, parkoersen en wedstrijden zijn op de plas.
var kaart: String = Kaart.PLAS
## Aantal computerboten in een wedstrijd (0 tot en met 4).
var tegenstanders: int = 3
## Hoofdmenu meteen openen bij de lessen van dit WSA-niveau (0 = gewoon het startscherm).
var open_lessen := 0


func _process(dt: float) -> void:
	SpelerProfiel.tik(dt)      # bewaart je vlet, alleen als er iets veranderd is


func _notification(wat: int) -> void:
	if wat in [NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_EXIT_TREE]:
		SpelerProfiel.sluit()


func mode_name(m: int = -1) -> String:
	return String(MODE_NAMES.get(mode if m < 0 else m, "?"))


## Start de spelscène (of Manoeuvre-Lab voor manoeuvres met demo) in de gekozen modus.
func start(new_mode: Mode, sel: String = "", info: Dictionary = {}) -> void:
	SpelerProfiel.sluit()
	mode = new_mode
	selection = sel
	selection_info = info
	get_tree().paused = false
	var target := LAB_SCENE if (new_mode == Mode.MANOEUVRE_LAB and DemoAutopilot.has_manoeuvre(sel)) else GAME_SCENE
	if target == GAME_SCENE:
		if Laadscherm.actief:      # meteen het beeld van het gekozen gebied, niet eerst de film van de plas
			var net := NetClient.huidig(get_tree()) if mode == Mode.SAMEN else null
			Laadscherm.open(get_tree().root).zet_kaart(net.kaart if net != null else kaart if mode == Mode.VRIJ_VAREN else Kaart.PLAS)
		Laadscherm.naar(get_tree(), target, "Vaargebied laden", 7)
	else:
		get_tree().change_scene_to_file(target)


## Opent de interactieve 3D Bootonderdelen-module per WSA-niveau.
func open_boat_parts() -> void:
	mode = Mode.MANOEUVRE_LAB
	selection = "PARTS"
	selection_info = {}
	get_tree().paused = false
	get_tree().change_scene_to_file(PARTS_SCENE)


## Na een les: het menu bij de lessen van dat niveau.
func naar_lessen(niveau: int) -> void:
	open_lessen = niveau
	back_to_menu()


## Terug naar het hoofdmenu (onderaan het Esc-menu).
func back_to_menu() -> void:
	SpelerProfiel.sluit()
	get_tree().paused = false
	Laadscherm.naar(get_tree(), MENU_SCENE, "Hoofdmenu laden", 10)
