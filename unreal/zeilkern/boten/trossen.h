// De vier landvasten van de Avontuur aan zijn eigen ligplaats (scripts/gameplay/avontuur_lijnen.gd): koplijn, voorspring, achterspring en
// achterlandvast. Een vaste lijn is een echt touw: hij trekt alleen, rekt een beetje en dempt. Zo kun je afvaren op de voorspring.
#pragma once
#include <string>
#include <vector>

#include "../bron/wachtschip_physics.h"
#include "omleiding.h"

namespace boten {

using namespace zeil;

/// Hoe een schip met zijn vier lijnen aan de wal ligt: aan welke kant die ligt, en waar elke lijn daar heen gaat.
struct Ligging {
	double kant = 0.0;               // 1 stuurboord, -1 bakboord, 0 geen wal
	bool er[4] = {}, paal[4] = {};   // paal: om een paal; anders ligt de lus op de wal zelf
	Vector3 wal[4];
	double straal[4] = {};           // m, van die paal
	bool thuis = false;              // aan de bolders van zijn eigen steiger, met de boeg de ene of de andere kant op
};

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
		Vector3 thuis_bolder, thuis_uit;      // zoals het schip met stuurboord aan de wal ligt; anders wordt dat gespiegeld
		bool elders = false, om_paal = false;      // niet aan de bolders van zijn eigen steiger; en dan om een paal of met een lus op de wal
		double straal = 0.0;                  // m, van die paal
		bool hand = false;                    // een dekknecht legde hem om een paal en houdt het eind vast: hij haalt in, viert en laat slippen
		bool zelf = false;                    // iemand zette de lengte zelf: dan haalt niemand hem meer vanzelf in
		double trek = 0.0, trek_t = 0.0;      // 1 strakker, -1 losser, en hoeveel s nog
		double worp = 1.0;                    // onder de 1 vliegt de lus nog naar de paal
		Omleiding om_palen;                   // de palen onderweg, tussen uit en wal
	};
	std::vector<Lijn> lijnen;
	const Palen* palen = nullptr;             // waar de lijnen achter kunnen blijven haken
	int uitgelopen = -1;                      // deze lijn was op en ging overboord; wie het leest zet het terug op -1

	/// Het stuk "lijnen" van motorboten.json; het schip ligt nu op zijn ligplaats.
	void lees(const Variant& v, const Vector3& plek, double yaw);
	int aantal_vast() const;
	/// Lijn i s seconden lang strakker (hoe 1) of losser (-1). Nee: hij ligt niet vast.
	bool verstel(int i, double hoe, double s);
	bool zelf_gezet() const;         // van een vaste lijn is de lengte zelf gezet
	bool alles_vast() const { return !lijnen.empty() && aantal_vast() == static_cast<int>(lijnen.size()); }
	void los(int i);                 // deze los, zonder meer
	void zet_alle(bool aan);         // zonder te kijken of dat kan: hij ligt op zijn plek, of juist ergens anders
	/// Los, of vast als de bolder dichtbij genoeg is en het schip bijna stilligt.
	bool zet(int i, bool aan, const WachtschipPhysics& schip);
	/// In een sluis: lijn i over de rand van de kade om een bolder. Losgooien brengt hem terug naar zijn eigen steiger.
	void om_bolder(int i, const Vector3& rand, const Vector3& bolder, const WachtschipPhysics& schip);
	/// De dekknecht gooit lijn i om een paal, met welke vaart het schip ook langskomt. sluis: om een bolder op de kade, en wal is dan de rand.
	void leg_om(int i, const Vector3& wal, double straal, bool sluis, const Vector3& bolder, const WachtschipPhysics& schip);
	/// De bolder van deze lijn, en waar hij over het boord gaat, aan de kant van het schip waar deze plek ligt.
	static void naar_kant(Lijn& l, const Vector3& wal, const Vector3& pos, double yaw);
	static void kant_op(Lijn& l, double kant, bool recht);      // recht: van de bolder aan die kant meteen over het boord
	void vlieg(double dt);                    // elke rekenstap: de lussen die nog in de lucht zijn
	/// Ligt het schip hier bij zijn eigen steiger, dan horen de lijnen aan de bolders daar, aan de goede kant en aan het goede eind.
	bool bij_huis(const Vector3& pos, double yaw, Ligging& uit) const;
	/// Lijn i zoals hij bij deze ligging hoort. Alleen de plekken; los of vast blijft zoals het was.
	static void richt(Lijn& l, size_t i, const Ligging& waar);
	/// Alle lijnen die nog los zijn; ligt er al een vast, dan alleen als dat aan dezelfde kant is.
	void richt_los(const Ligging& waar);
	/// Alles vast zoals hij nu ligt.
	void leg(const Ligging& waar, const Vector3& pos, double yaw);
	bool aan_huis() const;           // elke vaste lijn zit aan een bolder van zijn eigen steiger
	/// Trekkracht op het schip: x = vooruit (N), y = stuurboord (N), z = moment (Nm, + = naar stuurboord). inhalen: de bemanning trekt hem naar zijn plek.
	Vector3 kracht(WachtschipPhysics& schip, bool inhalen, double dt);
	static Basis stand(double yaw, double pitch, double roll);

private:
	Vector3 thuis_plek;
	double thuis_yaw = 0.0;
	static void terug(Lijn& l);
	static double tot(const Lijn& l, const Basis& b, const Vector3& p);
};

}  // namespace boten
