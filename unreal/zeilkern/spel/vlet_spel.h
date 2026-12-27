// Eén vlet op de plas: besturing, vaste rekenstappen en waar elk onderdeel staat. Unreal hoeft alleen nog te tekenen.
// Dit bestand gebruikt expres niets uit de zeilkern, zodat Unreal en de kern elkaars namen nooit zien.
// Alles in meters en in de assen van het spel: x = oost of boeg, y = omhoog, z = zuid of stuurboord.
#pragma once
#include <cstdint>
#include <functional>
#include <memory>
#include <string>
#include <vector>

#include "../wal/groei.h"
#include "../wal/loper.h"
#include "effect.h"
#include "hekgolf.h"
#include "knoppen.h"
#include "rompen.h"
#include "schroefwater.h"
#include "stuurman.h"
#include "uitleg.h"

namespace boten { struct Vloot; }

namespace vletspel {

/// Plek en stand van een onderdeel: de drie assen (met schaal erin) en het nulpunt.
struct Houding {
	Punt x{1.0, 0.0, 0.0}, y{0.0, 1.0, 0.0}, z{0.0, 0.0, 1.0}, plek;
	bool zichtbaar = true;
};

enum Deel { ROMP, GIEK, GAFFEL, RIJGLIJN, ROER, ZWAARD, LOPER, HENDEL, VAAN, MENSEN_BB, MENSEN_SB, MENS3_BB, MENS3_SB, MENS4_BB, MENS4_SB, STOOT_BUITEN, STOOT_BINNEN, MAST, STAGEN, DELEN, ZWAARD_BB = LOPER };      // de schouw heeft twee zijzwaarden, geen lopers en geen losse stagen. MENSEN is de fokkenmaat, dan de derde en de vierde aan boord
extern const char* const DEEL_NAAM[DELEN];

/// Wat de speler dit beeld doet. Vasthouden is -1..1 of ja/nee, een tik geldt één keer.
struct Invoer {
	double roer = 0.0;           // toetsen: -1 bakboord .. 1 stuurboord
	double stick = 0.0;          // controller, na de stuurkromme
	bool roer_midden = false;
	double grootschoot = 0.0;    // toetsen: -1 aantrekken .. 1 vieren
	double fokkenschoot = 0.0;
	double groot_trigger = 0.0;  // 0..1 aantrekken met de controller
	double fok_trigger = 0.0;
	double bemanning_voor = 0.0, uitzitten = 0.0;      // -1..1
	double piekeval = 0.0, onderlijk = 0.0, leioog = 0.0;
	bool fok_over = false, zwaard = false, hijs_groot = false, hijs_fok = false, stootwillen = false, wrikken = false, rif = false, stormfok = false, hozen = false;
	bool vanzelf_uitzitten = false, opnieuw = false, vastmaken = false;      // vastmaken: of losgooien; in een motorboot: je eigen boot aan de sleeplijn
	int rif_stap = 0;            // een rif erbij of eraf; rif zelf gaat na het laatste rif weer naar geen
	bool in_uit = false;         // uitstappen, of weer aan boord
	bool roep_motorboot = false; // de RIB naast je laten komen en instappen, of terug in de vlet
	LoopInvoer lopen;            // alleen als hij te voet is
	double gas = 0.0, motortrim = 0.0;      // alleen in een motorboot: -1 achteruit .. 1 vooruit, motor -1 naar binnen of neutraal .. 1 naar buiten; sturen met roer en stick
	double motortrim_naar = -1.0;           // de motor van de RIB meteen op deze stand, 0..1; -1 = laten staan
	int landvast = 0;            // op de Avontuur: deze los of vast, 1 tot 4; vastmaken doet ze allemaal
	bool stuurhut = false;       // en de stuurhut omlaag of omhoog
	int windkracht = 0;          // erbij of eraf, Bft
	int wind_draai = 0;          // keer 45 graden met de klok mee
	uint32_t toon = 0;           // welke uitleg aan of uit gaat (Toon in uitleg.h)
	bool scouts = false;         // een scout erbij aan boord, na vier weer twee
	bool sluis = false;          // de knop van de sluis (vlet_route.cpp)
	bool automaat = false;       // de proefvaart stuurt zelf naar koers_doel
	double koers_doel = 0.0;     // graden
};

/// Voor het scherm.
struct Meters {
	double vaart_kn = 0.0, koers = 0.0, helling = 0.0;      // graden, helling + = stuurboord
	double wind_uit = 0.0;       // graden: de streek waar de wind vandaan komt, zonder vlagen
	double wind_van = 0.0, windkracht = 0.0, wind_hoek = 0.0, wind_schijn = 0.0;      // hoeken t.o.v. de boeg, + = stuurboord
	double grootschoot = 0.0, fokkenschoot = 0.0, zwaard = 0.0, water_kg = 0.0;      // schoot 0 = strak, 1 = los
	double giek = 0.0, fok_z = 0.0;      // rad en m, + = het eind staat aan stuurboord
	double schijn_ms = 0.0, vaart_ms = 0.0, klap_ms = 0.0;      // schijnbare wind, vaart, en de hardste nieuwe botsing van dit beeld (0 = geen)
	int rif = 0, rif_max = 0;    // 0: deze boot kan niet reven
	double piekeval = 0.0, onderlijk = 0.0, leioog = 0.0, plaats = 0.0, uitzitten = 0.0;      // trim 0..1; plaats en uitzitten -1..1 (achterin en bakboord .. voorin en stuurboord)
	bool heeft_stormfok = false, heeft_stootwillen = false, wrikt = false, in_les = false;      // wrikt: allebei de zeilen neer; in_les: ook in een parkoers of wedstrijd
	bool grootzeil_op = true, fok_op = true, fok_bak = false, stormfok = false, stootwillen = false, hoost = false, vanzelf_uitzitten = true, aan_de_grond = false, vol = false;
	int vast = 0, kan_vast = 0;  // 1 aan een steiger, 2 met de neus aan een paal; kan_vast: wat hier zou kunnen
	bool te_voet = false, zwemt = false, kan_in = false, kan_uit = false;      // aan wal, en of je hier in of uit kunt stappen
	// een motorboot (motorboot_beeld.cpp)
	std::string motorboot, motor_soort, kan_motorboot;      // naam en sleutel van de boot die je vaart, en de naam van die waar je in kunt stappen; leeg = geen
	bool motor_vast = false, planeert = false, slaat_om = false;
	double gas = 0.0, toeren = 0.0, motortrim = 0.0, vliegt_s = 0.0;               // vliegt_s: zo lang al los van het water
	bool op_schip = false;       // deze motorboot heeft een dek: wie het stuur loslaat, staat er nog op (vlet_dek.cpp)
	bool op_dek = false, bij_wiel = false, in_kajuit = false;      // je loopt op dat dek, kunt het stuur pakken, bent binnen
	double motor_roer = 0.0;     // graden, + = stuurboord; alleen op de Avontuur (vlet_avontuur.cpp)
	std::string landvasten;      // welke er vastzitten: "koplijn, voorspring"
	bool landvast_vast[4] = {};
	std::string bolder;          // wat je bij deze bolder kunt doen: "koplijn losgooien"; leeg = geen
	bool stuurhut_laag = false;
	bool kan_haken = false;      // je kunt je eigen boot nu aan de lijn nemen
	std::string sleper;          // naam van de motorboot waar je boot achter hangt; leeg = geen (vlet_sleep.cpp)
	double sleep_n = 0.0;        // N in die lijn
	std::string sluis, brug;     // wat er bij deze sluis of lage brug te doen is; leeg = niets (vlet_route.cpp)
	bool sluis_knop = false;     // je kunt hier nu op de knop drukken
	uint32_t toon = 0;           // welke uitleg aanstaat (Toon in uitleg.h)
	int scouts = 3;              // aan boord, met de stuurman erbij
	std::string bericht;         // net veranderd, leeg = niets nieuws
};

struct Zeil {
	std::vector<Punt> punten, normalen;      // (nu + 1) x (nv + 1), in de assen van de boot; normaal van de bakboordkant
	std::vector<uint32_t> kleuren;           // 0xRRGGBBAA per punt: de druk op het zeil; leeg als die uit staat
	bool zichtbaar = true;
};

/// Iets dat in een les of parkoers op het water ligt. Een steiger ligt langs x en is lengte m lang; de rest is een model op ware grootte.
struct Voorwerp {
	enum Soort { BOEI_GEEL, BOEI_ROOD, BOEI_GROEN, BOEI_ORANJE, BOEI_WIT, DRENKELING, MIKPUNT, STEIGER, SOORTEN } soort = BOEI_GEEL;
	Punt plek;
	double draai = 0.0;          // rad om de y-as
	double lengte = 1.0;
	bool nu = false;             // het doel van nu
};

/// Een computerboot in een wedstrijd of de boot van een andere speler, met dezelfde modellen als de eigen vlet. De delen staan in de assen van die boot.
struct AndereBoot {
	int vloot = 0;                             // welke van vloot()
	std::string naam;
	Houding boot, giek, gaffel, rijglijn, roer, mast;
	bool schouw = false, bemand = true;        // bemand: er zit iemand aan het roer; de rest van de bemanning blijft altijd aan boord
	std::shared_ptr<Stuurman> man;             // wie er stuurt
	bool man_nieuw = false;                    // hij beweegt dit beeld
	bool stagen = true;                        // weg zolang de mast plat ligt
	bool aan_stuurboord = false;               // daar zit de bemanning
	int scouts = 3;                            // aan boord, met de stuurman erbij
	Zeil zeil[2];                              // zelfde net als zeilvorm()
};

/// Een andere speler die loopt of zwemt (samen_anderen.cpp).
struct AndereLoper {
	Punt plek;                                 // zijn voeten
	double koers = 0.0;                        // rad, 0 = noord
	const Lijf* lijf = nullptr;
	std::string naam;
	int vloot = 0;                             // zijn boot, voor de kleur van zijn naam
};

/// Welk stuk van de boot zijn vak in rompatlas.png laat zien: vanaf x0 en y0, w lang en h hoog (m). Wit is breedte m vanaf het midden.
struct RompVak {
	double x0 = 0.0, y0 = 0.0, w = 1.0, h = 1.0, breedte = 1.0;
};

/// Een motorboot die je zelf kunt varen. De delen staan in de assen van de boot; het model heet zoals het bestand in Bron.
struct MotorBeeld {
	struct Deel {
		std::string model;
		Houding stand;
		bool man = false;        // alleen te zien als hij bemand is
	};
	std::string sleutel, naam;
	Houding boot;
	std::vector<Deel> delen;
	Punt oog;                    // ogen van de stuurman, in de boot
	double kijk = 8.0;           // m, zo ver erachter hangt de camera
	std::vector<Houding> touwen; // landvasten, in de boot; zelfde model als lijnen()
	bool bemand = false;
	RompVak romp;                // waar geen water in hoort; breedte 0: overal dicht
};

/// Een paar sluisdeuren met zijn twee lampen; draai in rad om de y-as, langs x als hij 0 is.
struct SluisKant {
	int sluis = 0;
	Punt scharnier[2], lamp[2];
	double draai[2] = {};
	bool groen = false;
};

/// De oever ten westen van de plas als plaatje: 0..255 voor -32..32 m tot de oever, onder 0 is water. Leeg als er geen vaarroute is.
struct OeverPlaat {
	int breed = 0, hoog = 0;
	double x0 = 0.0, z0 = 0.0, cel = 5.0;
	std::vector<uint8_t> punten;
};

/// Vaste gegevens van een zeil.
struct ZeilVorm {
	std::vector<float> uv_bb, uv_sb;
	std::vector<int32_t> driehoeken_bb, driehoeken_sb;      // volgorde zoals Godot: met de klok mee is de voorkant
};

/// Plaatjes voor het water, vier getallen per punt.
struct Golfplaatjes {
	static constexpr int GOLF_B = 48, GOLF_H = 3, TAB_B = 5, TAB_H = 32, VELD = 128;
	static constexpr double VAK = 18.75, RAND = 1190.625;      // m, een vak van het veld en waar het begint
	std::vector<float> golven;      // elk beeld nieuw: [kx, kz, fase nu, k], [uitwijking x, z, bij de eerste: hoe ver de rimpelvlekken afdreven x, z], [rimpel x, z, k, fase nu]
	std::vector<float> tabel, veld; // alleen nieuw als versie omhoog gaat: vorm per Tp; Hs, Tp en de vlaag (1 = gewone wind) per vak; de vlagen lopen steeds door
	double tp_laag = 0.5, tp_hoog = 1.5, rimpel = 0.0;
	double veld_x = -RAND, veld_z = -RAND;      // waar het veld begint; op de vaarroute schuift het mee
	double kop = 10.0;              // zoveel keer steiler dan gewoon moet een golftop zijn om wit te worden
	int versie = 0;                 // gaat omhoog als tabel en veld veranderd zijn
};

/// Windstreek bij graden vanaf het noorden: "westen", "zuidwesten".
std::string windstreek(double graden);

class VletSpel {
public:
	VletSpel();
	~VletSpel();
	/// lees(naam) geeft de tekst van lelievlet.json, vlet_physics.json, vlet.json, stuurman.bin en die vier van de schouw, plas.json, scene.json, wsa1.json tot en met wsa4.json, oorzaken.json, de lijsten uit data/naamfilter, de parkoersen uit data/courses, kielzog.json, kielzog.bin, loopkaart.bin, groeikaart.bin, motorboot_beeld.json, motorboten.json, te_voet.json of te_voet.bin. Leeg als het lukte, anders wat er mis is.
	/// gebied: welke van GEBIEDEN (gebied.h); wat daar anders is, staat in een eigen map voor de naam.
	std::string laad(const std::function<std::string(const char*)>& lees, int gebied = 0);
	/// Begin (en begin opnieuw) op een andere plek van de kaart; koers in graden.
	void zet_start(double x, double z, double koers);
	const boten::Vloot& vloot() const;          // de boten van dit gebied
	/// Kiest een boot van vloot() (vlet_boot.cpp). boot_nr is waar je nu in vaart: in een les is dat altijd een vlet.
	void zet_boot(int nr);
	int boot_nr() const;
	bool schouw() const;
	std::string model(Deel d) const;            // naam van het model, leeg als deze boot dat deel niet heeft
	/// Windkracht in Beaufort, 0 tot 8.
	void zet_windkracht(double bft);
	/// Verder met dt seconden. Rekent in vaste stappen van 1/60 s en tekent daar vloeiend tussenin.
	void verder(double dt, const Invoer& in);

	Houding boot() const;
	Houding deel(Deel d) const;                 // in de assen van de boot
	const std::vector<Houding>& lijnen() const; // in de assen van de boot; het model is 1 m lang met straal 1 m
	const Zeil& zeil(int nr) const;             // 0 grootzeil, 1 fok
	const ZeilVorm& zeilvorm(int nr) const;
	const ZeilVorm& zeilvorm(int nr, bool schouw) const;
	const std::vector<AndereBoot>& anderen() const;      // leeg als je alleen vaart
	OeverPlaat oeverplaat() const;                // een keer nodig, bij het begin
	void peilen(double uit[4]) const;             // m boven de plas: Boezem, Schie en de twee kolken nu
	const std::vector<SluisKant>& sluisdeuren() const;   // leeg als dit gebied geen sluis heeft
	/// De man aan de helmstok; stuurman_nieuw: hij bewoog in dit beeld.
	const Stuurman& stuurman() const;
	bool stuurman_nieuw() const;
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
	void neem_motorboot(int nr);                // er meteen in, op zijn ligplaats (voor foto's)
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
	Schroefwater& schroefwater();               // geeft begin() ja, teken dan elke baan(nr) (mag tegelijk)
	const EffectBeeld& effect() const;
	const std::vector<Houding>& liggers() const;      // waar de afgemeerde vletten nu liggen; volgorde van haven_vletten in scene.json

	// de zeillessen: les_spel.cpp vaart ze, les_scherm.cpp tekent ze
	void open_lessen();
	void open_parkoersen();                     // baan_spel.cpp en baan_scherm.cpp
	bool lessen_open() const;                   // in een les of parkoers, of in het scherm ervan
	bool in_les() const;                        // de boot vaart of ligt klaar voor een les of parkoers
	bool scherm_open() const;                   // er staan knoppen in beeld: toetsen gaan naar scherm(). In een les ligt de boot dan stil
	/// Een beeld van het scherm verder. kijk_x, kijk_z = waar de camera heen kijkt.
	const std::vector<MeterDing>& scherm(double breed, double dt, const SchermInvoer& in, bool controller, double kijk_x, double kijk_z);
	/// Meteen een vaarles in, zonder scherm: voor de tests en de foto's.
	bool begin_les(const std::string& id, bool voordoen);
	bool begin_parkoers(const std::string& id, bool voordoen);
	void pauzeer_les();
	/// Waar de gele pijl boven het water hoort, of nee.
	bool doel(Punt& waar) const;
	const std::vector<Voorwerp>& voorwerpen(int& versie) const;
	std::string voortgang() const;              // sterren en diploma's als een regel tekst
	void zet_voortgang(const std::string& regel);

	// samen zeilen (vlet_samen.cpp); het scherm gaat via scherm(), net als dat van de lessen
	void open_samen();
	std::string samen_zet_open();               // zonder scherm: zet een spel open zoals de keuze is en ga erin (voor foto's); leeg als het lukt
	void sluit_scherm();                        // het scherm van samen zeilen dicht, je blijft meedoen
	bool samen() const;                         // je vaart nu met anderen: het menu zet het spel dan niet stil
	const std::vector<AndereLoper>& andere_lopers() const;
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

	double tijd() const;                        // s, van het beeld
	int laatste_stappen() const;

private:
	struct Binnen;
	std::unique_ptr<Binnen> b;
};

}  // namespace vletspel
