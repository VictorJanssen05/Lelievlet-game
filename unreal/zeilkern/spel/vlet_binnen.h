// Het binnenwerk van VletSpel, gedeeld door de vlet_*.cpp hiernaast. Unreal ziet dit bestand niet.
#pragma once
#include <cmath>

#include "../boten/motorboten.h"
#include "../boten/wachtschip.h"
#include "../boten/sleep.h"
#include "../boten/vloot.h"
#include "../boten/zeilen.h"
#include "../bron/boat_physics.h"
#include "../wal/avontuurdek.h"
#include "../wal/scheepsdek.h"
#include "../wal/stappen.h"
#include "baan_scherm.h"
#include "deining.h"
#include "film.h"
#include "instel_scherm.h"
#include "les_scherm.h"
#include "minikaart.h"
#include "plas.h"
#include "rib_gevoel.h"
#include "ponton_scherm.h"
#include "schootloop.h"
#include "sluiswacht.h"
#include "spetters.h"
#include "stand3.h"
#include "vlet_spel.h"
#include "zeil_tips.h"

namespace vletspel {

using namespace zeil;
constexpr double STAP = 1.0 / 60.0;
constexpr int DOEK_NU = 18, DOEK_NV = 32;      // vakken van het zeildoek in beeld, langs het onderlijk en langs de mast

/// Alles wat je ziet na één rekenstap.
struct Beeld {
	Houding boot, deel[DELEN];
	std::vector<Houding> lijnen, leuvers;
	Zeil zeil[2];
	double tijd = 0.0, roer = 0.0;      // roer: -1..1
};

struct Lijn {
	int van, naar;      // 0 romp, 1 giek, 2 gaffel
	Vector3 a, b;
	double r;
};

/// Een lijn van de boot naar de steiger of een paal.
struct Landvast {
	Vector3 oog, wal;      // in de boot, en op de kaart
	double lang = 0.0;
	double vlak = 0.0;     // m, in de sluis: zo ver mag het oog opzij van de bolder; de bemanning viert en haalt in zoals het water loopt
};

/// Wat er per soort zeilboot anders is: de maten, de losse delen, het zeildoek en de stuurman (vlet_boot.cpp).
struct Tuig {
	Variant maten;                  // data/vlet_physics.json of data/schouw_physics.json
	ModelData model;
	double half_lang = 2.75, half_breed = 0.90;      // m, de romp als je ernaast zwemt
	Vector3 boeg{2.72, 0.66, 0.0}, hek_oog{-2.35, 0.48, 0.0};      // waar de landvasten aan de boot zitten
	std::vector<Lijn> lijnen;
	Vector3 giek, roer, roer_as, zwaard, zwaard_bb, vaan, hand[2][2];
	bool heeft_hand[2][2] = {};
	double gaffel_y = 0.0, gaffel_hoek = 0.0;
	int nu = 14, nv = 12;
	ZeilVorm vorm[2];
	Stuurman man;
	RompVak vak;
	/// Maten van gehesen zeilen, voor de boten van anderen (vlet_anderen.cpp).
	struct Doekmaat {
		SailCloth groot;
		Vector3 fok_hals;
		struct Fok { Vector3 top; double voet = 0.0, op = 0.0; } fok[2];      // gewoon en stormfok; voet 0: nog niet gemeten
		double roer_max = 0.0;
	} maat;
	void lees(const Variant& d);
	void verfijn(int fijn_u, int fijn_v);      // vlet_doek.cpp
	void leg_driehoeken();
};

struct VletSpel::Binnen : Tuig {      // het tuig van de boot waar je nu in vaart
	Tuig tuigen[2];                 // 0 vlet, 1 schouw
	bool schouw = false;
	const boten::Vloot* vloot = &boten::DE_PLAS;
	int boot_nr = boten::DRAAK, gekozen = boten::DRAAK;      // in vloot: waar je nu in vaart, en wat je koos
	Plas plas;
	EnvState env;
	BoatPhysics vlet;
	Variant invoer, start;
	SchootLoop schoot;
	Meters meters;
	ZeilTips tips;
	RibGevoel rib_gevoel;
	MiniKaart minikaart;
	Golfplaatjes water;
	Hekgolf hek;
	static constexpr double LIG_Y = 0.12;      // m, zo hoog ligt een afgemeerde vlet in het water
	Schroefwater schroef;
	Spetters spetters;
	Deining deining;
	Vlaggen vlaggen;
	Rompen rompen;
	struct Schip { std::string soort; Houding boot; };
	std::vector<Schip> schepen;    // die altijd in de haven liggen
	std::vector<Houding> liggers;
	EffectBeeld effect;
	double effect_tijd = 0.0, boot_y = 0.0;
	int stoot = 0;                 // stootwillen: 0 opgeborgen, 1 buitenboord, 2 binnenboord
	bool man_nieuw = false;
	PackedFloat32Array rimpel;
	double rest = 0.0, windkracht = 4.0, koers_som = 0.0, vaan_hoek = 0.0, loef = 1.0;
	int stappen = 0, vlaag_rij = 0;
	struct Vorm { Vector2 a, b; double r; bool boot; };
	std::vector<Vorm> vormen;      // steigers, palen, kades en afgemeerde boten van de hele plas
	Vector2 vormen_bij = Vector2(1e9, 1e9);
	std::vector<Landvast> landvasten;
	struct Doeknet { int nu = 0, nv = 0; std::vector<double> u, v; } doeknet[2];      // gewichten voor grootzeil en fok (vlet_doek.cpp)
	bool zoals_godot = false;      // de zeilen precies zoals Godot ze tekent; alleen voor de test
	int vast = 0;      // 0 los, 1 aan een steiger, 2 met de neus aan een paal, 3 voor anker
	Beeld vorig, nieuw, beeld;
	Loopkaart kaart;
	Groei groei;
	Loper loper;
	Stappen voeten;
	Lijf lijf;
	bool te_voet = false;
	std::vector<AndereBoot> anderen;
	int scouts = 3;                // aan boord, met de stuurman erbij; in lessen en wedstrijden altijd drie
	double plat = 0.0;             // 0 de mast staat, 1 hij ligt (vlet_route.cpp)
	std::vector<SluisKant> deuren;
	/// Een motorboot met zijn ligplaats en zijn losse delen (vlet_motorboot.cpp en motorboot_beeld.cpp).
	struct Motorplek {
		struct Draai { Vector3 as; int wat; double maal; };      // rad per eenheid van boten::Waarde of Beeldwaarde
		struct Schuif { Vector3 langs; int wat; };               // m per eenheid
		struct Deel { std::string naam; int ouder = -1, weg = -1; Vector3 plek; std::vector<Draai> draai; std::vector<Schuif> schuif; };      // weg: niet te zien als die waarde 1 is
		std::string sleutel, naam;
		std::unique_ptr<boten::Motorboot> boot;
		std::vector<Deel> delen;
		Vector2 lig, vormen_bij = Vector2(1e9, 1e9);
		double koers = 0.0, achter = 0.0, voor = 0.0, breed = 0.0;      // zijn romp: van en tot langs de boot, en de halve breedte
		Variant vormen = Variant::lijst({});                          // steigers in de buurt
		Hekgolf hek;
		bool sleept = false;                                          // heeft een beting om mee te slepen
		boten::Sleep sleep;
		std::unique_ptr<Schipdek> dek;                                // alleen als je erop kunt rondlopen (vlet_dek.cpp)
		bool extra = false, weg = false;                              // extra: een RIB erbij voor samen zeilen; weg: die ligt nergens, tot iemand hem oproept
		bool volgt = false;                                           // iemand anders vaart hem (samen_anderen.cpp); boot is dan een VolgBoot
		std::unique_ptr<boten::Motorboot> echt;                       // en dit is zolang de echte
		Avontuurdek* hut = nullptr;                                   // hetzelfde dek, alleen bij de Avontuur (vlet_avontuur.cpp)
		double dek_koers = 0.0;                                       // rad, toen de schipper voor het laatst meebewoog
		Vorm vorm() const;
		double tot(double x, double z) const;      // m tot het boord
		boten::Wachtschip* wacht() const;          // ook als een ander hem vaart; niets bij andere boten
		bool thuis(double ruim) const;
	};
	/// Wat er in de stuurhut van de Avontuur beweegt, na de waarden van boten::Waarde.
	enum Beeldwaarde { B_DAK = boten::WAARDEN, B_DAK_OP, B_RAAM, B_ZAK, B_ZAK_IN, B_DEUR_SB, B_PLANK_WEG, B_VERTROKKEN, B_OLIE, B_AMPERE, B_TEMPERATUUR, BEELDWAARDEN };
	boten::Insteek insteek;
	std::vector<Motorplek> motorboten;
	std::vector<MotorBeeld> motor_beeld;
	boten::MotorInvoer motor_in;
	std::unique_ptr<Film> film;    // de opname voor het laadscherm (vlet_film.cpp)
	int aan_stuur = -1;            // welke motorboot je vaart
	int sleper = -1;               // achter welke motorboot je eigen boot hangt (vlet_sleep.cpp)
	LesSpel les{vlet, env, plas, invoer};
	LesScherm scherm{les};
	InstelScherm instel;
	BaanSpel baan{vlet, env, plas, invoer};
	BaanScherm baan_scherm{baan};
	PontonSpel ponton{vlet, env, invoer, les.lijn};      // oefenen bij de zeilschool (vlet_ponton.cpp)
	PontonScherm ponton_scherm{ponton};
	lessen::Pontons vlotten;
	std::vector<Houding> vlot_beeld;
	size_t vaste_vormen = 0;       // daarna komen in vormen die van de pontons
	bool laad_pontons(const std::string& oefeningen);
	void draai_pontons();
	bool kan_oefenen() const;
	struct Samen;                  // samen zeilen (samen.h)
	std::unique_ptr<Samen> samen;
	struct Eigen;                  // jouw zeiler en jouw eigen vlet (eigen.h)
	std::unique_ptr<Eigen> eigen;
	struct Helling;                // de helling en de botenloods (helling.h)
	std::unique_ptr<Helling> helling;
	struct Klus;                   // klussen in de botenloods (klus.h)
	std::unique_ptr<Klus> klus;
	struct Loods;                  // de reservevlet en de klussende scouts (loods.h)
	std::unique_ptr<Loods> loods; SluisWacht sluiswacht;
	Binnen();
	~Binnen();

	Uitleg uitleg;
	struct Stroomlijn { std::vector<Vector3> punten; std::vector<uint32_t> kleuren; };      // kleur per stuk tussen twee punten
	std::vector<Stroomlijn> stroom;      // in de assen van de boot (vlet_lucht.cpp)
	int stroom_beurt = 0;
	Vector3 stroom_wind;
	double meet_wacht = 0.0;       // s tot de meetgegevens weer nieuw zijn

	bool bezig() const { return les.bezig() || baan.bezig(); }
	void koppel_les();
	void op_nieuwe_plek();
	void neem_boot(int nr);
	bool neem_tuig(int nr);        // alleen de boot zelf; ja: het is een andere soort
	void neem_vlet() { ponton.stop(); gewone_wind(); invoer["crew_count"] = 3; neem_boot((*vloot)[gekozen].schouw ? boten::DRAAK : gekozen); }
	void begin();
	void zet_wind() { zet_wind(GolfVeld::beaufort(windkracht)); }
	void zet_wind(double ms);
	void reken_vlagen(int rijen);
	void leg_veld(double x, double z);
	void vul_veld();
	void zoek_vormen();
	Variant vormen_rond(const Vector2& p, double ruim) const;
	int zoek_wal(std::vector<Landvast>& uit);
	int kan_vast();
	void wissel_vast();
	void trek_lijnen();
	double tot_boot();
	bool uitstap(double& x, double& z) const;
	bool kan_in();
	void in_uit();
	void loop(double dt, const Invoer& in);
	void laat_vlet_los();
	bool lees_motorboten(const Variant& beeld, const Variant& maten);
	void leg_motorboot(Motorplek& m);
	void volg_schroef(int nr, double dt);
	void zet_vlaggen(double dt);
	int kan_motorboot() const;
	void in_motorboot_stappen(int nr);
	bool uit_motorboot(double& x, double& z) const;
	void uit_motorboot_stappen();
	void vaar_motorboot(const Invoer& in);
	double wal_kant(const Motorplek& m) const;
	void stap_motorboten();
	void roep_motorboot();
	Motorplek* schip();
	void draag(double t, double dt);
	void laat_stuur_los();
	void meters_dek();
	bool kant_naast(const Motorplek& m) const;
	void bestuur_avontuur(boten::Wachtschip& w, const Invoer& in);
	int bolder_bij();
	void wissel_bolder();
	void stel_hut(Motorplek& m, double hut) const;
	void hut_waarden(const Motorplek& m, double hut, double* w) const;
	static void maak_trossen(const Motorplek& m, const Stand3& st, std::vector<Houding>& uit);
	void meters_avontuur();
	bool kan_haken();
	void sleep_los();
	void wissel_sleep();
	void trek_sleep();
	void maak_sleeplijn(std::vector<Houding>& uit);
	void span_lijn(std::vector<Houding>& uit, const Stand3& boot, const Vector3& oog, const Vector3& haakpunt, double lang, double kracht);
	void meters_sleep();
	void meng_motorboten(double t);
	void meters_motorboot();
	void wissel_uitleg(uint32_t wat);
	void maak_uitleg(double dt);
	void kaart_verder(bool wissel);
	void maak_pijlen(const Stand3& mee);
	void maak_punten(const Stand3& mee); void maak_druk(); void maak_wol();
	void maak_stroom(const Stand3& mee);
	void trek_stroom(size_t nr);
	void maak_meting();
	double vast_roer = NAN;      // met de muis gekozen, tot je weer zelf stuurt
	/// Wat de speler met het roer wil, -1..1.
	double helmstok(const Invoer& in);
	void bestuur(double dt, const Invoer& in);
	void wissel_wrikken(); void kies_wind(const Invoer& in);
	void gewone_wind();
	Vector2 mijn_plek() const;
	void gids(double dt, bool knop);
	// de sluis (vlet_route.cpp, vlet_sluis.cpp)
	void zeg_sluis(int nr, const Vector2& ik); void hoor_sluis(int nr, const Vector2& ik); void leg_planken(const Vector2& ik); void woel_sluis(const Vector3& oog, bool spat, double dt);
	Stand3 mast_stand(double plat_, double mast_x) const;
	void maak_mast(Beeld& uit) const;
	void maak(Beeld& uit);
	void maak_zwaard(Beeld& uit) const;
	void maak_zeil(Zeil& uit, SailCloth& doek, double hijs, const Stand3* giek_st, const Stand3* gaffel_st, double elev);
	void langs_stag(std::vector<Vector3>& v, bool is_schouw) const;
	void maak_leuvers(std::vector<Houding>& uit, const std::vector<Punt>& fok) const;
	void maak_banden(Beeld& uit) const;
	void langs_mast(std::vector<Vector3>& v, double mx) const;
	static void zeil_af(Zeil& uit, const std::vector<Vector3>& v, const ZeilVorm& vorm);
	void meet_doek(Tuig& t, BoatPhysics& boot);
	void meet_tuigen();
	struct ZeilStand {
		double hijs[2] = {1.0, 1.0};    // hoe ver grootzeil en fok gehesen zijn
		double plat = 0.0, rif = 0.0;   // plat: 1 als de mast ligt; rif: m doek om de giek
		bool stormfok = false;
	};
	void maak_ander(AndereBoot& uit, const BootStand& s, const Tuig& t, const ZeilStand& z);
	void stuur_ander(AndereBoot& uit, double roer, double dt);
	void maak_anderen(double t, double dt);
	static void maak_lijn(std::vector<Houding>& uit, const Vector3& a, const Vector3& b, double r);
	void lees_meters();
	void meng_beeld(double t, double dt);
};

}  // namespace vletspel
