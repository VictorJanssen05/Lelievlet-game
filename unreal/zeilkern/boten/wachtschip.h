// Wachtschip Avontuur om zelf te varen (scripts/gameplay/wachtschip_mode.gd): hendel, stuurwiel, landvasten, de stuurhut die omlaag kan
// voor lage bruggen, en de meters in de stuurhut. De natuurkunde staat in bron/wachtschip_physics.cpp.
#pragma once
#include "anker.h"
#include "motorboot.h"
#include "trossen.h"
#include "vaarwater.h"

namespace boten {

class Wachtschip : public Motorboot {
public:
	/// maten: zijn deel van motorboten.json. De eerste leg() is zijn ligplaats.
	explicit Wachtschip(const Variant& maten);
	Vector3 plek() const override { return boot.pos + Vector3(0.0, boot.heave, 0.0); }
	Basis houding() const override { return Trossen::stand(boot.yaw, boot.pitch, boot.roll); }
	Vector3 snelheid() const override;
	void neem_vaart(const Vector3& w) override;
	double koers() const override { return GD_PI * 0.5 - boot.yaw; }
	double draait() const override { return boot.r; }
	Massa massa() const override;
	double gas() const override { return boot.lever; }
	double toeren() const override { return boot.rpm; }
	double roer_vol() const override { return boot.roer_max; }
	double neutraal() const override { return WachtschipPhysics::NEUTRAL; }
	int64_t botsingen() const override { return boot.impact_count; }
	double klap(double) const override { return boot.last_impact; }      // recht op de muur; zacht erlangs schuiven is geen botsing
	Wachtschip* wachtschip() override { return this; }
	const Wachtschip* wachtschip() const override { return this; }

	/// Alle landvasten los, of weer vast aan de wal van waar; ver van zijn ligplaats gaat hij daar in een keer aan vast.
	std::string wissel_alles(const Ligging& waar);
	void lijnen_aan(const Ligging& waar) { trossen.leg(waar, boot.pos, boot.yaw); }      // hij lag al vast, maar nog zonder lijnen
	/// In een sluis: de koplijn en het achterlandvast elk over de rand van de kade om een bolder.
	std::string vast_in_sluis(const Vector3 rand[2], const Vector3 bolder[2]);
	std::string wissel_lijn(int i, const Ligging& waar);      // een landvast los of vast; geeft terug wat er gebeurde
	/// Vanaf het dek lijn i om een paal, ook als het schip vaart (Trossen::leg_om).
	std::string leg_om(int i, const Vector3& wal, double straal, bool sluis = false, const Vector3& bolder = Vector3());
	std::string zin_om(int i, bool sluis) const;      // "Voorspring om de paal"
	bool verstel(int i, double hoe, double s);       // lijn i strakker (1) of losser (-1), zo lang (Trossen::verstel)
	std::string wissel_hut();                // de stuurhut omhoog of omlaag
	bool op_zijn_plek(double ruim) const;    // ligt hij binnen zoveel m van zijn ligplaats?

	std::vector<Vector2> romprand() const;   // punten langs de rand van de romp, op de kaart

	Trossen trossen;
	Anker anker;
	double hut = 0.0;                        // 0 = stuurhut omhoog, 1 = omlaag
	Vaarwater water;                         // diepte en breedte van het vaarwater waar hij nu ligt
	double olie = 0.0, temperatuur = 14.0, ampere = 0.0;      // bar, graden en A op de meters

protected:
	void geef_stoot(const Lichaam& l) override;
	void zet_neer(double x, double z, double koers) override;
	void reken(const MotorInvoer& in, bool bemand, EnvState& env, LakeData* plas, const Variant& trek) override;
	void houd_vast(const Vector3& p, double koers) override;
	void til(double hoogte) override { boot.pos.y += hoogte; }
	void waarden(Stand& s) const override;
	bool gas_gooit_los() const override { return false; }
	bool voor_anker() const override { return anker.uit(); }

private:
	WachtschipPhysics boot;
	Variant lijn_maten;
	Vector3 thuis;
	double thuis_yaw = 0.0, hut_doel = 0.0, laadtijd = 0.0, onder_boeg = 1.3;      // onder_boeg: m water waar hij het laatst voer; aan zijn steiger 1,3
	void meters();
};

}  // namespace boten
