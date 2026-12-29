// Wat je om je heen hoort: riet, bladeren, oever, vogels, jachthaven, en de zeilen, lijnen en het water van je eigen boot.
// Hier staat hoe hard en waar; wat er om je heen is, zoekt vlet_klank.cpp op, en afspelen doet VletKlanken.cpp. De opnames staan in assets/geluid.
#pragma once
#include <cstdint>
#include <vector>

#include "geluid.h"
#include "vogels.h"

namespace vletspel {

/// Opnames die doorlopen. Vanaf L_BUITENBOORD zijn het de motoren van boten waar je zelf niet in vaart.
enum Lus { L_RIET, L_BLAD, L_OEVER, L_STAD, L_KREKELS, L_VALLEN, L_KABBEL, L_VAART, L_RITSEL, L_KLAPPER, L_SCHOOT, L_ZWEM, L_TUIG, L_HIJS, L_WRIK, L_SLUIS_WATER, L_SLUIS_DEUR, L_SLUIS_LEK, L_BRUG, L_KINDEREN, L_WEG, L_ANKER_UIT, L_ANKER_OP, L_FRITUUR, L_ANDER_VAART, L_ANDER_KLAPPER,
	L_BUITENBOORD, L_BUITENBOORD_HOOG, L_DIESEL, L_SCHIP, L_SCHIP_HOOG, L_VIERTAKT, L_VIERTAKT_HOOG, LUSSEN };
extern const char* const LUS_OPNAME[LUSSEN];
/// Bij welke schuif van de instellingen een geluid hoort.
enum KlankGroep { K_NATUUR, K_MOTOR, K_EFFECT };
KlankGroep lus_groep(int lus);

/// Opnames die een keer klinken: naam_1 tot en met naam_aantal, naast die van de vogels (vogels.h).
struct LosseKlank { const char* naam; int aantal; };
extern const std::vector<LosseKlank> LOSSE_KLANKEN;

struct LusKlank {
	double sterkte = 0.0, toon = 1.0;      // 0..1, en zoveel sneller afspelen
	double kant = 0.0;                     // 0: overal om je heen, 1: precies van plek
	Punt plek;
};
struct EenKlank {
	const char* naam;
	int nr;                                // welke opname, vanaf 1
	KlankGroep groep;
	double sterkte, toon;
	Punt plek;
};

/// Iets wat om je heen verspreid ligt: hoeveel, en vanwaar gemiddeld (lengte 0..1).
struct Rondom { double veel = 0.0, x = 0.0, z = 0.0; };

/// De sluis waar je bij bent, hoe hard op de plek van je boot (0..1): het water door de schuiven, de draaiende deuren, en wat er tussen dichte deuren door lekt.
struct SluisKlank { double water = 0.0, deur = 0.0, lek = 0.0; Punt water_plek, deur_plek, lek_plek; };

/// Wat er nu is, op de kaart in m, m/s en rad.
struct KlankStand {
	Punt oor;
	int dag = 0;                           // 0 overdag, 1 avondzon, 2 schemering, 3 donker
	bool stad = true;                      // Rotterdam; anders Harderhaven
	bool binnen = false;                   // in een kajuit of de loods
	double wind = 0.0, golf = 0.0;         // hier, golf: Hs in m
	double oever = 0.0;                    // m tot de waterkant, + op het water
	Rondom riet, bomen, masten, kant;      // kant: waar de oever is
	// je eigen boot
	Punt boot;
	double vaart = 0.0, schijn = 0.0, op = 0.0;      // op: m/s omhoog
	double killen_groot = 0.0, killen_fok = 0.0;     // 0..1: zoveel van het zeil staat te klapperen; 0 als het neer is
	double giek = 0.0, schoot = 0.0;                 // rad, en de schoten samen (0 strak .. 2 los)
	int vast = 0;                          // 0 los, 1 aan de wal, 2 aan een paal, 3 voor anker
	bool zeilt = false, vol = false, droog = false;
	double vliegt = 0.0;                   // s dat een motorboot al los van het water is
	bool zwemt = false;
	double loop = 0.0;                     // m/s te voet of zwemmend
	bool stootwillen = false, hoost = false;         // buitenboord; er wordt gehoosd
	double hijst = 0.0, wrikt = 0.0, roeit = 0.0;      // roeit: hoe hard de bladen nu door het water gaan, 0..1
	// hijst: zo snel gaat er een zeil of het zwaard op of neer (deel per s); hoe hard je wrikt 0..1
	double klap = 0.0;                     // m/s van een botsing in dit beeld
	SluisKlank sluis;
	struct Anker { double uit = 0.0, op = 0.0; bool plons = false; Punt plek; } anker;      // de ankerketting van de Avontuur loopt uit of komt binnen, m/s; plons: het anker valt nu in het water
	std::vector<Dier> dieren;              // de vogels die er echt zwemmen (zwanen.h)
	struct Motor { double toeren = 0.0, gas = 0.0, ver = 0.0; Punt plek; } motor[KLANKEN];      // per soort motor (geluid.h) de luidste boot van een ander
	/// In dit beeld gestart of afgeslagen. eigen: die waar je zelf aan het stuur zit.
	struct Startsein { Klank klank; bool aan, eigen; Punt plek; };
	std::vector<Startsein> gestart;
	/// De andere zeilboot die je het best hoort: het water langs zijn romp, en zijn zeilen als ze klapperen.
	struct Ander { double hard = 0.0, ver = 0.0; Punt plek; } ander_vaart, ander_klapper;
	double kinderen = 0.0;                 // 0..1: het strand en de speelplekken in de buurt
	Punt kinderen_plek;
	double weg = 0.0;                      // 0..1: een drukke weg in de buurt; 1 is ernaast
	Punt weg_plek;
	double brug = 0.0;                     // 0..1: hoe dicht je bij een brug bent waar auto's over rijden, 1 is eronder
	Punt brug_plek;
	double frituur = 0.0; Punt frituur_plek;      // 1: de frituurpan op het balkon staat aan
	struct Bami { Punt plek; bool water; }; std::vector<Bami> bami;      // hier komt er in dit beeld een bamischijf neer
	double hol = 0.0;                      // 0..1: zoveel steen of beton om je heen: onder een brug, diep in de kolk
};

class Klanken {
public:
	/// Elk beeld. waar zegt of er op een plek riet, een boom of water is; de vogels zoeken daar een plek.
	void verder(const KlankStand& s, const Vogels::Waar& waar, double dt);
	/// Opnieuw begonnen of ergens anders heen: geen klap van de sprong.
	void vergeet();
	const LusKlank& lus(int nr) const { return lussen[nr]; }
	double aanloop() const { return start; }      // 0..1: zo hard klinkt je eigen motor al, de startmotor gaat eerst
	double galm() const { return hol; }           // 0..1
	bool dof() const { return binnen; }           // je zit binnen: alles van buiten klinkt dof
	const std::vector<EenKlank>& los() const { return eens; }      // alleen van dit beeld

private:
	LusKlank lussen[LUSSEN];
	std::vector<EenKlank> eens;
	Vogels vogels;
	bool eerste = true, zwom = false, was_vol = false;
	double giek_was = 0.0, giek_top = 0.0, schoot_was = 0.0, schoot_snel = 0.0, op_was = 0.0, vliegt_was = 0.0;
	double rust_golf = 0.0, rust_giek = 0.0, kraak = 4.0;
	double rust_wil = 0.0, hoos = 0.6, deur = 0.0;
	int was_vast = 0;
	double start = 1.0, start_t = 99.0, start_van = 0.0, start_tot = 0.0, hol = 0.0;
	bool binnen = false;
	uint32_t zaad = 77;
	double r();
	void aan_boord(const KlankStand& s, double dt);
	void motoren(const KlankStand& s, double dt);
	void eenmalig(const KlankStand& s, double dt);
	void roep(const char* naam, int aantal, KlankGroep groep, double sterkte, const Punt& plek);
};

/// Zo hard klinkt iets op ver meter, als het op dicht meter half zo hard is.
inline double afstand_deel(double ver, double dicht) { return dicht / (dicht + ver); }

}  // namespace vletspel
