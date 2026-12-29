// Iedereen aan boord van een boot: de stuurman met de helmstok in zijn hand, de anderen op hun bank, en allemaal kijken ze rond en hangen ze tegen
// de helling in. Wie het is en wat hij aanheeft staat in eigen/zeiler.h, hoe hij zit in aan_boord.h.
#pragma once
#include <memory>
#include <vector>

#include "../eigen/eigen_staat.h"
#include "../wal/lijf.h"
#include "meeleven.h"
#include "overstap.h"
#include "rijder.h"
#include "stuurhand.h"
#include "stuurman.h"
#include "verzitten.h"
#include "zitplan.h"

namespace vletspel {

struct Opvarende {
	std::shared_ptr<Lijf> lijf;
	eigen::Zeiler kleren;
	bool zichtbaar = false;
};

/// Wat de bemanning van de boot voelt.
struct Gevoel {
	double helling = 0.0;                  // rad naar stuurboord
	double stamp = 0.0;                    // rad, boeg omhoog
	double draait = 0.0;                   // rad/s naar bakboord
	Omgeving om{};                           // de giek en de schoten
	std::array<double, 3> buur{};          // waar de dichtstbijzijnde andere boot met mensen is, in de assen van de boot (buurboot.cpp)
	double ver = 1e9;                      // m daarheen
	Beleefd beleefd{};                     // alleen voor wie een les of parkoers vaart
	Gewicht gewicht{};                     // waar je de bemanning wilt hebben; alleen in je eigen boot
};

/// Rondkijken: om de paar tellen naar iets anders, de een vaker dan de ander.
class Blik {
public:
	/// voor: waar zijn gezicht in zijn houding heen wijst. loef: 1 als hij aan stuurboord zit, -1 aan bakboord, 0 in het midden.
	Leven volg(double dt, const Gevoel& g, const std::array<double, 3>& voor, double loef, bool stuurt, uint32_t eigen);
	/// Hij kijkt nu zoveel s naar de andere boot in de buurt.
	void naar_boot(double s) { buur = true; wacht = s; }
private:
	uint32_t zaad = 0;
	double tijd = 0.0, wacht = 0.0;
	bool buur = false;                                    // hij kijkt naar een andere boot
	double doel_x = 1.0, doel_y = 0.0, doel_z = 0.0;      // richting in de boot
	Leven nu;
	double snel_kijk = 0.0, snel_op = 0.0;
	double krom = 0.0, scheef = 0.0;                      // hoe hij altijd net anders zit dan een ander, rad
	double verzit = 0.0, stap[2] = {1.0, 1.0};            // s tot hij zijn voeten verzet of zijn handen verlegt, en hoe ver hij daarmee is
	double voet_van[2][2] = {}, voet_naar[2][2] = {}, hand_van[2] = {}, hand_naar[2] = {};
	void ga_verzitten(double dt);
	void kies_plek(int kant);
	double kans();
};

class Bemanning {
public:
	static constexpr int PLEKKEN = 4;      // stuurman, fokkenmaat, derde, vierde
	/// aantal: met de stuurman erbij. nummer: van de boot, zo zitten er in elke boot andere mensen.
	void volg(double dt, const AanBoord& houding, const Lijf& mal, bool schouw, double roer, int kant, int aantal, const Gevoel& g, int nummer);
	/// Wat ze voelen, uit de assen van de boot op de kaart: x naar de boeg, en hoe ver de as naar stuurboord omhoog wijst.
	Gevoel voel(double dt, double x_x, double x_y, double x_z, double z_y);
	/// Iemand in een motorboot, in de assen van zijn plek; w: wat hij vasthoudt.
	void stuur_motor(double dt, const AanBoord::Stand& stand, const Lijf& mal, const Gevoel& g, int nummer, const Stuurwerk& w);
	/// Iemand die meevaart in een motorboot (bemanning_mee.cpp), of juist niet meer.
	void mee(double dt, size_t i, const AanBoord::Stand& zit, const Stand3& van_man, const Lijf& mal, const Gevoel& g, double loef, uint32_t nummer, const eigen::Zeiler& kleren);
	void verberg(size_t i);
	const Rijder& aan_motor() const { return rijder; }
	/// De stuurman ben jij of een andere speler.
	void kleed(const eigen::Zeiler& z) { wie[0].kleren = z; }

	std::vector<Opvarende> wie = std::vector<Opvarende>(PLEKKEN);
	/// De houding van de stuurman aan de kant waar hij zit of heen gaat.
	const Stuurman& aan_roer() const { return stuurman[nu_kant]; }
	/// Hoe ver iedereen naar de andere kant is, en waar het eind van zijn schoot is (0 de grootschoot, 1 de fokkenschoot).
	const Overstap& gang(int i) const { return overstap[i]; }
	/// Wie er het dichtst bij het midden op de middelste bank zit, -1: niemand.
	int midden(int kant) const { return plan.midden(kant); }
	Bank zit_op(int i) const { return op_bank[i]; }
	bool verzit(int i) const { return loopt[i].bezig(); }
private:
	Stuurman stuurman[2];                  // bakboord, stuurboord
	Overstap overstap[PLEKKEN];
	Rijder rijder;
	Meeleven leeft_mee;
	Zitplan plan;
	Verzitten loopt[PLEKKEN];
	Bank op_bank[PLEKKEN] = {ACHTERDEK, BANKEN, BANKEN, BANKEN};      // waar ze zitten, of heen lopen; BANKEN: nog niet aan boord
	int was_schouw = -1;
	Bank kwam_van[4] = {BANKEN, BANKEN, BANKEN, BANKEN};      // van welke bank hij het laatst is weggegaan
	double zat[4] = {-1.0, -1.0, -1.0, -1.0};                 // waar op zijn bank, zoals in opzij()
	double leunt_voor = 0.0;
	double giek_was = 0.0, giek_onrust = 0.0;      // s dat er nog niemand van zijn bank gaat, omdat de giek overkomt
	std::vector<float> zet_neer(double dt, int i, const AanBoord::Boot& b, bool schouw, int kant, double wacht, const Omgeving& om, const Gewicht& g);      // bemanning_plaats.cpp
	bool mag_gaan(int i, Bank heen) const;
	int nu_kant = 0;
	Stuurhand stuurhand;
	Blik blik[PLEKKEN];
	struct Gast { uint32_t nummer = 0; Blik blik; };
	std::vector<Gast> gasten;              // net zo geteld als wie
	int gekleed = -1;
	double koers = 0.0, draait = 0.0;
	int groeter = 0, met = 0;              // wie er zwaait naar een andere boot (0: niemand), en met welke hand
	double groet_t = 0.0, groet_rust = 4.0, groet_f = 0.0;
	uint32_t lot = 0;
	void groet(double dt, const Gevoel& g, int aantal, int nummer);
	bool voer = false;
	void zorg(const Lijf& mal, int nummer);
};

}  // namespace vletspel
