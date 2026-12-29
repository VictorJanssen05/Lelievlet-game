// De frituurpan op het balkon van het hoofdgebouw: een bamischijf pakken, opladen en gooien. Waar je daar loopt staat in helling/balkon.cpp,
// hoe een schijf vliegt en waar hij blijft liggen in bamibaan.cpp. Bij samen zeilen gaat alleen de worp rond: ieder rekent zelf uit waar hij landt.
#pragma once
#include "../helling/balkon.h"
#include "../net/afspraken.h"
#include "bamibaan.h"
#include "vlet_binnen.h"

namespace vletspel {

struct VletSpel::Binnen::Frituur {
	explicit Frituur(Binnen& binnen) : b(binnen) {}

	Binnen& b;
	bool er = false;                       // alleen op de plas
	helling::Balkon balkon;
	Bamibaan baan;
	FrituurBeeld beeld;
	int geworpen = 0;                      // zoveel keer gooide jij

	/// Na de helling. bin: bami_hoogte.bin; nee: die klopt niet.
	bool begin(const std::string& bin);
	/// Je hebt een schijf in je hand.
	bool heeft() const { return vast; }
	bool boven() const { return er && balkon.erop(b.loper.x, b.loper.y, b.loper.z); }
	/// Een beeld te voet, voor het lopen. Ja: de knop Gebruiken is voor de bamischijf, of je staat op het balkon en daar valt verder niets te gebruiken.
	bool bedien(double dt, const Invoer& in);
	/// Na het lopen en na de klussen: wat er vliegt en ligt, je arm en de tip.
	void verder(double dt);
	/// De arm van wie samen meevaart, na zijn lijf (samen_lopers.cpp).
	void arm_van(int id, Lijf& l, bool houdt, const Punt& voeten, double koers);
	/// Zit er een muur in de weg voor de camera of een schijf, op hoogte y?
	bool muur(double x, double y, double z) const;
	void luister(KlankStand& s) const;

private:
	struct Arm {
		double f = 0.0, laad = 0.0, t = 9.0;      // hoe ver hij omhoog is, hoe ver naar achteren, en s sinds de worp
		std::array<double, 3> was{};
	};
	std::map<int, Arm> armen;              // op nummer van de speler, 0 ben jij
	bool vast = false, los = false, laadt = false, half = false;
	double kracht = 0.0, gooit = -1.0, ver = 0.0, naar = 0.0, stap = 0.0;      // gooit: s tot hij je hand loslaat; naar: rad, waarheen
	Vector3 palm;                          // van je rechterhand, op de kaart
	Bamibaan::Wereld om;

	bool kan() const;                      // je loopt zelf, met je handen vrij
	void gooi();
	void maak_wereld();
	Vector3 beweeg(Arm& a, Lijf& l, bool houdt, double laad, const Punt& voeten, double koers);
	void toon_in_hand(const Vector3& p, double koers);
	void tips();
};

}  // namespace vletspel
