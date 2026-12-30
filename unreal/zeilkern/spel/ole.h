// Ole, de vaste voordekker van de Avontuur. Stuur je het schip in je eentje, dan staat hij op het voordek en doet hij daar de trossen: hij pakt er een als
// er een paal in de buurt komt, legt hem eromheen en gooit weer los. Komt er een echte speler op het voordek, dan gaat hij naar achteren.
#pragma once
#include <memory>
#include <string>
#include <vector>

#include "voordek.h"

namespace vletspel {

struct VletSpel::Binnen::Ole {
	explicit Ole(Binnen& b_) : b(b_) {}
	/// Een beeld verder, als de schepen op hun plek liggen.
	void stap(double dt);
	/// Hem erbij zetten om te tekenen.
	void toon(std::vector<AndereLoper>& uit) const;
	/// De knop aan het stuurwiel. Nee: hier is niets voor hem te doen.
	bool knop(boten::Wachtschip& w);
	void vul();                               // meters.ole: wat die knop nu doet
	/// De tros in zijn handen, in de assen van het schip.
	void teken(const Motorplek& m, const Stand3& st, std::vector<Houding>& uit) const;

	Vector3 plek;                             // in de assen van het schip, zijn voeten
	double koers = 0.0;                       // rad, 0 = naar de boeg, naar stuurboord toe positief
	int lijn = -1;                            // de tros die hij in zijn handen heeft, of -1
	bool achter = false;                      // hij maakte plaats

private:
	Binnen& b;
	std::unique_ptr<Lijf> lijf;
	Voordek::Doel doel;
	Kiezer kiezer;
	std::vector<Vector2> pad;                 // waar hij nog langs moet
	int nr = -1;                              // welke motorboot
	double pakt = 0.0, vrij_t = 0.0, zegt_t = 0.0, uit_t = 0.0;      // uit_t: s dat het gas eraf is; 0..1 hoe ver zijn handen er zijn; s dat het voordek vrij is; s dat hij dit nog zegt
	bool tweede = true; int lagen = 0;        // of hij er zelf nog een lijn bij mag leggen; hoeveel er het vorige beeld vastzaten
	bool mag = true;                          // hij mag uit zichzelf gooien; na het losgooien pas weer als het schip een eind verder is
	Vector3 los_bij;                          // waar dat was
	std::string zegt;
	bool iemand_voor(const Motorplek& m) const;
	bool aan_het_werk(const Motorplek& m) const;
	bool alles_kan(const boten::Wachtschip& w) const;
	bool in_reik() const;
	bool kan_gooien(const boten::Wachtschip& w) const;
	void loop(const Motorplek& m, double dt);
	void gooi(boten::Wachtschip& w);
};

}  // namespace vletspel
