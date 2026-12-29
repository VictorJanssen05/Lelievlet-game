// De afgemeerde vletten en de Aphrodite deinen op de golven, en schommelen na als jij langs vaart (scripts/render/boot_deining.gd).
// Alleen beeld: botsen gaat tegen de stilliggende boot. De honderden boten van de jachthavens bewegen in hun materiaal (plas/haven.py).
#pragma once
#include <functional>
#include <vector>

#include "../bron/gd.h"

namespace vletspel {

class Deining {
public:
	struct Ligger {
		zeil::Vector2 p;
		double yaw = 0.0;                      // rad, 0 = boeg naar het oosten
		zeil::Vector3 h, hv, naar;             // stand en snelheid: hoogte (m), rol en stamp (rad); en wat het water doet
		double y = 0.0;                        // m, het water met de gewone golven
		double lang = 5.7, breed = 2.0;        // m, een lelievlet; een grotere boot slingert trager
		bool stil() const;
	};
	using Hoogte = std::function<double(double, double)>;

	void erbij(double x, double z, double yaw, double lang = 5.7, double breed = 2.0) { lijst.push_back({zeil::Vector2(x, z), yaw, {}, {}, {}, 0.0, lang, breed}); }
	void schuif(size_t i, const zeil::Vector2& p, double yaw) { lijst[i].p = p, lijst[i].yaw = yaw; }      // opzij geduwd
	/// water: het water met de wind; hek: de golf achter de boot waar je in vaart; oog: ver weg rekenen we niet.
	void verder(const Hoogte& water, const Hoogte& hek, const zeil::Vector2& oog, double dt);
	const std::vector<Ligger>& liggers() const { return lijst; }
	/// Hoe hij nu kantelt, in de assen van de boot.
	static zeil::Basis kantel(const Ligger& l);

private:
	std::vector<Ligger> lijst;
	double wacht = 0.0;                        // s tot we de hekgolf weer bekijken
};

}  // namespace vletspel
