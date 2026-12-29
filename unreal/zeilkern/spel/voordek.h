// De dekknecht op de Avontuur: met een tros in de hand op het voordek of achterop staan, en die om een paal leggen terwijl het schip langsvaart.
// Voorop liggen de koplijn en de voorspring, achterop de achterspring en het achterlandvast. Het touw zelf rekent boten/trossen.cpp uit.
#pragma once
#include "vlet_binnen.h"

namespace vletspel {

struct VletSpel::Binnen::Voordek {
	explicit Voordek(Binnen& b_) : b(b_) {}
	struct Doel { Vector3 wal, bolder; double straal = 0.0; bool er = false, sluis = false; };      // wal: waar de lus komt, bij een sluis de rand van de kade

	/// Van de palen binnen reik m van ik (op de kaart) die waar hij het meest naar kijkt, of zonder kijk de dichtste. uit: de vorige keus, en de nieuwe.
	void vind(const Motorplek& m, const Vector3& ik, double reik, const double* kijk, Doel& uit) const;
	/// Welke lijn van dit eind (0 voorop, 1 achterop) past bij deze paal: landvast of spring.
	int past(const Motorplek& m, int waar, const Vector3& wal) const;
	static bool los(const Motorplek& m, int nr);
	static const char* naam(int nr);
	/// De tros van zijn bolder door twee handen (r rechts, l links), in de assen van het schip.
	void bos(const Motorplek& m, const Stand3& st, int nr, const Vector3* paal, const Vector3& r, const Vector3& l, const Vector3& opzij, const Vector3& dwars, std::vector<Houding>& uit) const;

	/// Een beeld te voet, na het lopen: heeft hij de tros nog, en welke paal ligt voor de hand.
	void stap(double dt, double kijk, bool gooit = false);      // gooit: nu, dan blijft het de lijn die in beeld staat
	bool vastmaken();                         // die knop: tros pakken, om de paal leggen, wegleggen of losgooien. Nee: hier is niets met trossen te doen
	bool anders();                            // de andere lijn van dit eind. Nee: hij heeft geen tros
	void leg_weg() { lijn = -1; doel.er = kiest = false; }
	bool heeft() const { return lijn >= 0 && b.te_voet; }
	const Doel& paal() const { return doel; }
	void vul();                               // de meters
	void handen(double dt);                   // na Lijf::volg
	void pak(Lijf& l, double& ver, bool heeft, double dt) const;      // de handen om de tros, ook van een ander
	int in_hand() const { return heeft() ? lijn : -1; }
	/// De tros van de bolder door zijn handen, met een bos in zijn linkerhand; ook bij wie er samen zeilend aan dek staat. In de assen van het schip.
	void teken(const Motorplek& m, const Stand3& st, std::vector<Houding>& uit) const;
	Vector3 hand(int kant) const;             // op de kaart

private:
	void meld_los();                          // een tros liep helemaal uit
	Binnen& b;
	int lijn = -1, motor = -1;                // welke van Trossen::lijnen hij vastheeft, en van welk schip
	bool kiest = false;                       // hij koos deze lijn zelf
	double pakt = 0.0;                        // hoe ver zijn handen er al zijn
	Doel doel;
	Motorplek* schip() const;                 // de Avontuur waar hij op staat, als hij daar met de lijnen mag werken
	int eind(const Motorplek& m, double ruim = 0.0) const;      // 0 voorop, 1 achterop, -1 ertussenin of binnen
	void kies_lijn(const Motorplek& m, int waar);
};

}  // namespace vletspel
