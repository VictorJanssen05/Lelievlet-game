// Het dek en de stuurhut van de Avontuur, waar je op rondloopt terwijl hij vaart (scripts/gameplay/avontuur_lopen.gd): gangboorden, de reling,
// twee deuren, en de loopplank op zijn eigen ligplaats. In Godot open je de deuren met E; hier gaan ze vanzelf open.
#pragma once
#include "schipdek.h"

namespace vletspel {

class Avontuurdek : public Schipdek {
public:
	static constexpr double MAAT_X = 23.47 / 25.215, MAAT_Z = 3.89 / 4.712;      // echt, tegenover de romp in Godot (gereedschap/avontuur_maat.py)
	explicit Avontuurdek(double steiger_);
	void verder(double dt) override;
	bool bij_wiel() const override;
	bool binnen() const override;
	/// Bovenkant van wat hier staat, in de assen van het schip: dek, reling, roef of stuurhut (een muur is 9 m hoog). NAN: buiten het schip.
	double top(double x, double z) const;
	bool mag(const zeil::Vector3& van, const zeil::Vector3& naar, bool zwemt) const override;
	/// Naar welke bolder kan hij grijpen? -1 = geen. bolder[i] in de assen van het schip.
	int bij_bolder(const zeil::Vector3* bolder, int aantal) const;

	bool plank = false;             // de loopplank ligt uit
	double hut = 0.0;               // 1 = de stuurhut is omlaag

protected:
	double sta(double x, double z, double voet, double stap) const override;
	double dichtbij() const override { return 16.0; }
	bool hoort_erbij(const zeil::Vector3& l) const override;

private:
	double steiger;                 // m boven water
	double hoogte(double x, double z) const;      // top, met de maten uit Godot
	double in_hut(double x, double z) const;
};

}  // namespace vletspel
