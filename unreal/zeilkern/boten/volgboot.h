// Een motorboot die iemand anders vaart bij samen zeilen: rekent niets uit, maar ligt waar de ander zegt. Neemt zolang de plaats in van de
// echte motorboot, dus aanvaren, instappen en meelopen op het dek werken gewoon.
#pragma once
#include "motorboot.h"

namespace boten {

class VolgBoot : public Motorboot {
public:
	Stand doel;                     // hier ligt hij na de volgende rekenstap; W_SCHROEF is de snelheid van de schroef
	Vector3 snel;
	int versie = -1;                // de lijst van de server waarmee hij hier voor het laatst is neergelegd

	Vector3 plek() const override { return doel.plek; }
	Basis houding() const override { return doel.basis; }
	Vector3 snelheid() const override { return snel; }
	double koers() const override { return std::atan2(getal(doel.basis.kolom(0).x), -getal(doel.basis.kolom(0).z)); }
	double gas() const override { return 0.0; }
	double toeren() const override { return doel.w[W_TOEREN]; }
	int64_t botsingen() const override { return 0; }
	double draait() const override { return 0.0; }
	Massa massa() const override { return {}; }

protected:
	void geef_stoot(const Lichaam&) override {}      // dat rekent de ander zelf uit
	void zet_neer(double, double, double) override {}
	void reken(const MotorInvoer&, bool, EnvState&, LakeData*, const Variant&) override {}
	void houd_vast(const Vector3&, double) override {}
	void til(double) override {}
	void waarden(Stand& s) const override { std::copy(doel.w, doel.w + WAARDEN, s.w); }
};

}  // namespace boten
