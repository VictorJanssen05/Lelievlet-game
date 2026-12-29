// Een open motorboot die je ook kunt roeien, zoals het jeugdbestuursbootje: een man met twee riemen, zijn gezicht vooruit. Hij duwt de handvatten van
// zich af, want de dollen zitten voor het achterdek waar hij op zit. De motor staat dan omhoog, uit het water.
#pragma once
#include "motorboten.h"

namespace boten {

class Roeiboot : public OpenBoot {
public:
	static constexpr double UITSLAG = 0.55;                        // rad, zo ver gaan de riemen naar voren en naar achteren
	static constexpr double BINNEN = 0.44, BUITEN = 1.225;         // m van de dol tot het midden van zijn handen, en tot het midden van het blad

	Roeiboot(const Insteek& water, const Variant& maten);
	double gas() const override { return op > 0.0 ? kracht : OpenBoot::gas(); }
	Roeiboot* roeiboot() override { return this; }

	bool roeien = false;                                           // wat de schipper wil; de motor en de riemen gaan er in KLAAR s heen
	/// Hoe ver het blad aan bakboord (0) of stuurboord (1) in het water zit, 0..1. Met een blad minder diep stuurt hij.
	double diep(int k) const { return in_water ? deel[k] : 0.0; }
	bool haalt() const { return op >= 1.0 && kracht != 0.0; }
	/// De riemen in hun slag: x 0 is handen bij zijn buik en de bladen naar voren, 1 is armen vooruit. Gas onder 0 gaat andersom.
	double slag() const { return x; }

protected:
	void zet_neer(double x, double z, double koers) override;
	void reken(const MotorInvoer& in, bool bemand, EnvState& env, LakeData* plas, const Variant& trek) override;
	void waarden(Stand& s) const override;

private:
	static constexpr double KLAAR = 1.8;      // s om de motor op te kantelen en de riemen uit te leggen, of terug
	Vector3 dol, spil, schroef_neer, roeier, man;
	double demp = 0.0;                        // N per m/s die de romp zonder reden remt, zie reken()
	double op_hoek = 0.0;                     // rad, zo ver kantelt de motor
	double op = 0.0, x = 0.5, lucht_t = 0.0, van = 0.5, kracht = 0.0, deel[2] = {1.0, 1.0};
	bool in_water = false;
	/// Blad k gaat met draai rad/s om de dol naar achteren: de kracht van het water erop, in N naar voren en haaks op de riem.
	double blad(int k, double draai, Vector3& plek, Vector3& naar) const;
	void haal(double wil, double stuur);
};

}  // namespace boten
