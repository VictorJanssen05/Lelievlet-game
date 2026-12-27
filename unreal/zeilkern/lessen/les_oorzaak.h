// Waarom ging het mis? Bij aanleggen, man over boord, overstag en gijpen begint een fout vaak eerder dan waar je hem merkt.
// Onthoudt de vaarroute van één opdracht en zoekt de oorzaak, met de tekst uit data/leerlijn/oorzaken.json die bij het niveau past.
#pragma once
#include "les_opdracht.h"
#include "zeil_hulp.h"

namespace lessen {

class LesOorzaak {
public:
	explicit LesOorzaak(const LesOpdracht& o) : soort(o.soort) {}
	static bool past_bij(const std::string& soort);
	/// Na elke rekenstap.
	void neem(const LesOpdracht& o, const LesStand& s, BoatPhysics& phys, EnvState& env, const Variant& inp, double dt);
	/// De oorzaak bij deze fout, of een lege als we het niet weten.
	Oorzaak zoek(const std::string& fout, const LesOpdracht& o, const LesStand& s, double wind, int niveau, const ZeilHulp& hulp, const Variant& teksten) const;

private:
	using Ids = std::vector<std::string>;
	Variant spoor = Variant::lijst({});
	std::string soort;
	double t = 0.0;
	double draai_af = NAN;             // opschieter: zo ver van de steiger draaide je de wind in
	Ids aanleg(const std::string& fout, const LesOpdracht& o, const LesStand& s, double wind) const;
	Ids drenkeling(const std::string& fout, const LesOpdracht& o, const LesStand& s, double wind) const;
	Ids overstag(const std::string& fout) const;
	std::string klapgijp(const ZeilHulp& hulp) const;
	Variant laatste_stuk() const;
};

}  // namespace lessen
