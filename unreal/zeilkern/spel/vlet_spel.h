// Eén vlet op de plas: besturing, vaste rekenstappen en waar elk onderdeel staat. Unreal hoeft alleen nog te tekenen.
// Dit bestand gebruikt expres niets uit de zeilkern, zodat Unreal en de kern elkaars namen nooit zien.
// Alles in meters en in de assen van het spel: x = oost of boeg, y = omhoog, z = zuid of stuurboord.
#pragma once
#include <cstdint>
#include <functional>
#include <map>
#include <memory>
#include <string>
#include <vector>

#include "../eigen/boot_schade.h"
#include "../wal/groei.h"
#include "../wal/loper.h"
#include "wolken.h"
#include "effect.h"
#include "hekgolf.h"
#include "helling_beeld.h"
#include "klus_beeld.h"
#include "klanken.h"
#include "knoppen.h"
#include "rompen.h"
#include "schroefwater.h"
#include "stuurman.h"
#include "uitleg.h"
#include "vlaggen.h"
#include "wegwijzer.h"

namespace boten { struct Vloot; }

namespace vletspel { struct SloepBeeld;

enum Deel { ROMP, GIEK, GAFFEL, RIJGLIJN, ROER, ZWAARD, LOPER, HENDEL, VAAN, MAST, STAGEN, RIEM, PUTS, STOOTWIL, ROEI_BB = STOOTWIL + 4, ROEI_SB, DOL_BB, DOL_SB, DELEN, ZWAARD_BB = LOPER };      // de schouw heeft twee zijzwaarden, geen lopers en geen losse stagen
extern const char* const DEEL_NAAM[DELEN];

/// Een schuif die de speler met de muis verzet (bedien_paneel.h): meteen op deze waarde.
struct Zet {
	enum Wat { ROER, GROOT, FOK, SCOUTS, PLAATS, UITZITTEN, PIEKEVAL, ONDERLIJK, LEIOOG } wat;
	double w;
};

/// Wat de speler dit beeld doet. Vasthouden is -1..1 of ja/nee, een tik geldt één keer.
struct Invoer {
	double roer = 0.0;           // toetsen: -1 bakboord .. 1 stuurboord
	double stick = 0.0;          // controller, na de stuurkromme
	bool roer_midden = false;
	double roer_naar = NAN;      // alleen de Avontuur: breng het roer naar deze stand (de sluisschipper)
	double fokkenschoot = 0.0, grootschoot = 0.0;    // toetsen: -1 aantrekken .. 1 vieren
	double groot_trigger = 0.0;  // 0..1 aantrekken met de controller
	double fok_trigger = 0.0;
	double bemanning_voor = 0.0, uitzitten = 0.0;      // -1..1
	double piekeval = 0.0, onderlijk = 0.0, leioog = 0.0;
	bool fok_over = false, zwaard = false, hijs_groot = false, hijs_fok = false, stootwillen = false, wrikken = false, roeien = false, rif = false, stormfok = false, hozen = false;
	bool vanzelf_uitzitten = false, opnieuw = false, vastmaken = false, vast_houd = false;      // vast_houd: die knop is ingedrukt, want een sleep gooi je pas na een tel los; vastmaken: of losgooien; in een motorboot: je eigen boot aan de sleeplijn
	int rif_stap = 0;            // een rif erbij of eraf; rif zelf gaat na het laatste rif weer naar geen
	bool in_uit = false;         // uitstappen, of weer aan boord
	bool gebruiken = false, gebruiken_houd = false;      // te voet: een deur, het touw, de kar of de frituurpan; houd: die knop is ingedrukt
	int sleep = 0; bool slepen = false;         // sleep, uit het keuzewiel van je zeilboot: 1 een boot aan een lijn, 2 de sleep los, en overal 3 langszij vast of los; slepen: nog een boot aan de sleep, of de laatste los; in de vlet: een sleepboot roepen of wegsturen (slepen.h)
	bool roep_motorboot = false; // de RIB naast je laten komen en instappen, of terug in de vlet
	double kijk_x = 0.0, kijk_y = 0.0;      // rad, naar rechts en omlaag kijken; alleen als klus().bezig
	bool klus_werk = false, klus_draai = false, klus_hulp = false;      // bij het klussen: de knop vastgehouden; de vlet omdraaien; de leiding inschakelen
	int klus_kies = -1, klus_volgende = 0, klus_radio = 0;  // welk gereedschap (Spul), of een verder of terug; radio 1 aan of uit, 2 volgend nummer
	LoopInvoer lopen;            // alleen als hij te voet is
	double gas = 0.0, motortrim = 0.0, motortrim_naar = -1.0;      // alleen in een motorboot: -1 achteruit .. 1 vooruit, motor -1 naar binnen of neutraal .. 1 naar buiten; motortrim_naar: de RIB meteen op deze stand, 0..1, -1 = laten staan
	int landvast = 0, anker = 0; bool stuurhut = false, afduwen = false; int kies = 0; double strak = 0.0;      // kies: op het dek met een tros in de hand de volgende (1) of vorige (-1) paal; strak: de lijn waar je bij staat strakker (1) of losser (-1), aan het stuurwiel een tik en dan allemaal; op de Avontuur: deze los of vast, 1 tot 4 (vastmaken doet ze allemaal), en de stuurhut omlaag of omhoog; anker: 1 laten zakken of ophalen, 2 meer ketting; afduwen: in een motorboot, zolang je hem vasthoudt
	int windkracht = 0;          // erbij of eraf, Bft
	int wind_draai = 0;          // keer 45 graden met de klok mee
	uint32_t toon = 0;           // welke uitleg aan of uit gaat (Toon in uitleg.h)
	bool oefenen = false;        // bij een ponton een oefening kiezen (vlet_ponton.cpp)
	bool kaart = false;          // het kaartje groot, uit of weer klein
	bool scouts = false;         // een scout erbij aan boord, na vier weer drie, in de schouw twee
	bool sluis = false, roepen = false; int roep = 0;      // de knop van de sluis (vlet_route.cpp); samen zeilen: blader door de zinnen, of roep er meteen een, vanaf 1 (roepen.h)
	std::vector<Zet> zet;        // met de muis verzet; het roer blijft daar staan tot je weer zelf stuurt
	bool automaat = false;       // de proefvaart stuurt zelf naar koers_doel
	double koers_doel = 0.0;     // graden
};

/// Waar je op moet letten tijdens het zeilen; wanneer dat zo is, bepaalt zeil_tips.h.
/// Wat er misgaat in een RIB; wanneer, bepaalt rib_gevoel.h.
enum class RibLetOp { NIETS, GAAT_OM, LUCHT, WIEBELT, STAMPT, TE_STEIL };
enum class ZeilTip { GEEN, GIEK, HELLING, BOEG_DIEP, SPIEGEL_DIEP, DRIJFT_AF, KLEM, IN_WIND_LINKS, IN_WIND_RECHTS, TE_LOS, TE_STRAK, WRIKT_TEGEN };

struct Meters {      // voor het scherm
	double vaart_kn = 0.0, koers = 0.0, helling = 0.0;      // graden, helling + = stuurboord
	double wind_uit = 0.0;       // graden: de streek waar de wind vandaan komt, zonder vlagen
	double wind_van = 0.0, windkracht = 0.0, wind_hoek = 0.0, wind_schijn = 0.0;      // hoeken t.o.v. de boeg, + = stuurboord
	double grootschoot = 0.0, fokkenschoot = 0.0, zwaard = 0.0, water_kg = 0.0;      // schoot 0 = strak, 1 = los
	double giek = 0.0, fok_z = 0.0;      // rad en m, + = het eind staat aan stuurboord
	double schijn_ms = 0.0, vaart_ms = 0.0, klap_ms = 0.0;      // schijnbare wind, vaart, en de hardste nieuwe botsing van dit beeld (0 = geen)
	ZeilTip zeiltip = ZeilTip::GEEN;
	bool vlaag = false, toeter = false;      // het waait hier nu harder dan daarnet; de toeter van een wedstrijd gaat
	std::string voorrang;        // wie er moet wijken, of hoe het ging; leeg = geen boot in de buurt
	bool voorrang_goed = false;  // je hoeft niets te doen, of het ging goed
	double roer = 0.0;           // -1 bakboord .. 1 stuurboord
	int rif = 0, rif_max = 0;    // 0: deze boot kan niet reven
	double piekeval = 0.0, onderlijk = 0.0, leioog = 0.0, plaats = 0.0, uitzitten = 0.0;      // trim 0..1; plaats en uitzitten -1..1 (achterin en bakboord .. voorin en stuurboord)
	bool heeft_stormfok = false, heeft_stootwillen = false, wrikt = false, roeit = false, kan_roeien = false, kan_zeilen = false, zeilt = false, in_les = false, in_race = false;      // wrikt: de stuurman staat aan de wrikriem; zeilt: op de Aphrodite; in_les: ook in een parkoers of wedstrijd; in_race: tegen anderen
	bool grootzeil_op = true, fok_op = true, fok_bak = false, stormfok = false, stootwillen = false, hoost = false, vanzelf_uitzitten = true, aan_de_grond = false, vol = false;
	int vast = 0, kan_vast = 0;  // 1 aan een steiger, 2 met de neus aan een paal, 3 voor anker; kan_vast: wat hier zou kunnen
	double stap = 0.0; int stap_op = 0;      // zo hard klinkt de voetstap van dit beeld, 0 = geen; op 0 hout, 1 steen, 2 gras
	bool te_voet = false, zwemt = false, kan_in = false, kan_uit = false;      // aan wal, en of je hier in of uit kunt stappen
	// een motorboot (motorboot_beeld.cpp)
	std::string motorboot, motor_soort, kan_motorboot;      // naam en sleutel van de boot die je vaart, en de naam van die waar je in kunt stappen; leeg = geen
	bool motor_vast = false, planeert = false, slaat_om = false; int motor_klem = 0; bool gas_hoe = false, kan_afduwen = false;      // klem: 1 vooruit gaat niet, -1 achteruit (motor_tips.h)
	double gas = 0.0, toeren = 0.0, motortrim = 0.0, vliegt_s = 0.0;               // vliegt_s: zo lang al los van het water
	RibLetOp rib_let_op = RibLetOp::NIETS;
	double sprint_s = 0.0, sprint_beste = 0.0;      // van 0 naar 40 km per uur; beste is pas gevuld als je er bent
	double kijk_breder = 0.0, schud_opzij = 0.0, schud_omhoog = 0.0;      // voor de camera: graden erbij, en m
	bool turbo = false;          // de RIB met 100 pk
	bool op_schip = false;       // deze motorboot heeft een dek: wie het stuur loslaat, staat er nog op (vlet_dek.cpp)
	bool op_dek = false, bij_wiel = false, in_kajuit = false;      // je loopt op dat dek, kunt het stuur pakken, bent binnen
	bool neutraal = false; double motor_roer = 0.0;     // -1 vol bakboord .. 1 vol stuurboord: waar het roer of de motor van je motorboot echt staat; neutraal: de schroef staat uit
	std::string landvasten;      // welke er vastzitten: "koplijn, voorspring"
	bool landvast_vast[4] = {};
	std::string bolder, tros, tros_anders, ole; bool tros_kies = false; double lijn_m = 0.0;      // tros_kies: er is meer dan een paal om te kiezen; lijn_m: zo lang is de lijn waar je bij staat, 0 = geen; wat je bij deze bolder kunt doen: "koplijn losgooien"; met een tros op het dek: wat vastmaken doet, en gebruiken; leeg = geen; ole: aan het stuurwiel, wat vastmaken Ole laat doen
	bool stuurhut_laag = false, krabt = false, ketting_op = false; int anker = 0; double ketting = 0.0; std::string lier;      // anker: boten::Anker::Fase, met zoveel m ketting buiten; op: meer is er niet; lier: wat je op het voordek met het anker kunt doen
	bool kan_haken = false;      // vastmaken neemt nu een boot aan de lijn, of hangt jouw zeilboot achter een motorboot
	std::string sleper;          // naam van de motorboot die sleept: die jij vaart, of waar je zeilboot achter hangt; leeg = geen (vlet_sleep.cpp)
	std::string sleep_wie, haak_wie, dek_sleep, gesleept, hang_wie, mee_wie, geef_wie, geef_wiel, haak_zin, langszij, kan_langs; bool kan_mee = false, tik_langs = false;      // geef_wie: waar vastmaken jouw sleep nu achter hangt; langszij: wat er met drie lijnen naast je vastligt, kan_langs: wat dat kan; mee_wie: wat er in je zeilboot aan een lijn kan, en kan_mee: vastmaken doet dat nu; gesleept: de motorboot waar die van jou achter hangt, en hang_wie: waar hij achter kan; wat er achter jouw motorboot hangt, en wat er nog aan kan; op het dek: wat vastmaken met de sleep doet
	std::string hulp; bool hulp_er = false;          // een zin over de sleepboot van de computer; hij is er
	double sleep_n = 0.0; bool oefent = false;      // N in de sleeplijn; bij een ponton van de zeilschool
	std::string ponton;          // naam van het ponton waar je nu een oefening kunt kiezen; leeg = geen
	std::string sluis, brug, lijnen; int lijn_toets = 0;      // wat er bij deze sluis of lage brug te doen is; leeg = niets (vlet_route.cpp, sluis_lijnen.cpp: 1 vieren, -1 doorhalen)
	bool sluis_knop = false; int wil_tip = 0;     // je kunt hier nu op de knop drukken; stootwillen: 1 hang ze buiten, -1 haal ze binnen
	double sluis_water = 0.0, sluis_deur = 0.0;      // hoe hard je het water door de schuiven en de draaiende deuren hoort, 0..1
	uint32_t toon = 0;           // welke uitleg aanstaat (Toon in uitleg.h)
	int mee_motor = -1, aan_boord = 1, aan_boord_max = 1; bool kan_zitten = false, stuur_vrij = false; std::string mee_met;      // de motorboot waar je in meevaart, hoeveel mensen erin zitten en passen; op de Thor bij een bank; niemand stuurt; wie de boot vaart waar je in kunt (meevaren.h)
	int scouts = 3, scouts_min = 3; bool samen = false; int roept = -1;      // aan boord, met de stuurman erbij; je vaart met anderen; de zin die je nu kiest (roepen.h)
	const KlusStand* klus = nullptr;      // je klust in de loods: dan staat dit scherm er in plaats van de meters (klus_hud.cpp)
	std::string bericht;         // net veranderd, leeg = niets nieuws
	std::string tip;             // wat er hier te doen is, leeg = niets
	std::vector<KnopTip> knoppen; std::vector<Wegwijs> wegen;      // en met welke toets; aan wal: waar je heen kunt
};

/// Windstreek bij graden vanaf het noorden: "westen", "zuidwesten".
std::string windstreek(double graden);

class VletSpel {
public:
	explicit VletSpel(bool zoals_godot = false);      // ja: de zeilen met rechte stukken, om naast Godot te leggen
	~VletSpel();
	/// lees(naam) geeft de tekst van lelievlet.json, vlet_physics.json, vlet.json en die drie van de schouw, aan_boord.json, aan_boord.bin, vlet_huid.json, plas.json, scene.json, wsa1.json tot en met wsa4.json, ponton.json, oorzaken.json, de lijsten uit data/naamfilter, de parkoersen uit data/courses, kielzog.json, kielzog.bin, loopkaart.bin, groeikaart.bin, graskaart.bin, grasstrook.bin (mogen leeg zijn), motorboot_beeld.json, motorboten.json, te_voet.json, te_voet.bin, gebaren.json of gebaren.bin. Leeg als het lukte, anders wat er mis is.
	/// gebied: welke van GEBIEDEN (gebied.h); wat daar anders is, staat in een eigen map voor de naam.
	std::string laad(const std::function<std::string(const char*)>& lees, int gebied = 0);
	/// Begin (en begin opnieuw) op een andere plek van de kaart; koers in graden.
	void zet_start(double x, double z, double koers);
	void zet_start_steiger(); void begin_op(int plek, int motor = -1);      // op de steiger naast je boot (steiger_begin.cpp), na vul_haven; en op een van STARTPLEKKEN in je zeilboot of een motorboot (startplek.cpp). Geldt tot de volgende zet_start
	int gekozen_boot() const;                   // van vloot(): waar je na een les weer in vaart; van de steiger stap je zo in een andere
	const boten::Vloot& vloot() const;          // de boten van dit gebied
	/// Kiest een boot van vloot() (vlet_boot.cpp). boot_nr is waar je nu in vaart: in een les is dat altijd een vlet.
	void zet_boot(int nr);
	int boot_nr() const;
	bool schouw() const;
	std::string model(Deel d) const;            // naam van het model, leeg als deze boot dat deel niet heeft
	void zet_windkracht(double bft);            // Beaufort, 0 tot HARDSTE_WIND
	void giet(double kg);                       // zoveel water in de boot, voor tests en foto's
	/// Verder met dt seconden. Rekent in vaste stappen van 1/60 s en tekent daar vloeiend tussenin.
	void verder(double dt, const Invoer& in);

	Houding boot() const;
	Houding deel(Deel d) const;                 // in de assen van de boot
	const std::vector<Houding>& lijnen() const; // in de assen van de boot; het model is 1 m lang met straal 1 m
	const Touw& schoot(int i) const; const std::vector<Houding>& leuvers() const; const RifRol& rif_rol() const; const Houding& fok_stand() const; static const FokPak& fokpak(bool schouw); // 0 grootschoot, 1 fokkenschoot; leuvers houden de fok aan de voorstag, in de assen van de boot
	const Zeil& zeil(int nr) const;             // 0 grootzeil, 1 fok
	const ZeilVorm& zeilvorm(int nr) const;
	const ZeilVorm& zeilvorm(int nr, bool schouw) const;
	/// Bij vrij zeilen varen er andere boten rond (vrij.h); hoeveel kiest de speler. Standaard uit, dan is de plas leeg.
	void laat_rondvaren(bool aan);
	const std::vector<AndereBoot>& anderen() const;      // leeg als je alleen vaart
	Punt naam_plek(const AndereBoot& a) const;    // daar hoort zijn naam: boven zijn mast, of boven de motorboot die hij vaart
	OeverPlaat oeverplaat() const;                // een keer nodig, bij het begin
	void peilen(double uit[4]) const;             // m boven de plas: Boezem, Schie en de twee kolken nu
	const std::vector<SluisKant>& sluisdeuren() const;   // leeg als dit gebied geen sluis heeft
	std::vector<SluisMast> sluismasten() const; std::vector<SluisRaam> sluisramen() const;      // van de sluis waar je bij bent, anders leeg
	/// Wie er in je eigen boot zitten: de stuurman, de fokkenmaat, de derde en de vierde. Hun plek is in de assen van de boot.
	const std::vector<Opvarende>& opvarenden() const;
	bool aan_stuurboord() const;                  // daar zit de bemanning
	const Meters& meters() const;
	/// Pijlen, punten, wolletjes en meetgegevens van dit beeld (vlet_uitleg.cpp).
	const Uitleg& uitleg() const;
	// aan wal (vlet_wal.cpp): plek van de voeten, kant waar hij heen kijkt (0 = noord, met de klok mee), en hoe hij eruitziet
	bool te_voet() const;
	Punt loper() const;
	double loper_koers() const;
	double loper_vaart() const;
	double loper_oog() const;                   // m boven zijn voeten waar de camera naar kijkt
	const Lijf& lijf() const;
	double grondhoogte(double x, double z) const;
	/// Welk deel (0 tot 1) van de lijn van a naar b vrij is van muren, met een beetje afstand tot de muur: zo blijft de camera buiten de gebouwen.
	double vrij_zicht(const Punt& a, const Punt& b) const;
	// de motorboten (vlet_motorboot.cpp)
	int aan_stuur() const;                      // welke van motorboten() je vaart, of -1
	const std::vector<MotorBeeld>& motorboten() const;
	/// Het kaartje met de vlagen (minikaart.h); leeg als het uitstaat of in een les, parkoers of wedstrijd, want die hebben er zelf een.
	std::vector<MeterDing> kaartje(double breed) const;
	void neem_motorboot(int nr); void stap_over(int nr); void leg_motorboot(int nr, double x, double z, double koers);      // er meteen in, op zijn ligplaats of ergens anders (graden), of waar hij nu ligt, -1 je zeilboot; voor foto's en tests
	void neem_sleper(int nr);                   // er meteen in, op open water vlak voor je eigen boot (voor foto's en tests)
	Houding vaartuig() const;                   // de boot waar je in zit: een motorboot, anders de vlet
	/// Golven ten opzichte van dit punt op de kaart.
	const Golfplaatjes& golven(double x, double z);
	double waterhoogte(double x, double z) const;
	/// De golf achter de boot waar je in zit. Elk beeld: geeft hekgolf().begin() ja, reken dan elk blok(nr) uit (mag tegelijk).
	Hekgolf& hekgolf();
	/// Elk beeld na verder(): schroefwater, spetters en de afgemeerde vletten (vlet_effect.cpp). oog: de camera.
	const Groei& groei() const;      // de planten; verandert na laad niet meer
	void effecten(const Punt& oog);
	const std::vector<float>& rompen(double x, double z);      // waar geen water hoort (rompen.h), ten opzichte van dit punt
	/// Elk beeld na verder(): wat je om je heen hoort (klanken.h). oor: de camera; dag: 0 overdag, 1 avondzon, 2 schemering, 3 donker.
	const Klanken& klanken(const Punt& oor, int dag);
	Schroefwater& schroefwater();               // geeft begin() ja, teken dan elke baan(nr) (mag tegelijk)
	const EffectBeeld& effect() const; const FrituurBeeld& frituur() const; int bami_geworpen() const;
	const std::vector<VlagBeeld>& vlaggen() const; const std::vector<ZwaanBeeld>& zwanen() const;      // van dit beeld, op de kaart (vlaggen.h, zwanen.h)
	const std::vector<Houding>& liggers() const;      // waar de afgemeerde vletten nu liggen; volgorde van haven_vletten in scene.json

	// de zeillessen: les_spel.cpp vaart ze, les_scherm.cpp tekent ze
	void open_lessen(); std::string menu_stand(bool parkoersen) const;      // hoe ver je bent (oefenweg.cpp)
	void open_oefenen();                        // kies een oefening bij het ponton waar je bij vaart (vlet_ponton.cpp)
	bool oefent() const;
	bool begin_oefening(int ponton, const std::string& id, bool voordoen);      // meteen, zonder scherm
	const std::vector<Houding>& pontons() const;      // waar ze liggen, volgorde van lessen/pontons.cpp; leeg als dit gebied ze niet heeft
	static const char* ponton_model(int nr);
	static Punt ponton_licht(int nr);           // het toplicht in zijn mast, in de assen van het ponton

	// de dronevlucht voor het laadscherm (vlet_film.cpp)
	void begin_film();
	double film_tijd() const; bool film_klaar() const;
	Houding film_oog() const;
	void open_parkoersen();                     // baan_spel.cpp en baan_scherm.cpp
	void open_bouwen(const std::string& van = "");      // zelf een parkoers maken (bouw_scherm.cpp); van: begin met een kopie van dit parkoers
	/// De zelfgemaakte parkoersen: bestandsnaam zonder map, en wat erin staat, zoals data/courses/*.json. versie gaat omhoog als er iets te bewaren is.
	const std::map<std::string, std::string>& eigen_parkoersen(int& versie) const;
	void zet_eigen_parkoersen(const std::map<std::string, std::string>& teksten);      // bij het begin, na laad
	bool lessen_open() const;                   // in een les of parkoers, of in het scherm ervan
	bool in_les() const; bool vrij_verder() const;      // de boot vaart of ligt klaar voor een les of parkoers; een parkoers is gestopt en de boot vaart gewoon door
	bool scherm_open() const;                   // er staan knoppen in beeld: toetsen gaan naar scherm(). In een les ligt de boot dan stil
	/// Een beeld van het scherm verder. kijk_x, kijk_z = waar de camera heen kijkt.
	const std::vector<MeterDing>& scherm(double breed, double dt, const SchermInvoer& in, bool controller, double kijk_x, double kijk_z);
	/// Meteen een vaarles in, zonder scherm: voor de tests en de foto's.
	bool begin_les(const std::string& id, bool voordoen);
	bool begin_parkoers(const std::string& id, bool voordoen);
	void laat_voordoen();                       // de stuurautomaat vaart je les, baan of wedstrijd verder (voor tests en foto's)
	void pauzeer_les();
	/// Waar de gele pijl boven het water hoort, of nee.
	bool doel(Punt& waar) const; std::vector<Punt> keuzes() const;      // keuzes: de palen en bolders die je met een tros in de hand ook kunt kiezen
	const std::vector<Voorwerp>& voorwerpen(int& versie) const;
	std::string voortgang() const;              // sterren en diploma's als een regel tekst
	void zet_voortgang(const std::string& regel);

	// samen zeilen (vlet_samen.cpp); het scherm gaat via scherm(), net als dat van de lessen
	void open_samen();
	std::string samen_zet_open();               // zonder scherm: zet een spel open zoals de keuze is en ga erin (voor foto's); leeg als het lukt
	void sluit_scherm();                        // het scherm van samen zeilen dicht, je blijft meedoen
	bool samen() const;                         // je vaart nu met anderen: het menu zet het spel dan niet stil
	const std::vector<AndereLoper>& andere_lopers() const; const std::vector<Wolk>& wolken() const; const std::vector<SloepBeeld>& sloepen() const; void sloep_foto(int keer);      // en de spraakwolken van dit beeld (wolken.h) en de sloepen (sloep_beeld.h); keer: 0 naast een sloep, 1 bij de sluis
	std::string samen_keuze() const;            // naam en keuzes om te bewaren, als een regel tekst
	void zet_samen_keuze(const std::string& regel);
	void ook_server(const std::string& adres, const std::string& naam);      // een server op internet om ook naar te kijken
	/// Het gekozen spel is op een andere kaart: laad gebied, en geef doel daarna aan samen_verder.
	bool samen_reis(int& gebied, std::string& doel);
	void samen_verder(const std::string& doel);
	void samen_blijf(const std::string& reden);      // die kaart is er niet: toch niet op reis
	void open_instellingen();                   // instel_scherm.cpp; toetsen en voorkeuren gelden voor alle tochten (toetsen.h, voorkeuren.h)
	bool instellen() const;                     // dat scherm is open
	bool vraagt_toets() const;                  // er mag een nieuwe toets gekozen worden: geef die door in SchermInvoer::toets
	bool typt() const;                          // de letters gaan naar je naam of een adres, niet naar de boot; ook als er een toets gevraagd wordt
	void sluit_samen();                         // het spel gaat dicht
	void samen_klok(std::function<double()> klok);      // voor de tests: s, in plaats van de klok van de computer

	// jouw zeiler en jouw eigen vlet (vlet_eigen.cpp); versie gaat omhoog als er iets veranderde
	const eigen::Profiel& profiel(int* versie = nullptr) const;
	std::string profiel_tekst() const;          // om te bewaren
	bool zet_profiel(const std::string& tekst); // nee: de tekst is beschadigd
	bool kleed_nieuweling(int toeval);          // jouw zeiler, als je zelf nog niets koos
	void open_mijn_vlet(bool erin = true);      // vlet_scherm.cpp; erin: ga meteen in die boot zitten, dan zie je hem
	void open_zeiler(); bool eigen_open() const;      // zeiler_scherm.cpp; een van die twee is open
	bool in_eigen_vlet() const;
	EigenBeeld eigen_beeld() const;             // naam, nummer en beslag zoals ze nu op je vlet horen, en waar de camera naar kijkt

	// schade aan je eigen vlet (vlet_schade.cpp)
	bool zet_romp(const std::string& glb);      // de inhoud van vlet_romp.glb, een keer; nee: die klopt niet
	const eigen::Romp& romp() const;
	const eigen::SchadeBeeld& schade();         // krassen en kapotte lak, elk beeld opvragen
	const std::vector<eigen::Kuil>& kuilen(int& versie) const;      // de deuken; versie gaat omhoog als ze veranderen
	void doe_klap(const eigen::Klap& k);        // alsof je ergens tegenaan voer (voor foto's en tests)

	const KlusBeeld& klus() const;              // klussen in de botenloods (vlet_klus.cpp)
	const eigen::SchadeBeeld& hout_schade(int stuk);      // de plekken op KlusBeeld::hout
	const eigen::SchadeBeeld& reserve_schade();           // op de reservevlet, ook als je erin vaart
	bool in_reserve() const;                    // je vaart in de reservevlet
	bool tweede_te_zien() const; const AndereBoot& tweede_boot() const;      // de boot die je liet staan: in de loods, of afgemeerd (tweede_boot.cpp)
	void vul_haven(bool aan);                   // de boten van Maasgroep 18 aan hun steiger (ligplaatsen.cpp); standaard uit. ligplaatsen(): hoeveel, je eigen vlet is de laatste. schuin_achter(): rad, zo ver opzij hoort een camera op afstand m, anders hangt de Avontuur of de Thor ervoor
	double schuin_achter(double afstand) const; static int ligplaatsen(); bool ligplaats_te_zien(int nr) const; const AndereBoot& ligplaats_boot(int nr) const;
	const std::vector<AndereLoper>& klussers() const;     // scouts in de loods en op het terrein, en de sluiswachters; ook bij samen zeilen
	const HellingBeeld& helling() const;        // de botenhelling en de botenloods (helling_beeld.cpp)
	int laatste_stappen() const; double tijd() const;      // tijd: s, van het beeld
private:
	struct Binnen;
	std::unique_ptr<Binnen> b;
};
}  // namespace vletspel
