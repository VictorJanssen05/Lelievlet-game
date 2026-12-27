// Een motorboot die je zelf vaart: gas en stuur, toerental, botsen, omslaan, en vloeiend beeld tussen de rekenstappen
// (scripts/gameplay/tender_mode.gd). De natuurkunde zelf staat in bron/rib_physics.cpp.
#pragma once
#include "../bron/rib_physics.h"

namespace boten {

using namespace zeil;

/// Wat de schipper doet, alles -1..1 en vastgehouden.
struct MotorInvoer {
	double gas = 0.0, stuur = 0.0, trim = 0.0;      // achteruit .. vooruit, bakboord .. stuurboord, motor naar binnen .. naar buiten
};

/// Hier is water, ook al zegt de kaart land: een insteekhaventje. Rechthoek langs twee assen vanaf nul.
struct Haventje {
	Vector2 nul, langs, uit, van, tot;
	bool in(double x, double z, double rand) const;
};

class Motorboot {
public:
	static constexpr double STAP = 1.0 / 60.0;
	struct Stand { Vector3 plek; Basis basis; double draai = 0.0; };      // draai: stand van de schroef, rad

	void leg(double x, double z, double koers);
	/// Eén rekenstap. bemand: er zit iemand in, anders staat de motor uit.
	void stap(const MotorInvoer& in, bool bemand, EnvState& env, LakeData* plas, const Variant& obstakels);
	/// Tussen de vorige en deze stap, t = 0..1.
	Stand stand(double t) const;
	double motorhoek() { return rib.uitslag(); }
	double motortrim() const { return lerpf(-0.05, 0.12, rib.trim); }

	RibPhysics rib;
	Haventje haventje;
	double gas = 0.0, stuur = 0.0, toeren = 0.0;
	double klap_ms = 0.0;           // de hardste botsing sinds iemand hem op 0 zette
	bool rechtgezet = false;        // net na omslaan weer rechtop gelegd; zet zelf terug

private:
	Stand vorig, nieuw;
	double om_t = 0.0;
	void toerental();
};

}  // namespace boten
