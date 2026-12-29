// Mensen op de wal die van alles zeggen: het groepje op het balkon van Maasgroep 18 dat alles beter weet, de mannen met sterke verhalen bij het hek van Aeolus,
// en wie het welpenlokaal bewaakt. Dit is wat ze doen en zeggen; waar jij bent en hoe je vaart komt uit vlet_praters.cpp. De zinnen staan in praters_zinnen.cpp.
#pragma once
#include <map>
#include <memory>
#include <string>
#include <vector>

#include "../bron/gd.h"
#include "../helling/terrein.h"
#include "../wal/lijf.h"

namespace vletspel {

using Zinnen = std::vector<const char*>;
struct Verhaal { struct Regel { int wie; const char* zin; }; std::vector<Regel> regels; };

/// Waar het groepje op het balkon iets van vindt.
struct BalkonZinnen { Zinnen klap, nat, te_snel, veel_gas, te_langzaam, roeien, scheef, bak, grond, aangelegd, vertrekt, gewoon, avontuur_binnen, avontuur_weg, anderen, te_voet, op_balkon, bami, onder_elkaar, antwoord; };
extern const BalkonZinnen BALKON_Z;
extern const std::vector<Verhaal> VERHALEN;
extern const Zinnen WACHT_Z, WACHT_NOG, WACHT_WEG;

struct Prater {
	enum Groep { BALKON, AEOLUS, WELPEN } groep = BALKON;
	helling::Plek start, naar;                       // waar hij staat, en waar hij uit zichzelf heen kijkt
	int huid = 1, haar = 1, jas = 0, broek = 6;                      // eigen::HUID, HAAR en STOF
	helling::Plek p;
	double kijk = 0.0;                               // rad op het terrein, 0 = langs +a
	double kop = 0.0, kop_v = 0.0, op = 0.0, op_v = 0.0, vaart = 0.0;
	double zegt_t = 0.0, let_t = 0.0, zwaai_t = 0.0, armen = 0.0;      // armen: 0..1, zo ver houdt hij je tegen
	int let_op = -1;                                 // naar wie van zijn groep hij kijkt; -1 naar buiten
	std::string zegt;
	std::unique_ptr<Lijf> lijf;
	bool praat() const { return zegt_t > 0.0; }
};

class Praters {
public:
	/// Een boot die je vanaf het balkon ziet.
	struct Boot {
		int id = -1;
		helling::Plek p, voor, achter;
		double vaart = 0.0;                          // m/s
		bool avontuur = false;
	};
	struct Ziet {
		helling::Plek jij;
		double hoog = 0.7;                           // m boven het water waar je loopt
		bool te_voet = false, zwemt = false;
		bool telt = true;                            // nee: je vaart een les of een wedstrijd, dan houdt iedereen zijn mond
		Boot mijn;                                   // id -1: je loopt
		bool motor = false, vast = false, roeit = false, bak = false, grond = false, vol = false;
		double gas = 0.0, helling = 0.0;             // -1..1, graden
		int klappen = 0, worpen = 0;                 // hoe vaak je al ergens tegenaan voer, en hoeveel bamischijven er gegooid zijn
		std::vector<Boot> anderen;
	};

	Praters();
	void stap(double dt, const Ziet& z);
	/// Na stap, alleen voor wie je ziet: het lijf van wie[i].
	void beweeg(size_t i, double dt);

	std::vector<Prater> wie;
	static constexpr double BALKON_HOOG = 3.70;      // m boven het water, het dek van het balkon

private:
	struct Zak { std::vector<size_t> over; };
	std::map<const Zinnen*, Zak> zakken;             // elke zin komt een keer langs voor er een terugkomt
	zeil::RandomNumberGenerator gril;
	const char* pak(const Zinnen& uit);
	void zeg(Prater& q, const char* zin);
	void kijk(Prater& q, const helling::Plek& naar, double hoogte, double dt);
	void let_op(double dt, const Ziet& z);

	// balkon (praters_balkon.cpp)
	void balkon(double dt, const Ziet& z);
	const Zinnen* nieuws(const Ziet& z);             // er gebeurt net iets
	const Zinnen* mening(const Ziet& z);             // hoe het nu gaat
	const Boot* blikvanger(const Ziet& z) const;     // de boot waar ze naar kijken
	double stil = 6.0, traag = 0.0, antwoord = -1.0, lig_was = -1.0, naar_lig = 0.0;      // s tot ze weer iets vinden, dat je al bijna stilligt, tot er een antwoordt; m van de Avontuur tot zijn ligplaats, en m/s
	const Zinnen* laatst = nullptr;                  // waar ze het net over hadden, en hoe vaak achter elkaar
	int keer = 0, spreker = 0, klappen = 0, worpen = 0, boot = -2, schip = -1;
	bool was_vast = true, was_nat = false;

	// Aeolus
	void verhalen(double dt, const Ziet& z);
	std::vector<size_t> nog;
	int verhaal = -1;
	size_t regel = 0;
	double volgende = 2.0;

	// welpenlokaal
	void wacht(double dt, const Ziet& z);
	size_t zin = 0;
	double wacht_t = 0.0, weg_t = 99.0;
};

}  // namespace vletspel
