// Het dek en de kajuit van de Thor, waar je op rondloopt terwijl hij vaart (scripts/core/thor_data.gd, scripts/gameplay/thor_mode.gd).
#pragma once
#include <vector>

#include "schipdek.h"

namespace vletspel {

class Scheepsdek : public Schipdek {
public:
	/// Het stuk "dek" van motorboten.json.
	bool lees(const zeil::Variant& d);
	void verder(double dt) override;
	bool bij_wiel() const override;
	bool binnen() const override { return aan_boord && in_kajuit(lok.x, lok.z, lok.y); }

protected:
	double sta(double x, double z, double voet, double stap) const override;
	bool mag(const zeil::Vector3& van, const zeil::Vector3& naar, bool zwemt) const override;
	double dichtbij() const override { return 5.0; }

private:
	std::vector<std::vector<double>> cellen;      // per vakje de hoogtes waar je kunt staan, van hoog naar laag (m)
	double x0 = 0.0, z0 = 0.0, cel = 0.05, wand = 0.0, kajuit_voor = 0.0, deur_van = 0.0, deur_tot = 0.0;
	int nx = 0, nz = 0;
	const std::vector<double>& vakje(double x, double z) const;
	double dek(double x, double z, double voet, double stap) const;
	bool in_kajuit(double x, double z, double h) const;
	bool bij_deur() const;
};

}  // namespace vletspel
