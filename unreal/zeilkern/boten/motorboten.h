// De soorten motorboten: de RIB, de open boten (Baldur, Whaly, Animal) en sleepboot Thor.
#pragma once
#include "../bron/baldur_physics.h"
#include "motorboot.h"
#include "zijvlak.h"

namespace boten {

/// Zet een lichte boot met zijn vaart op het schuine water van een golf, of weer terug in de wereld.
void kantel_mee(RibPhysics& boot, const Motorboot::Golfvlak& g, const Vector2& begin, bool op);

/// De RIB van Maasgroep 18: het gas springt terug, en de motor kan schuin (scripts/gameplay/tender_mode.gd).
class RibBoot : public Motorboot {
public:
	RibBoot(const Insteek& water, const Variant& maten = Variant());
	Vector3 plek() const override { return rib.pos; }
	Basis houding() const override { return rib.basis; }
	Vector3 snelheid() const override { return rib.vel; }
	double koers() const override;
	double gas() const override { return hendel; }
	double toeren() const override { return rpm; }
	double roer_vol() const override { return RibPhysics::STEER_MAX; }
	int64_t botsingen() const override { return 0; }
	double draait() const override { return -rib.omega.y; }
	Massa massa() const override;
	bool planeert() const override { return rib.planing; }
	bool slaat_om() const override { return rib.basis.kolom(1).y < 0.1; }
	double vliegt_s() const override { return rib.airborne ? rib.air_time : 0.0; }
	const RibPhysics* romp() const override { return &rib; }

protected:
	void geef_stoot(const Lichaam& l) override;
	void zet_neer(double x, double z, double koers) override;
	void reken(const MotorInvoer& in, bool bemand, EnvState& env, LakeData* plas, const Variant& trek) override;
	void houd_vast(const Vector3& p, double koers) override;
	void til(double hoogte) override { rib.pos.y += hoogte; }
	void op_golf(const Golfvlak& g, const Vector2& begin, bool op) override { kantel_mee(rib, g, begin, op); }
	void waarden(Stand& s) const override;

private:
	const Insteek& insteek;
	RibPhysics rib;
	Zijvlak zijvlak;
	double hendel = 0.0, stuur = 0.0, rpm = 0.0;
	void toerental();
};

/// Baldur, Whaly, Animal en het jeugdbestuursbootje (roeiboot.h): de gashendel blijft staan (scripts/gameplay/baldur_mode.gd).
class OpenBoot : public Motorboot {
public:
	/// maten: zijn deel van motorboten.json.
	OpenBoot(const Insteek& water, const Variant& maten);
	Vector3 plek() const override { return boot.pos; }
	Basis houding() const override { return boot.basis; }
	Vector3 snelheid() const override { return boot.vel; }
	double koers() const override;
	double draait() const override { return -boot.omega.y; }
	Massa massa() const override;
	double gas() const override { return boot.lever; }
	double toeren() const override { return boot.running ? boot.rpm : 0.0; }
	double roer_vol() const override { return BaldurPhysics::ROER_MAX; }
	double neutraal() const override { return BaldurPhysics::NEUTRAL; }
	int64_t botsingen() const override { return boot.impact_count; }
	bool planeert() const override { return boot.planing; }
	bool slaat_om() const override { return boot.basis.kolom(1).y < 0.1; }
	double vliegt_s() const override { return boot.airborne ? boot.air_time : 0.0; }
	const RibPhysics* romp() const override { return &boot; }

protected:
	void geef_stoot(const Lichaam& l) override;
	void zet_neer(double x, double z, double koers) override;
	void reken(const MotorInvoer& in, bool bemand, EnvState& env, LakeData* plas, const Variant& trek) override;
	void houd_vast(const Vector3& p, double koers) override;
	void til(double hoogte) override { boot.pos.y += hoogte; }
	void op_golf(const Golfvlak& g, const Vector2& begin, bool op) override { kantel_mee(boot, g, begin, op); }
	void waarden(Stand& s) const override;
	double afzetten() const override { return 450.0; }

	BaldurPhysics boot;

private:
	const Insteek& insteek;
	Zijvlak zijvlak;
};

/// Sleepboot Thor (scripts/gameplay/thor_mode.gd).
class Sleepboot : public Motorboot {
public:
	explicit Sleepboot(const Variant& maten);
	Vector3 plek() const override { return boot.pos + Vector3(0.0, boot.heave, 0.0); }
	Basis houding() const override;
	Vector3 snelheid() const override;
	void neem_vaart(const Vector3& w) override;
	double koers() const override { return GD_PI * 0.5 - boot.yaw; }
	double draait() const override { return boot.r; }
	Massa massa() const override;
	double gas() const override { return boot.lever; }
	double toeren() const override { return boot.rpm; }
	double roer_vol() const override { return ThorPhysics::RUDDER_MAX; }
	double neutraal() const override { return ThorPhysics::NEUTRAL; }
	int64_t botsingen() const override { return boot.impact_count; }

protected:
	void geef_stoot(const Lichaam& l) override;
	void zet_neer(double x, double z, double koers) override;
	void reken(const MotorInvoer& in, bool bemand, EnvState& env, LakeData* plas, const Variant& trek) override;
	void houd_vast(const Vector3& p, double koers) override;
	void til(double hoogte) override { boot.pos.y += hoogte; }
	void op_golf(const Golfvlak& g, const Vector2& begin, bool op) override;
	void waarden(Stand& s) const override;

private:
	ThorPhysics boot;
	Zijvlak zijvlak;
};

/// soort: rib, thor, of een van de open boten uit motorboten.json.
std::unique_ptr<Motorboot> maak_motorboot(const std::string& soort, const Insteek& water, const Variant& motorboten);

}  // namespace boten
