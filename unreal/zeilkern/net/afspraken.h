// Afspraken tussen de server en de spelers van samen zeilen: poorten, soorten berichten en wat erin staat. Iedereen rekent zijn eigen boot uit
// en stuurt waar die is; de server geeft dat door en bewaakt de klok, de wind, de spelers en de wedstrijd.
// Verandert er iets aan een bericht, maak VERSIE dan hoger: spelers met een andere versie komen er dan niet in.
#pragma once
#include <vector>

#include "pakje.h"
#include "sloep_staat.h"

namespace net {

constexpr int VERSIE = 13;
constexpr const char* SPELVERSIE = "2";                  // hoger als de kaarten of de boten veranderen: dan passen de spelers niet meer bij elkaar
// andere poorten dan het Godot-spel (48777 tot 48788), zodat allebei de servers op een computer kunnen draaien
constexpr int POORT = 48800;                             // het vaste spel; eigen spellen van spelers op de poorten erna
constexpr int ZOEK_POORTEN[] = {48790, 48791, 48792};    // "wie is er?" op de wifi
constexpr int KAMERS = 8, MAX_SPELERS = 8;
constexpr double STAND_ELKE = 0.05;                      // s, zo vaak gaan de standen rond
constexpr size_t NAAM_MAX = 14, SPELNAAM_MAX = 30;       // letters
constexpr size_t MAX_BERICHT = 4096;                     // bytes
constexpr int OEFENPONTONS = 3, OEFENINGEN = 32;          // hooguit; welke er zijn weet het spel (lessen/pontons.h)
constexpr int ROEPEN_MEEST = 32;                         // hooguit zoveel zinnen om te roepen (spel/roepen.h)
constexpr int MOTORBOTEN = 8;                            // hooguit zoveel motorboten in een gebied, met de extra RIB's
constexpr int CLUBBOTEN = 12, ZEILERS = MOTORBOTEN + CLUBBOTEN, BOTEN = ZEILERS + MAX_SPELERS;      // Vaartuig 0..: de motorboten, dan de lege vletten en schouwen aan de steiger op nummer van de vloot, en vanaf ZEILERS de zeilboot van elke speler
constexpr int MEE_MEEST = 12;                            // zoveel boten zonder iemand erin reken je hooguit uit: wat achter je hangt of nog uitdrijft

enum Bericht : uint8_t {
	// speler naar server
	HALLO = 1, STAAT, WENS, PAS, TROS, GOOI, SLOEPEN,
	// server naar speler
	WELKOM = 20, WEIGER, SPELERS, STANDEN, WIND, WEDLOOP, VAARTUIGEN, MELDING, SLUIZEN, PAS_VAN, KAR, ROEP_VAN, ANKER_VAN, LANDVAST_VAN, TROS_VAN, GOOI_VAN, SLOEPEN_VAN,
	// heen en terug
	PEIL = 40,
};

/// Een vlet of schouw: plek op de kaart (m), stand (rad) en vaart (m/s).
struct BootStaat {
	int nr = 0;                                                // welke van de vloot; loopt gelijk met zijn plek, Speler::boot is er eerder of later
	double x = 0.0, y = 0.0, z = 0.0, yaw = 0.0, duik = 0.0, helling = 0.0;
	double vx = 0.0, vz = 0.0, draai = 0.0;
	double giek = 0.0, fok = 0.0, roer = 0.0, wind = 0.0;      // wind: schijnbaar, + van stuurboord
	double mast = 0.0;                                         // 0 staat, 1 ligt plat (onder een lage brug)
	bool groot_op = true, fok_op = true, vast = false;
	bool onbemand = false;                                     // niemand aan het roer; de anderen blijven aan boord
	int scouts = 3;                                            // 2 tot 4, met de stuurman erbij
	double rif = 0.0;                                          // m doek om de giek
	bool stormfok = false;
	bool wrikt = false, roeit = false;                         // de stuurman staat aan de wrikriem; er roeien er twee
};

/// Iemand die loopt of zwemt. Aan dek van een schip is zijn plek die in de assen van het schip: dan schuift hij niet over het dek als dat vaart.
struct LoperStaat {
	double x = 0.0, y = 0.0, z = 0.0, koers = 0.0, vaart = 0.0, buk = 0.0;
	int soort = 0;               // vletspel::LijfStand::Soort
	int spul = -1;               // gereedschap in de hand bij het klussen (eigen::Spul), SPUL_BAMI, of -1
	int dek = -1;                // de motorboot waar hij op staat (koers dan ook vanaf de boeg), of -1 als hij aan wal is
	int tros = -1;               // welke landvast van dat schip hij in zijn handen heeft, of -1
};

/// De botenkar terwijl een speler hem heeft, in de assen van het terrein van Maasgroep 18 (helling/terrein.h).
struct KarStaat {
	bool vrij = false;           // van de rails af, los over het erf
	bool vol = false;            // er staat een boot op
	double a = 0.0, d = 0.0, hoek = 0.0;
	int helpers = 0;             // zoveel scouts trekken of duwen mee
};
constexpr int HELPERS_MEEST = 12, LOODSPLEKKEN = 3, SPUL_BAMI = 13;      // SPUL_BAMI: een bamischijf van het balkon

/// Een landvast van de Avontuur die vastzit, zoals boten::Trossen::Lijn. Plekken op de kaart.
struct LijnStaat {
	bool vast = false, bakboord = false, recht = false;      // recht: van de bolder aan die kant meteen over het boord
	bool hand = false, sluis = false, om_paal = false, elders = false, zelf = false;      // zelf: de lengte is met de hand gezet
	double wal[3] = {}, om[3] = {};      // om: de bolder op de kade, alleen in een sluis
	double straal = 0.0, lengte = 0.0, spanning = 0.0, worp = 1.0;      // m, m, N
};
constexpr int TROSSEN = 4;

/// Het anker van de Avontuur (boten/anker.h): fase zoals daar, m ketting buitenboord en hoeveel het er worden, waar het ligt en hoe diep.
struct AnkerStaat {
	int fase = 0;                // 0: het zit in de kluis, dan gaat de rest niet mee
	bool grond = false;
	double ketting = 0.0, doel = 0.0, x = 0.0, z = 0.0, bodem = 1.3;
	double lier = 0.0, krabt = 0.0;      // rad en m/s
};
constexpr int ANKER_FASEN = 4;
constexpr double KETTING_MEEST = 100.0;

/// Een motorboot; de zijkant volgt uit de andere twee assen.
struct MotorStaat {
	double x = 0.0, y = 0.0, z = 0.0;
	double ax[3] = {1.0, 0.0, 0.0}, ay[3] = {0.0, 1.0, 0.0};      // zijn boeg en zijn mast
	double vx = 0.0, vy = 0.0, vz = 0.0;
	double w[8] = {};            // boten::Waarde
	bool vast = true;
	LijnStaat lijnen[TROSSEN];
	AnkerStaat anker;
};

/// Alles van een speler op een tijdstip van de server.
struct Staat {
	double t = 0.0;
	BootStaat boot;
	bool te_voet = false;
	LoperStaat loper;
	int motor = -1;              // welke motorboot hij vaart, of -1
	MotorStaat vaartuig;
	std::vector<std::pair<int, MotorStaat>> mee;      // wat hij verder uitrekent: Vaartuig, en hoe die ligt
	struct Trek { int nr = 0; double x = 0.0, z = 0.0; };
	std::vector<Trek> trek;      // N op de kaart: zo hard trekt de lijn achter Vaartuig nr aan de boot die daar hangt, en die een ander uitrekent
	struct Duw { int nr = 0; double x = 0.0, z = 0.0, draai = 0.0; };
	std::vector<Duw> duw;        // zijn motorboot ligt langszij Vaartuig nr, dat een ander uitrekent: N op de kaart, en Nm naar stuurboord
	bool droog = false, kaal = false;      // zijn boot staat op de kar of in de loods; en mast, zeilen en roer zijn eraf
	int loods = -1;              // op deze plek in de botenloods, of -1
	bool heeft_kar = false;
	KarStaat kar;
};

struct Speler {
	int id = 0;
	std::string naam;
	int boot = 0;                // welke van de vloot van dit gebied
	int plek = 0;                // startplek, 0 is de eerste
	bool beheerder = false;
	// oefent bij een ponton van de zeilschool: welk, welke oefening, en zijn plek in de rij (laagste eerst)
	int ponton = -1, oefening = 0, beurt = 0;
};

struct Hallo {
	int versie = VERSIE;
	std::string spelversie, naam, sleutel;      // sleutel: van wie het spel opende, die is de beheerder
	std::string zelfde;          // willekeurig, elke keer dat het spel start: hieraan ziet de server dat iemand terug is van wie de verbinding wegviel
	int boot = 0;
};

constexpr double HARDSTE_WIND = 6.0;      // Beaufort: harder waait het nergens in het spel

struct Wind {
	double bft = 4.0, van = 225.0;      // graden, kompas
};

struct Welkom {
	int id = 0, gebied = 0;
	bool race = false, beheerder = false;
	std::string spelnaam;
	Wind wind;
};

/// Hoe een wedstrijd ervoor staat. Elke speler legt zelf de baan uit (die volgt uit soort en wind) en meldt hoe ver hij is.
struct Wedloop {
	enum Fase { WACHT, AFTELLEN, BEZIG, UITSLAG } fase = WACHT;
	int soort = 0;               // wedstrijd::RaceSoort
	int ronde = 0;               // gaat omhoog als iedereen opnieuw klaar moet liggen
	int aftellen = 60;           // s, van "start" tot de toeter
	bool zelf_start = true;      // de beheerder drukt op start; anders gaat het vanzelf
	double start_t = 0.0;        // tijd van de toeter
	struct Vaarder {
		int id = 0, poort = 0;   // het volgende doel
		double tijd = -1.0;      // s met straf, of -1 zolang hij vaart
		bool gestopt = false;
		std::string naam;        // blijft staan als hij weggaat
	};
	std::vector<Vaarder> vaarders;      // wie voor ligt staat bovenaan
};

/// Een verzoek van een speler.
struct Wens {
	enum Soort { BOOT, WIND, MOTOR, LAAT_MOTOR, RACE_KEUS, RACE_START, RACE_OPNIEUW, VOORTGANG, SLUIS, MELD_NAAM, OEFEN, KAR, ROEP, LIJN, LIGT, ANKER, LANDVAST, RAAK, LANGS } soort = BOOT;
	int nr = 0;                  // boot, motorboot, soort baan, volgende poort, sluis, of de speler van wie je de bootnaam meldt
	double a = 0.0, b = 0.0;     // WIND: bft en graden; RACE_KEUS: aftellen en zelf_start; VOORTGANG: tijd (-1 onderweg, -2 gestopt) en meters tot het doel; SLUIS: tijd van de druk op de knop en de kant die opengaat; OEFEN: a = welke oefening bij ponton nr, of -1 als hij stopt; KAR: nr 1 pakken, 0 teruggeven, en a = waar hij dan op de rails staat; ROEP: nr = welke zin (spel/roepen.h); ANKER: motorboot nr; LIJN: achter Vaartuig nr hangt nu Vaartuig a (-1: los), b = m lijn, onder nul: aan zijn achterkant; LIGT: Vaartuig nr ligt stil
	// BOOT: nr van de vloot, a = 1 als een andere ook goed is, b = 1 als hij er vanaf de kant in stapt; LANDVAST: de zeilboot van speler nr vastmaken of losgooien; RAAK: ik duw de lege boot nr weg en reken hem uit tot hij stilligt; LANGS: Vaartuig nr legt aan langszij Vaartuig a (-1 los)
	int ronde = 0;               // bij VOORTGANG en LIJN
};

/// Iemand op het dek van een motorboot die een ander uitrekent: leg deze landvast, of gooi hem los.
struct Tros {
	enum Soort { LOS, PAAL, SLUIS, THUIS, STRAKKER, LOSSER } soort = LOS;      // THUIS: aan de bolder van zijn eigen steiger; STRAKKER en LOSSER: even aan een vaste lijn trekken
	int wie = 0, motor = 0, lijn = 0;      // wie: de server vult het in
	double wal[3] = {}, om[3] = {}, straal = 0.0;
};

/// Een bamischijf die iemand net gooide, op de kaart in m en m/s. Waar hij landt, rekent ieder zelf uit; daarom gaat de wind mee.
struct Worp {
	int wie = 0;                 // vult de server in, en ook oud: s geleden
	double p[3] = {}, v[3] = {}, wind[2] = {}, oud = 0.0;
};
constexpr double WORP_BLIJFT = 300.0, WORP_RUST = 0.4, WORP_HARD = 40.0;      // s dat de vlek te zien is, s tussen twee worpen, en m/s
constexpr size_t WORPEN_MEEST = 60;

/// Wie een boot vaart (0 niemand; van een zeilboot vanaf ZEILERS: van wie hij is) en waar hij het laatst lag; bekend: iemand heeft hem al eens verplaatst. rekent: wie zegt waar hij is.
/// Dat is de schipper, en zonder schipper wie hem sleept, tot hij stilligt.
struct Vaartuig {
	int schipper = 0, rekent = 0;
	bool bekend = false;
	MotorStaat staat;
	int na = -1;                     // het Vaartuig dat er direct achter hangt. Elk heeft er hooguit een achter zich; aan een schip mogen wel meer sleepboten trekken
	bool na_om = false;              // en dat hangt met zijn achterkant aan de lijn
	double na_lang = 0.0;            // m lijn toen hij werd vastgemaakt
	int langs = -1;                  // hij ligt vast langszij dit Vaartuig
};

/// Van een sluis: welke kant opengaat en wanneer er op de knop gedrukt is; de rest volgt daaruit (route/sluizen.h).
struct Sluisstand {
	int kant = 0;                // telt pas als toen > -1000: tot dan zoals het spel begint
	double toen = -1000.0;
};
constexpr int SLUIZEN_MEEST = 4;

/// De botenkar op de helling: wie hem heeft (0 niemand), en waar hij het laatst op de rails bleef staan.
struct Kar {
	int wie = 0;
	double d = -2.0;             // m; helling::D_ONDER, klaar onder water
};

void pak(Schrijver& s, const Staat& v);
bool lees(Lezer& l, Staat& v);
void pak_duw(Schrijver& s, const Staat& v);      // afspraken_boten.cpp
void lees_duw(Lezer& l, Staat& v);
void pak(Schrijver& s, const MotorStaat& v);
void lees(Lezer& l, MotorStaat& v);
void pak(Schrijver& s, const AnkerStaat& v);
void lees(Lezer& l, AnkerStaat& v);

Bytes pak_hallo(const Hallo& h);
bool lees_hallo(const Bytes& b, Hallo& h);
/// Wie het spel moet bijwerken, gezegd tegen wie versie "jij" heeft.
std::string versie_zin(const std::string& jij, const std::string& ander);
Bytes pak_welkom(const Welkom& w);
bool lees_welkom(const Bytes& b, Welkom& w);
Bytes pak_spelers(const std::vector<Speler>& s);
bool lees_spelers(const Bytes& b, std::vector<Speler>& s);
Bytes pak_wind(const Wind& w);
bool lees_wind(const Bytes& b, Wind& w);
Bytes pak_wedloop(const Wedloop& w);
bool lees_wedloop(const Bytes& b, Wedloop& w);
Bytes pak_vaartuigen(const std::vector<Vaartuig>& v);
bool lees_vaartuigen(const Bytes& b, std::vector<Vaartuig>& v);
Bytes pak_tros(Bericht soort, const Tros& t);
bool lees_tros(const Bytes& b, Tros& t);
Bytes pak_worp(Bericht soort, const Worp& w);
bool lees_worp(const Bytes& b, Worp& w);
void pak_lijnen(Schrijver& s, const MotorStaat& v);
void lees_lijnen(Lezer& l, MotorStaat& v);
/// Iemand anders staat bij de lier van een schip dat jij uitrekent: laat zakken of haal op.
Bytes pak_anker(int id, int motorboot);
bool lees_anker(const Bytes& b, int& id, int& motorboot);
/// Speler id, op de kant, maakt jouw zeilboot vast of gooit hem los.
Bytes pak_landvast(int id);
bool lees_landvast(const Bytes& b, int& id);
Bytes pak_sluizen(const std::vector<Sluisstand>& v);
bool lees_sluizen(const Bytes& b, std::vector<Sluisstand>& v);
Bytes pak_kar(const Kar& k);
bool lees_kar(const Bytes& b, Kar& k);
/// Speler id roept zin nr.
Bytes pak_roep(int id, int nr);
bool lees_roep(const Bytes& b, int& id, int& nr);
Bytes pak_wens(const Wens& w);
bool lees_wens(const Bytes& b, Wens& w);
/// Een los zinnetje: MELDING of WEIGER.
Bytes pak_zin(Bericht soort, const std::string& zin);
std::string lees_zin(const Bytes& b);
/// Weg met regeleinden en andere rare tekens, en hooguit zoveel letters.
std::string nette_tekst(const std::string& tekst, size_t hooguit);
/// Hetzelfde voor een bijnaam: hooguit NAAM_MAX letters, en leeg wordt "Zeiler".
std::string nette_naam(const std::string& naam, const std::string& anders = "Zeiler");

}  // namespace net
