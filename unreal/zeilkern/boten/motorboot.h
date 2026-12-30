// Een motorboot die je zelf vaart: gas en stuur, vastliggen, losgooien, omslaan, en vloeiend beeld tussen de rekenstappen.
// De soorten (RIB, open boten, Thor) staan in motorboten.h; de natuurkunde zelf in bron/.
#pragma once
#include <memory>
#include <vector>

#include "../bron/env_state.h"
#include "../bron/lake_data.h"
#include "../bron/rib_physics.h"
#include "botsing.h"

namespace boten {

using namespace zeil;

/// Wat de schipper doet, alles -1..1 en vastgehouden.
struct MotorInvoer {
	double gas = 0.0, stuur = 0.0, trim = 0.0;      // achteruit .. vooruit, bakboord .. stuurboord, motor naar binnen .. naar buiten
	double roer_naar = NAN;                         // alleen de Avontuur: breng het roer naar deze stand, voor wie zelf rekent (film, slepen, sluis); anders draait stuur eraan
	double trim_naar = -1.0;                        // de motor meteen op deze stand, 0..1; -1 = laten staan
	bool turbo = false;                             // ontwikkelmodus: de RIB met 100 pk
	bool neutraal = false;                          // de gashendel in het midden (boten waar hij blijft staan)
};

/// Hier is water, ook al zegt de kaart land: rechthoeken langs twee assen vanaf nul.
struct Insteek {
	struct Vak { Vector2 van, tot; };
	Vector2 nul, langs, uit;
	std::vector<Vak> vakken;
	bool in(double x, double z, double rand) const;
};

/// Wat er aan de boot beweegt.
enum Waarde { W_ROER, W_TRIM, W_SCHROEF, W_HENDEL, W_TOEREN, W_KOERS, W_HANG, W_DEUR, WAARDEN, W_HUT = W_TRIM };      // W_HUT: de stuurhut van de Avontuur, 1 = omlaag

class Wachtschip;
class Roeiboot;
class Zeeschouw;

class Motorboot {
public:
	static constexpr double STAP = 1.0 / 60.0;
	struct Stand { Vector3 plek; Basis basis; double w[WAARDEN] = {}; };

	virtual ~Motorboot() = default;
	/// Neerleggen, vast aan de kant; koers in rad, 0 = noord.
	void leg(double x, double z, double koers, double water = 0.0);      // water: hoe hoog het daar staat, achter de sluis meer dan 0
	/// Eén rekenstap. bemand: er zit iemand in, anders staat de motor uit. wal: aan die kant ligt de wal (-1 bakboord, 1 stuurboord, 0 geen).
	void stap(const MotorInvoer& in, bool bemand, double wal, EnvState& env, LakeData* plas);
	/// Tussen de vorige en deze stap, t = 0..1.
	Stand stand(double t) const;
	/// Zoals hij nu ligt; W_SCHROEF is dan de snelheid van de schroef in rad per s.
	Stand los() const {
		Stand s;
		s.plek = plek();
		s.basis = houding();
		waarden(s);
		return s;
	}

	virtual Vector3 plek() const = 0;
	virtual Basis houding() const = 0;
	virtual Vector3 snelheid() const = 0;
	virtual double koers() const = 0;               // rad, kompas
	virtual void neem_vaart(const Vector3&) {}      // zo hard voer hij toen iemand anders hem nog had (samen zeilen); alleen bij een schip met een dek
	virtual double gas() const = 0;                 // -1..1, de hendel
	virtual double neutraal() const { return 0.02; }      // zolang de hendel hier onder blijft, drijft de schroef niets aan
	virtual double toeren() const = 0;
	virtual double roer_vol() const { return deg_to_rad(70.0); }      // rad, zo ver gaat het roer of de motor opzij; 70 is van de Avontuur
	virtual int64_t botsingen() const = 0;          // met de oever; al het andere gaat via lichaam() en stoot()
	/// Hoe hard de botsing van deze stap was, m/s; vaart is hoe hard hij toen voer.
	virtual double klap(double vaart) const { return vaart; }
	virtual bool planeert() const { return false; }
	virtual bool slaat_om() const { return false; }
	virtual double vliegt_s() const { return 0.0; }
	virtual const RibPhysics* romp() const { return nullptr; }      // voor de spetters; niets bij een schip
	virtual const Wachtschip* wachtschip() const { return nullptr; }
	virtual Wachtschip* wachtschip() { return nullptr; }            // alleen bij de Avontuur; niet als een ander hem vaart
	virtual Roeiboot* roeiboot() { return nullptr; }                // alleen bij een boot met riemen; niet als een ander hem vaart
	virtual Zeeschouw* zeeschouw() { return nullptr; }              // alleen bij de Aphrodite; niet als een ander haar vaart
	virtual double draait() const = 0;              // rad/s, + = naar stuurboord
	virtual Massa massa() const = 0;
	/// Hoe hij in deze rekenstap bewoog, voor boten::bots. Zijn muren zet de aanroeper erbij.
	Lichaam lichaam() const;
	/// Wat bots() daarvan maakte. klap: hoe hard hij iets raakte, m/s; onder 0 = niets geraakt.
	void stoot(const Lichaam& l, double klap);
	double vaart() const { const Vector3 v = snelheid(); return std::hypot(v.x, v.z); }

	bool vast = true;               // ligt aan de kant; gas geven gooit los, behalve bij de Avontuur
	double stroef = 0.6;            // wrijving van een rubberen of touwen stootrand tegen een andere romp: daarmee kun je schuin duwen zonder weg te glijden
	double klap_ms = 0.0;           // de hardste botsing sinds iemand hem op 0 zette
	bool iemand = false;            // er loopt iemand op het dek: zonder stuurman drijft hij dan uit in plaats van vast te liggen
	bool sleept = false;            // er hangt een boot achter
	bool drijft = false;            // hij hangt zelf aan een sleeplijn of drijft nog uit: dan gaat hij niet vanzelf vastliggen als er niemand in zit
	Variant sleeplijn = Variant::lijst({});      // wat de lijnen trekken: [[plek op de boot, kracht in N]]
	Variant lading = Variant::lijst({});         // wie er meevaart drukt hem omlaag: net zo opgeschreven
	/// De golven van andere boten onder de romp, als een schuin vlak water; reken() kent alleen die van de wind.
	struct Golfvlak { double hoog = 0.0; Vector2 helling; };      // m bij het zwaartepunt, en m per m naar het oosten en zuiden
	Golfvlak golf;
	bool rechtgezet = false;        // net na omslaan weer rechtop gelegd; zet zelf terug

protected:
	Romprand rand;                  // de romp waarmee hij botst
	virtual void geef_stoot(const Lichaam& l) = 0;
	virtual void zet_neer(double x, double z, double koers) = 0;
	virtual void reken(const MotorInvoer& in, bool bemand, EnvState& env, LakeData* plas, const Variant& trek) = 0;
	/// De lijnen houden hem hier; deinen mag.
	virtual void houd_vast(const Vector3& p, double koers) = 0;
	virtual void waarden(Stand& s) const = 0;
	/// Schuif hem omhoog: achter de sluis staat het water hoger, en reken() rekent met het water op 0.
	virtual void til(double hoogte) = 0;
	/// Van de wereld naar dat vlak (op = nee) of terug (op = ja). begin: waar de boot aan het begin van de stap was.
	virtual void op_golf(const Golfvlak&, const Vector2& /*begin*/, bool /*op*/) {}
	virtual double afzetten() const { return 0.0; }      // N waarmee je de boeg van de kant duwt bij het losgooien

	virtual bool gas_gooit_los() const { return true; }
	virtual bool voor_anker() const { return false; }      // dan ligt hij aan zijn anker, ook zonder iemand aan boord
	void maak_vast(const Vector3& p, double koers_) {
		vast = true;
		vast_plek = p;
		vast_koers = koers_;
	}

private:
	Stand vorig, nieuw;
	double raak_t = 9.0;            // s sinds hij iets raakte
	double om_t = 0.0, draai = 0.0, duw_t = 0.0, duw_kant = 0.0, vast_koers = 0.0;
	Vector3 vast_plek;
};

}  // namespace boten
