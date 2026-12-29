// Van de ene bank naar de andere, of naar het voordek: opstaan, voet voor voet over de bank heen, en weer gaan zitten. Zijn voeten komen alleen op de
// vloer, nooit op een bank of een dek. Wie wanneer gaat staat in zitplan.h en bemanning_plaats.cpp.
#pragma once
#include <array>
#include <vector>

#include "../wal/lijf.h"
#include "overstap.h"

namespace vletspel {

class Verzitten {
public:
	using Stand = std::vector<float>;
	/// van en naar: hoe hij nu zit en straks zit, in de assen van de boot.
	void begin(const Lijf& lijf, const Stand& van, const Stand& naar, bool schouw, const std::vector<double>& zitten = {});
	bool bezig() const { return loopt; }
	/// 0..1: hoe ver hij is.
	double deel() const { return loopt ? t / duur : 1.0; }
	/// Een beeld verder. naar: hoe hij straks zit; dat mag intussen veranderen. Geeft zijn houding.
	Stand volg(double dt, Lijf& lijf, const Stand& naar, const Omgeving& om);
	void stop() { loopt = false; }

private:
	using P3 = std::array<double, 3>;
	struct Stap {
		int voet = 0;
		P3 naar{};
		double van_t = 0.0, duur = 0.3;
		bool over = false;             // over een bank
	};
	bool loopt = false;
	double t = 0.0, duur = 1.0, einde = 1.0;      // einde: s waarop zijn laatste voet staat
	Stand van;
	P3 begin_voet[2]{};
	std::vector<Stap> stappen;
	double hier = 0.0, om_zit = 0.0;              // rad naar links: waar hij heen keek, en hoeveel hij draait
	double draai_van = 0.0, draai_tot = 0.0;      // s waartussen hij draait
	double zij = 0.0;                             // m uit het midden: zo loopt hij
	double buk = 0.0, giek_was = 0.0, giek_snel = 0.0;
	double elleboog[2][3] = {};
	P3 voet_nu(int k, double& los) const;
};

}  // namespace vletspel
