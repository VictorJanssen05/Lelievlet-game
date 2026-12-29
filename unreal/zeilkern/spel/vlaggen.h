// De vlaggen aan wal, op de pontons, op de Avontuur, de Baldur en de Aphrodite: ze waaien met de wind van het spel mee en hangen slap als er weinig staat.
// Alleen beeld. Het vaantje op de masten van de vletten zit niet hier: dat is een model dat in zijn materiaal rimpelt (plas/vlaggen.py).
#pragma once
#include <functional>
#include <vector>

#include "beeld.h"

namespace vletspel {

/// Een vlag van dit beeld: een net van (NU + 1) x (NV + 1) punten op de kaart, rij voor rij van boven naar beneden, elke rij vanaf de stok.
struct VlagBeeld {
	static constexpr int NU = 24, NV = 10;
	const char* soort = "";                  // materiaal M_vlag_<soort>: nederland, scouting
	std::vector<Punt> punten, normalen;
	bool zichtbaar = false;
};

class Vlaggen {
public:
	enum Aan { WAL, PONTON, AVONTUUR, APHRODITE, BALDUR };
	struct Vlag {
		Aan aan;
		int nr;                              // welk ponton
		const char* soort;
		Punt top, onder;                     // de hoeken aan de stok, m: op de kaart, of in de assen van het ponton of de boot
		double lang;                         // m, van de stok af
	};
	using Wind = std::function<Punt(const Punt&)>;      // m/s op die plek, de kant op waar hij heen waait

	/// De vlaggen van dit gebied (gebied.h).
	void begin(int gebied);
	void erbij(const Vlag& v);
	const std::vector<Vlag>& lijst() const { return vlaggen; }
	/// Waar het ponton of de boot van deze vlag nu is; vaart in m/s op de kaart.
	void zet(size_t nr, const Houding& h, const Punt& vaart);
	void verder(const Wind& wind, double dt);
	const std::vector<VlagBeeld>& beeld() const { return uit; }

private:
	struct Stand {
		Houding op;
		Punt vaart, wind;                    // wind: traag gevolgd, want doek heeft tijd nodig
		double fase = 0.0, klok = 0.0;       // rad; s
		bool begonnen = false;
	};
	void teken(const Vlag& v, const Stand& s, VlagBeeld& b) const;
	std::vector<Vlag> vlaggen;
	std::vector<Stand> standen;
	std::vector<VlagBeeld> uit;
};

}  // namespace vletspel
