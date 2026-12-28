// De vier landvasten van de Avontuur aan zijn eigen ligplaats (scripts/gameplay/avontuur_lijnen.gd): koplijn, voorspring, achterspring en
// achterlandvast. Een vaste lijn is een echt touw: hij trekt alleen, rekt een beetje en dempt. Zo kun je afvaren op de voorspring.
#pragma once
#include <string>
#include <vector>

#include "../bron/wachtschip_physics.h"

namespace boten {

using namespace zeil;

class Trossen {
public:
	struct Lijn {
		std::string naam;
		Vector3 bolder, uit;         // in de assen van het schip: de bolder, en waar de lijn over de boeg of de kont gaat
		Vector3 wal;                 // op de kaart: de bolder op de steiger, op de hoogte van het dek
		double lengte = 0.0, thuis = 0.0, spanning = 0.0;      // m touw nu, m touw als hij op zijn plek ligt, N
		bool vast = true;
		Vector3 thuis_wal, om;       // de bolder op zijn eigen steiger; en in een sluis de bolder op de kade, dan is wal waar de lijn over de rand gaat
		bool in_sluis = false;
	};
	std::vector<Lijn> lijnen;

	/// Het stuk "lijnen" van motorboten.json; het schip ligt nu op zijn ligplaats.
	void lees(const Variant& v, const Vector3& plek, double yaw);
	int aantal_vast() const;
	bool alles_vast() const { return !lijnen.empty() && aantal_vast() == static_cast<int>(lijnen.size()); }
	void zet_alle(bool aan);         // zonder te kijken of dat kan: hij ligt op zijn plek, of juist ergens anders
	/// Los, of vast als de bolder dichtbij genoeg is en het schip bijna stilligt.
	bool zet(int i, bool aan, const WachtschipPhysics& schip);
	/// In een sluis: lijn i over de rand van de kade om een bolder. Losgooien brengt hem terug naar zijn eigen steiger.
	void om_bolder(int i, const Vector3& rand, const Vector3& bolder, const WachtschipPhysics& schip);
	/// Trekkracht op het schip: x = vooruit (N), y = stuurboord (N), z = moment (Nm, + = naar stuurboord). inhalen: de bemanning trekt hem naar zijn plek.
	Vector3 kracht(WachtschipPhysics& schip, bool inhalen, double dt);
	static Basis stand(double yaw, double pitch, double roll);

private:
	static void terug(Lijn& l);
	static double tot(const Lijn& l, const Basis& b, const Vector3& p);
};

}  // namespace boten
