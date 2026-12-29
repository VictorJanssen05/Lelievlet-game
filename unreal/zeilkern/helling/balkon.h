// Het balkon aan het water van het hoofdgebouw van Maasgroep 18, en de wenteltrap ernaartoe: waar de vloer is, waar je tegen een reling of een muur loopt,
// en hoe je met een richting vast de hele trap op loopt. De maten zijn die van gereedschap/balkon/maak_balkon.py.
#pragma once
#include "../wal/loper.h"
#include "terrein.h"

namespace helling {

class Balkon : public vletspel::Dek {
public:
	static constexpr double DEK = 3.00;                                     // m boven de tegels
	static constexpr double SPIL_A = 12.45, SPIL_D = -8.55, STRAAL = 0.95;  // de trap
	static constexpr double PAN_A = 9.95, PAN_D = -10.62;                   // midden van de tafel met de frituurpan
	const Terrein* t = nullptr;

	double vloer(double x, double z, double y, bool zwemt) const override;
	bool loop(double px, double y, double pz, double& x, double& z, bool zwemt) const override;
	/// Zo dichtbij dat hier iets van het balkon of de trap onder of voor je voeten kan zijn.
	bool bij(double x, double z) const;
	/// Je staat op het balkon of ergens op de trap, niet eronder.
	bool erop(double x, double y, double z) const;
	/// m tot de frituurpan als je op het balkon staat, anders heel ver.
	double tot_pan(double x, double y, double z) const;
	/// Op de trap: houd je een kant op vast, dan volg je de bocht, en je loopt er rustig. Elders verandert er niets. Elk beeld te voet een keer.
	vletspel::LoopInvoer langs(const vletspel::LoopInvoer& in, double x, double y, double z);

	/// De pui en de muren achter het balkon, op die hoogte.
	bool gevel(double x, double z) const;
	/// Voor Terrein::muur, als je op die hoogte loopt: wat er onder het balkon staat, houdt je dan niet tegen.
	static bool open_boven(const Plek& p);
	/// Voor Terrein::muur: hier staat op de loopkaart een blok voor de trap, maar nu weet dit bestand waar je kunt lopen.
	static bool open(const Plek& p);

private:
	int kant = 0;                 // 1 omhoog, -1 omlaag, 0 je staat stil
	double stick = 0.0;           // rad: waar de stick heen wees toen je begon
	bool mag(const Plek& p, double y, double speling = 0.0) const;      // speling: m, voor waar je al staat: anders ben je op de rand door de afronding vrij
};

}  // namespace helling
