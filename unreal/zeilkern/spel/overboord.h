// In en uit een open boot stappen: opstaan, omdraaien, een voor een zijn voeten over het boord en verder, of andersom. Alleen hoe het eruitziet;
// waar je bent weet het spel meteen. Wanneer het begint staat in overboord_beeld.cpp.
#pragma once
#include <array>
#include <vector>

#include "../wal/lijf.h"
#include "plek3.h"

namespace vletspel {

/// De boot waar hij in of uit stapt, op de kaart: de hartlijn van a naar b, r breed, en hoe hoog het boord boven zijn nulpunt is.
struct Bootrand {
	Vector2 a, b;
	double r = 0.9, hoog = 0.5;
};

class Overboord {
public:
	using Stand = std::vector<float>;
	/// uit: van zijn plek naar de wal; anders van de wal naar zijn plek. nat: hij komt uit het water, zwemt naar het boord en hijst zich erop.
	void begin(bool uit, bool nat = false);
	/// Net als nat, maar hier in de boot (x, z; z is de kant) recht over het boord, en dan pas naar zijn plek.
	void begin_bij(const Vector2& deur);
	void stop() { loopt = false; }
	bool bezig() const { return loopt; }
	bool gaat_uit() const { return uit; }
	/// Een beeld verder. zit: hoe hij in de boot zit, in de assen van zitplek; staat: hoe hij aan wal staat, in die van walplek. Allebei op de kaart, net
	/// als boot. Geeft zijn houding, in de assen van zitplek of van walplek.
	Stand volg(double dt, Lijf& lijf, const Stand& zit, const Stand3& zitplek, const Stand& staat, const Stand3& walplek, const Stand3& boot, const Bootrand& rand, bool in_boot);
	/// 0..1: hoe ver zijn handen al bij zijn plek in de boot zijn.
	double op_plek() const { return deel_zit; }

private:
	struct Voetplek {
		Vector3 p;                 // van zijn enkel, op de kaart of in de boot
		bool boot = false;
	};
	struct Stap {
		int voet = 0;
		Voetplek naar;
		double van_t = 0.0, duur = 0.3;
		bool over = false;         // over het boord
	};
	bool loopt = false, uit = true, nat = false, klaar_gezet = false, bij_deur = false;
	Vector2 deur;
	double hijst = 0.0, zwaait = 0.0;      // s: vanaf wanneer hij zich ophijst, en zijn tweede been over het boord gaat
	Vector3 rand_hand[2];                  // in de boot: waar hij zich vasthoudt
	double t = 0.0, duur = 0.0, deel_zit = 0.0;
	double draai_om = 0.0, zit_was = 0.0, wal_was = 0.0;      // rad naar links: waar hij heen kijkt als hij oversteekt, zit en staat
	double om_zit = 0.0, om_wal = 0.0;                        // zoveel draait hij daarvoor vanaf zijn zitplek en vanaf de wal
	Voetplek begin_voet[2];
	std::vector<Stap> stappen;
	Stand houding_was;             // van het vorige beeld, zonder plek en kant
	double hand_over = 0.0;        // m die een hand nog moet; pas als dat bijna niets is, is hij klaar
	Vector3 nul_was;               // de boot dobbert, de wal niet
	void plan(const Lijf& lijf, const Stand& z, const Stand& w, const Stand3& boot, const Bootrand& rand);
	Vector3 op_kaart(const Voetplek& v, const Stand3& boot) const { return v.boot ? boot * v.p : v.p; }
	Vector3 voet_nu(int k, const Stand3& boot, double rand_y, double& los) const;
};

/// Een stand van 27 botten in andere assen.
std::vector<float> in_assen_van(const std::vector<float>& stand, const Stand3& om);

}  // namespace vletspel
