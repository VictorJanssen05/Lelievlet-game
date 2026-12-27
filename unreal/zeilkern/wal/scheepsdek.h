// Het dek en de kajuit van de Thor, waar je op rondloopt terwijl hij vaart (scripts/core/thor_data.gd, scripts/gameplay/thor_mode.gd).
#pragma once
#include <vector>

#include "../bron/gd.h"
#include "dek.h"

namespace vletspel {

class Scheepsdek : public Dek {
public:
	/// Het stuk "dek" van motorboten.json.
	bool lees(const zeil::Variant& d);
	/// Waar het schip nu is, en de deur een beeld verder: die gaat open voor wie ervoor staat.
	void zet(const zeil::Basis& stand, const zeil::Vector3& plek);
	void verder(double dt);

	double vloer(double x, double z, double y, bool zwemt) const override;
	bool loop(double px, double y, double pz, double& x, double& z, bool zwemt) const override;

	zeil::Vector3 naar_schip(const zeil::Vector3& p) const { return terug * (p - nul); }
	zeil::Vector3 naar_kaart(const zeil::Vector3& p) const { return as * p + nul; }
	/// Na het lopen: staat hij met zijn voeten op het schip? Dan onthouden we waar.
	bool onthoud(double x, double y, double z, bool zwemt);
	bool bij_wiel() const;
	bool binnen() const { return aan_boord && in_kajuit(lok.x, lok.z, lok.y); }

	bool aan_boord = false;
	zeil::Vector3 lok;              // waar hij staat, in de assen van het schip
	zeil::Vector3 stuurplek;
	double deur = 0.0;              // 0 dicht .. 1 open

private:
	std::vector<std::vector<double>> cellen;      // per vakje de hoogtes waar je kunt staan, van hoog naar laag (m)
	double x0 = 0.0, z0 = 0.0, cel = 0.05, wand = 0.0, kajuit_voor = 0.0, deur_van = 0.0, deur_tot = 0.0;
	int nx = 0, nz = 0;
	zeil::Basis as, terug;
	zeil::Vector3 nul;
	const std::vector<double>& vakje(double x, double z) const;
	double dek(double x, double z, double voet, double stap) const;
	double dek_ruim(double x, double z, double voet, double stap) const;
	bool in_kajuit(double x, double z, double h) const;
	bool bij_deur() const;
	bool mag(const zeil::Vector3& van, const zeil::Vector3& naar, bool zwemt) const;
};

}  // namespace vletspel
