// De dekknecht op de Avontuur: met een tros in de hand op het voordek of achterop staan, en die om een paal of bolder leggen terwijl het schip langsvaart. Hij kiest
// zelf welke (kiezer.h), en zet de lijn daarna strakker of losser.
// Voorop liggen de koplijn en de voorspring, achterop de achterspring en het achterlandvast. Het touw zelf rekent boten/trossen.cpp uit.
#pragma once
#include "kiezer.h"
#include "vastpunten.h"
#include "vlet_binnen.h"

namespace vletspel {

struct VletSpel::Binnen::Voordek {
	explicit Voordek(Binnen& b_) : b(b_) {}
	using Doel = Vastpunt;

	/// Alles binnen reik m van p waar een tros van dit schip omheen kan (vastpunten.cpp). Wat onder het schip staat telt niet mee.
	void punten(const Motorplek& m, const Vector3& p, double reik, std::vector<Vastpunt>& uit) const;
	/// Daarvan de dichtste, liefst dezelfde als de vorige keer. uit: de vorige keus, en de nieuwe.
	void vind(const Motorplek& m, const Vector3& ik, double reik, Kiezer& kiezer, Doel& uit) const;
	/// Welke lijn van dit eind (0 voorop, 1 achterop) past bij deze paal: landvast of spring.
	int past(const Motorplek& m, int waar, const Vector3& wal) const;
	static bool los(const Motorplek& m, int nr);
	static const char* naam(int nr);
	/// De tros van zijn bolder door twee handen (r rechts, l links), in de assen van het schip.
	void bos(const Motorplek& m, const Stand3& st, int nr, const Vector3* paal, const Vector3& r, const Vector3& l, const Vector3& opzij, const Vector3& dwars, std::vector<Houding>& uit) const;

	/// Een beeld te voet, na het lopen: heeft hij de tros nog, en welke paal ligt voor de hand.
	/// kies: een paal verder of terug; gooit: nu, dan blijft het de lijn die in beeld staat.
	void stap(double dt, double kijk, int kies = 0, bool gooit = false);
	void verstel(double hoe, double dt);      // de lijn waar hij bij staat strakker (1) of losser (-1)
	bool vastmaken();                         // die knop: tros pakken, om de paal leggen, wegleggen of losgooien. Nee: hier is niets met trossen te doen
	bool anders();                            // de andere lijn van dit eind. Nee: hij heeft geen tros
	void leg_weg() { lijn = -1; doel.er = kiest = wacht = false; anderen.clear(); kiezer.vergeet(); }
	bool heeft() const { return lijn >= 0 && b.te_voet; }
	const Doel& paal() const { return doel; }
	const std::vector<Vastpunt>& keus() const { return anderen; }      // alles wat hij nu kan kiezen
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
	bool wacht = false;                       // hij gooit zodra de gekozen paal dichtbij genoeg is
	double stuurt = 0.0;                      // s tot het volgende bericht om te trekken of te vieren
	Doel doel;
	Kiezer kiezer;
	std::vector<Vastpunt> anderen;
	bool in_reik() const;
	void gooi(const Motorplek& m);
	int vaste_lijn();                         // de lijn waar hij bij staat en die vastzit, of -1
	Motorplek* schip() const;                 // de Avontuur waar hij op staat, als hij daar met de lijnen mag werken
	int eind(const Motorplek& m, double ruim = 0.0) const;      // 0 voorop, 1 achterop, -1 ertussenin of binnen
	void kies_lijn(const Motorplek& m, int waar);
};

}  // namespace vletspel
