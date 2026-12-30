// Het binnenwerk van VletSpel, gedeeld door de vlet_*.cpp hiernaast. Unreal ziet dit bestand niet.
#pragma once
#include "meerlijnen.h"
#include "motor_tips.h"
#include "vlet_delen.h"

namespace vletspel {

using namespace zeil;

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
	MotorTips motor_tips;
	RibGevoel rib_gevoel;
	MiniKaart minikaart; RouteKaart routekaart;
	Golfplaatjes water;
	Hekgolf hek;
	static constexpr double LIG_Y = 0.12;      // m, zo hoog ligt een afgemeerde vlet in het water
	Schroefwater schroef;
	Spetters spetters; Deining deining; Vlaggen vlaggen; Zwanen zwanen; Rompen rompen;
	struct Schip { std::string soort; Houding boot; }; std::vector<Schip> schepen;    // die altijd in de haven liggen
	std::vector<Houding> liggers;
	EffectBeeld effect;
	double effect_tijd = 0.0, boot_y = 0.0;
	Klanken klanken;               // wat je om je heen hoort (vlet_klank.cpp)
	KlankStand klankstand;
	std::unordered_map<int64_t, float> bomen;      // hoeveel er per vak staan
	double klank_tijd = 0.0, klank_wacht = 0.0, klank_hijs = 0.0;
	struct AnderWas { Punt plek; double vx = 0.0, vz = 0.0; };
	std::vector<AnderWas> ander_was;
	std::vector<double> ketting_was; std::vector<bool> motor_liep;  // per motorboot, in het vorige beeld
	void tel_bomen(const Variant& scene); void kijk_rond(KlankStand& s);
	void luister(const Punt& oor, int dag); void luister_motoren(KlankStand& s); void luister_hol(KlankStand& s);
	void luister_anderen(KlankStand& s, double dt); void luister_wal(KlankStand& s); double draagt(const KlankStand& s, const Punt& van);
	int stoot = 0;                 // stootwillen: 0 opgeborgen, 1 buitenboord, 2 binnenboord
	AanBoord houdingen;            // hoe je in elke boot zit
	Bemanning mensen;              // in je eigen boot
	Wrikker wrikker; Roeier roeier; bool roei_wrik = false, blad_was = false;      // jij, met de zeilen neer (wrik_beeld.cpp), en de twee roeiers (roei_beeld.cpp); roei_wrik: jij wrikt mee
	Hozer hozer; Zwaardhand zwaardhand; Stootwillen stootwillen;      // wie er hoost, het zwaard bedient, en de stootwillen ophangt (hoos_beeld.cpp, zwaard_beeld.cpp, stootwil_beeld.cpp)
	void teken_wrikken(double dt); void teken_roeien(double dt); void roei_ander(AndereBoot& uit, double dt); void teken_hozen(double dt); void teken_zwaardhand(double dt); void teken_stootwillen(double dt); int middelste() const; Gewicht gewicht_nu(); void wrik_ander(AndereBoot& uit, double dt);
	Overboord overboord; std::vector<float> zat;      // zat: hoe je het laatst in je boot of motorboot zat; overboord: als je in- of uitstapt; bij welke motorboot, -1 je eigen boot (overboord_beeld.cpp)
	int overboord_boot = -1; Stand3 overboord_wal; const Lijf* mijn_zit() const;      // waar je stond toen je instapte; hoe je nu zit
	void begin_overboord(bool uit, int motor);
	void teken_overboord(double dt); void stap_zelf_over(double dt); void teken_drenkeling(double dt, const std::vector<Voorwerp>& spullen);
	void stap_over(Overboord& o, double dt, int motor, const Houding& vletplek, bool is_schouw, Lijf* zit, const std::vector<float>& zat, Lijf& loopt, const Stand3& wal, size_t wie = 0);      // wie: in Bemanning::wie, bij een motorboot
	bool open_boot(int motor) const;
	Vector2 mijn_zitplek() const;
	Vector3 schoot_hand[2];        // waar ze hun schoot het laatst vasthielden, en hoe ver ze hem vasthebben
	double schoot_vast[2] = {};
	PackedFloat32Array rimpel;
	double rest = 0.0, windkracht = 4.0, koers_som = 0.0, vaan_hoek = 0.0, loef = 1.0;
	int stappen = 0, vlaag_rij = 0;
	std::vector<float> vlaag_ruw, vlaag_oud, vlaag_nieuw; double vlaag_t0 = 0.0, vlaag_t1 = 0.0;      // de vlaag per vak voor hij verzacht is; de velden van t0 en t1 waar het beeld tussenin zit
	struct Vorm { Vector2 a, b; double r; bool boot; };
	std::vector<Vorm> vormen; boten::Palen palen;      // steigers, palen, kades en afgemeerde boten van de hele plas; en daaruit de palen waar een lijn achter blijft haken
	Vector2 vormen_bij = Vector2(1e9, 1e9);
	Klemmen klemmen;
	std::vector<Landvast> landvasten;
	struct Doeknet { int nu = 0, nv = 0; std::vector<double> u, v; } doeknet[2];      // gewichten voor grootzeil en fok (vlet_doek.cpp)
	bool zoals_godot = false;      // de zeilen precies zoals Godot ze tekent; alleen voor de test
	int vast = 0;      // 0 los, 1 aan een steiger, 2 met de neus aan een paal, 3 voor anker
	Beeld vorig, nieuw, beeld;
	Loopkaart kaart;
	Groei groei;
	Loper loper;
	Stappen voeten;
	Lijf lijf;                     // van jou, te voet; ieder ander begint als een kopie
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
		std::vector<Vorm> vormen; double geduwd = 9.0;                // steigers in de buurt; en s sinds iemand er met zijn boot tegenaan duwde (vlet_botsen.cpp)
		Hekgolf hek;
		boten::Sleep sleep;                                           // wat erachter hangt
		double kg = 1000.0;                                           // ongeveer, voor de schaduw aan een sleeplijn (samen_sleep.cpp)
		Vector3 oog_voor, hanepoot;                                   // waar een lijn aan zijn boeg vastzit; en waar de hanepoot aan stuurboord vastzit, 0 = geen
		void sleepmaten(const Variant& maat);                         // vlet_sleep.cpp
		std::unique_ptr<Schipdek> dek;                                // alleen als je erop kunt rondlopen (vlet_dek.cpp)
		int maten = 0;                                                // zoveel scouts varen er mee, naast de stuurman (meevaren.h)
		bool extra = false, weg = false;                              // extra: een RIB erbij voor samen zeilen; weg: die ligt nergens, tot iemand hem oproept
		bool volgt = false;                                           // iemand anders vaart hem (samen_anderen.cpp); boot is dan een VolgBoot
		std::unique_ptr<boten::Motorboot> echt;                       // en dit is zolang de echte
		Avontuurdek* hut = nullptr;                                   // hetzelfde dek, alleen bij de Avontuur (vlet_avontuur.cpp)
		bool drijft = false, door = false; double door_gas = 0.0, dek_koers = 0.0;      // je ging eraf en hij vaart leeg uit; of door, op de toeren waarop de motor stond; dek_koers: rad, toen de schipper voor het laatst meebewoog
		mutable Meerlijnen meer;                                      // waar zijn landvasten hier heen gaan
		Vorm vorm() const;
		double tot(double x, double z) const;      // m tot het boord
		boten::Wachtschip* wacht() const;          // ook als een ander hem vaart; niets bij andere boten
		bool thuis(double ruim) const;
	};
	/// Wat er in de stuurhut van de Avontuur beweegt, de riemen van het jeugdbestuursbootje en het tuig van de Aphrodite (zeilbeeld.h), na de waarden van boten::Waarde.
	enum Beeldwaarde { B_DAK = boten::WAARDEN, B_DAK_OP, B_RAAM, B_ZAK, B_ZAK_IN, B_DEUR_SB, B_PLANK_WEG, B_VERTROKKEN, B_OLIE, B_AMPERE, B_TEMPERATUUR, B_BLOK_OP, B_BLOK_IN, B_MAST, B_WANT_WEG, B_RIEM_WEG, B_RIEM_HOEK, B_RIEM_BB, B_RIEM_SB, B_ANKER, B_ANKER_WEG, B_LIER,
		B_ROER2, B_GIEK, B_GAFFEL, B_GAFFEL_OP, B_SPRIET_NEER, B_STAG_WEG, B_GROOT_OP, B_FOK_OP, B_KLUIVER_OP, B_ZWAARD_BB, B_ZWAARD_SB, BEELDWAARDEN };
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
	struct Eigen; std::unique_ptr<Eigen> eigen;      // jouw zeiler en jouw eigen vlet (eigen.h)
	struct Helling;                // de helling en de botenloods (helling.h)
	std::unique_ptr<Helling> helling;
	struct Klus; std::unique_ptr<Klus> klus;      // klussen in de botenloods (klus.h)
	bool als_club = false;         // je vaart in de boot van de club met het nummer van jouw eigen vlet, niet in die van jou
	bool samen_mee() const; struct Ligplaatsen; std::unique_ptr<Ligplaatsen> ligplaatsen;      // samen->doet_mee(); de steiger van Maasgroep 18 (ligplaatsen.h)
	struct Loods; std::unique_ptr<Loods> loods;      // de reservevlet en de klussende scouts (loods.h)
	SluisWacht sluiswacht; Wolken wolken;      // de sluiswachter bij elke sluis; wie iets zegt, krijgt een wolkje (wolken.h)
	Praters praters; void zet_praters(double dt, std::vector<AndereLoper>& uit);      // wie er op de wal van alles roept (praters.h)
	SluisKijkers sluiskijkers; Buurman buurman; void zet_buurman(double dt, std::vector<AndereLoper>& uit); Drenkeling drenkeling;     // en de wandelaars die blijven kijken; wie er in een les overboord ligt
	struct Vrij; std::unique_ptr<Vrij> vrij;      // andere boten bij vrij zeilen, en voorrang (vrij.h)
	struct Sloepen; std::unique_ptr<Sloepen> sloepen; void sluis_boten(std::vector<Vector2>& boten, std::vector<Vector2>& romp) const;      // sloepen van andere mensen (sloepen.h); wie er in de weg van de sluisdeuren kan liggen
	struct SluisGast; std::unique_ptr<SluisGast> gast;      // de vlet die met je mee de sluis in gaat (sluisgast.h)
	struct Golfburen; std::unique_ptr<Golfburen> golfburen;      // de golven van andere boten (golfburen.h)
	struct Botser; std::unique_ptr<Botser> botser; struct Meevaren; std::unique_ptr<Meevaren> mee; struct Slepen; std::unique_ptr<Slepen> slepen; struct Langszij; std::unique_ptr<Langszij> langszij; struct Voordek; std::unique_ptr<Voordek> voordek; struct Ole; std::unique_ptr<Ole> ole;      // met een tros op het dek van de Avontuur (voordek.h); wat er botst (botser.h); wie er meevaart (meevaren.h); elke boot achter elke motorboot (slepen.h); een boot langszij een ander schip (langszij.h); de voordekker als je alleen vaart (ole.h)
	struct Frituur; std::unique_ptr<Frituur> frituur;      // bamischijven op het balkon van Maasgroep 18 (frituur.h)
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
	void reken_vlagen(int rijen, double t); void volg_vlagen();
	void leg_veld(double x, double z);
	void vul_veld();
	void vul_luwte();
	void verzacht_vlagen(float* uit, int per) const;
	void zoek_vormen();
	Variant vormen_rond(const Vector2& p, double ruim) const;
	int zoek_wal(std::vector<Landvast>& uit);
	int kan_vast();
	void wissel_vast();
	void trek_lijnen();
	void houd_lijnen(const std::vector<double>& boven);
	double lijn_haal = 0.0;       // -1 doorhalen .. 1 vieren
	bool hulp_lijnen = false;     // de bemanning houdt de lijnen bij
	/// De handen van de fokkenmaat en de derde aan hun landvast: hoe ver ze hem vasthebben, hoeveel m/s er doorheen loopt, en hun slag.
	struct SluisHand { double f = 0.0, was = 0.0, loopt = 0.0, slag = 0.0; Vector3 oog; } sluis_hand[2];
	void teken_sluislijnen(double dt);
	double tot_boot();
	void zoek_buur(Gevoel& g, const Houding& boot) const;      // buurboot.cpp
	bool uitstap(double& x, double& z, double hoogstens = 0.8) const;      // hoogstens: m/s die de boot nog mag varen
	bool spring_af(int motor), kan_in();
	void in_uit(), laat_vlet_los();
	void loop(double dt, const Invoer& in);
	bool lees_motorboten(const Variant& beeld, const Variant& maten);
	void leg_motorboot(Motorplek& m);
	void leg_neer(Motorplek& m, double x, double z, double koers) { m.boot->leg(x, z, koers, plas.peil(x, z, env.sim_time)); }
	struct Zog { Vector3 was; double vaart = 0.0; bool er = false; } zog[Schroefwater::ZEILERS + Schroefwater::SLOEPEN];
	void volg_schroef(int nr, double dt);
	void volg_kielzog(int nr, const Houding& boot, double half_lang, double half_breed, double dt);
	void volg_boeg(int nr, double dt);
	void zet_vlaggen(double dt);
	void zet_zwanen(const Punt& oog, double dt);
	int kan_motorboot() const;
	void in_motorboot_stappen(int nr); void laat_varen();
	bool uit_motorboot(double& x, double& z, double hoogstens = 1.0, int nr = -1) const;
	void uit_motorboot_stappen();
	void vaar_motorboot(const Invoer& in); double wal_kant(const Motorplek& m) const;
	void stap_motorboten(); void laat_draaien(Motorplek& m) const;
	void roep_motorboot();
	Motorplek* schip();
	void draag(double t, double dt);
	void laat_stuur_los();
	void meters_dek();
	const boten::Ligging& ligging(const Motorplek& m) const;      // meerlijnen.cpp, tot en met lus
	bool wal_langs(const Motorplek& m, const Vector2& van, const Vector2& r, double kijk, Vector3& uit, double& ver) const; bool wal_opzij(const Motorplek& m, double x, double kant, double kijk, Vector3& uit, double& ver) const; bool paal_bij(const Motorplek& m, Vector3& wal, double& straal) const; void zoek_punten(const Motorplek& m, boten::Ligging& uit) const; bool oever_bij(const Vector2& p, double reik, Vector3& uit) const;
	const std::vector<Meerlijnen::Lijn>& meerlijnen(const Motorplek& m) const; bool aan_lijnen(const Motorplek& m) const; void volg_riemen(size_t nr, double dt, const Stand3& st, double* w); void wissel_riemen(Motorplek& m); void wissel_zeilen(Motorplek& m); void maak_meerlijnen(const Motorplek& m, const Stand3& st, std::vector<Houding>& uit) const;
	static void touw(std::vector<Houding>& uit, const Vector3& a, const Vector3& b, double hang, double r, int n); static void lus(std::vector<Houding>& uit, const Vector3& p, double straal, double r);
	void bestuur_avontuur(boten::Wachtschip& w, const Invoer& in);
	bool sluisbolders(const Vector3& p, const Vector3& voor, Vector3 rand[2], Vector3 bolder[2]) const;
	int bolder_bij();
	void wissel_bolder(); void doe_anker(boten::Wachtschip& w, int wat); Motorplek* bij_lier(); void anker_beeld(const Motorplek& m, const Stand3& st, double t, double* w, std::vector<Houding>& uit) const; void meters_anker(); void luister_anker(KlankStand& s, double dt);      // vlet_anker.cpp
	void stel_hut(Motorplek& m, double hut) const;
	void hut_waarden(const Motorplek& m, double hut, double* w) const;
	void maak_trossen(const Motorplek& m, const Stand3& st, std::vector<Houding>& uit) const;
	/// Van een andere boot: de lijnen van zijn ogen over de rand van de kade om de bolders; niets buiten een kolk.
	void kolk_lijnen(std::vector<Houding>& uit, const Stand3& boot, const Tuig& t) const;
	void meters_avontuur();
	void maak_sleeplijn(std::vector<Houding>& uit);
	void span_lijn(std::vector<Houding>& uit, const Stand3& boot, const Vector3& oog, const Vector3& haakpunt, double lang, double kracht, const boten::Omleiding* om = nullptr, bool andersom = false);
	void meters_sleep();
	void meng_motorboten(double t, double dt);
	void zet_schipper(MotorBeeld& uit, int nr, double dt, const std::vector<Stand3>& delen, const double* waarden);
	void meters_motorboot();
	void wissel_uitleg(uint32_t wat);
	void maak_uitleg(double dt);
	void kaart_verder(bool wissel);
	Vector2 hier() const; bool voorbij_kaart() const;
	void maak_pijlen(const Stand3& mee); void maak_punten(const Stand3& mee); void maak_stroom(const Stand3& mee);
	void maak_druk(); void maak_wol();
	void trek_stroom(size_t nr);
	void maak_meting();
	double vast_roer = NAN;      // met de muis gekozen, tot je weer zelf stuurt
	/// Wat de speler met het roer wil, -1..1.
	double helmstok(const Invoer& in);
	void bestuur(double dt, const Invoer& in);
	void wissel_wrikken(); void wissel_roeien(); void strijk_en_los(); void trek_riemen(double kracht, bool gestreken); int minst() const { return schouw ? 2 : 3; }      // minst: zoveel zijn er zeker aan boord
	void kies_wind(const Invoer& in);
	void gewone_wind();
	Vector2 mijn_plek() const;
	void gids(double dt, bool knop);
	// de sluis (vlet_route.cpp, vlet_sluis.cpp)
	struct Schutting {
		int nr = -1, van = -1;          // in de kolk van welke sluis, en door welke deuren je binnenkwam
		bool erdoor = false;           // je bent geschut en de sluis weer uit
	} schutting;
	bool brug_door = false;           // de mast lag al plat voor deze brug: dan ben je erdoor
	struct Tocht { enum { ELDERS, BEGONNEN, GEWEEST } coolhaven = ELDERS; Vector2 was; } tocht; void volg_tocht(const Vector2& ik); void volg_sluis(int nr, const Vector2& ik);      // BEGONNEN: je begon er, dus geen aankomst
	void zeg_sluis(int nr, const Vector2& ik);
	void hoor_sluis(int nr, const Vector2& ik);
	void leg_planken(const Vector2& ik);
	Ondergrond sluisvloer(double x, double z) const;
	void woel_sluis(const Vector3& oog, bool spat, double dt);
	Stand3 mast_stand(double plat_, double mast_x) const;
	void maak_mast(Beeld& uit) const;
	void maak(Beeld& uit);
	void maak_zwaard(Beeld& uit) const;
	void maak_zeil(Zeil& uit, SailCloth& doek, double hijs, const Stand3* giek_st, const Stand3* gaffel_st, double elev);
	void langs_stag(std::vector<Vector3>& v, bool is_schouw, double sterk) const; static FokPak maak_fokpak(bool is_schouw); static Houding fokpak_stand(const Vector3& hals, double hijs, double plat, bool is_schouw);      // vlet_fokpak.cpp
	void maak_schoten(double dt);
	RifRol rol;
	static void maak_rif(RifRol& rol, SailCloth& g, const ZeilVorm& net, bool is_schouw);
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
	void zoek_wegen(double kijk);           // aan wal (wegwijzer.cpp)
	ZeilKoers zeil_koers();      // voor de tips bij vrij zeilen
	void meng_beeld(double t, double dt);
};

/// Een rij van n punten van EnvState::gust_raw, maar een stuk sneller; test_vlagen.cpp legt ze naast elkaar.
void vlagenrij(EnvState& env, double x0, double stap, double z, double t, int n, float* uit);

}  // namespace vletspel
