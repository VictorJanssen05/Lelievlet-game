// Wat Unreal tekent en laat horen als je in de botenloods klust: de verfhoek, je handen in first person, het houtwerk en de stand van het scherm.
// Zonder iets uit de zeilkern. Alles in de assen van de kaart, in meters. De modellen staan in Bron en heten zoals hieronder.
#pragma once
#include <string>
#include <vector>

#include "../eigen/klus_spullen.h"
#include "beeld.h"

namespace vletspel {

/// Het geluid van dit beeld (opnames uit assets/geluid). hamer en bel tellen op: gaat er een omhoog, speel hem dan een keer.
struct KlusGeluid {
	const char* lus = "";                    // klus_schuren, klus_spons, klus_kwast of klus_brander; leeg = laat de lus wegsterven
	double toon = 1.0, sterkte = 0.0;        // zoveel sneller afspelen, en 0..1
	int hamer = 0;                           // klus_hamer_1 tot en met _4 om de beurt, sterkte 0,6
	int bel = 0;                             // klus_bel_1, sterkte 0,5
	double bel_toon = 0.5;
};

/// De radio in de loods (klus_radio.cpp). Hij is er ook als je niet klust.
struct RadioBeeld {
	bool aan = true;
	int nummer = 0, keer = 0;                // radio_<nummer + 1>; gaat keer omhoog, begin dan dit nummer van voren af aan
	double sterkte = 0.0;                    // 0..1, op de plek waar je nu bent; 0 = niet te horen
	bool dof = false;                        // je hoort hem door de dichte deuren
	Punt plek;
};
struct RadioNummer { const char *titel, *maker; double duur; };      // s
extern const std::vector<RadioNummer> RADIO_NUMMERS;

/// Het scherm bij het klussen (klus_hud.cpp maakt er de tekenlijst van).
struct KlusStand {
	enum Kleur { WIT, GOUD, GROEN, BLAUW, ORANJE };
	enum Klaar { STRAKS, NU, GEDAAN };
	struct Stap { std::string naam; Klaar staat = STRAKS; };
	bool heb[eigen::SPULLEN] = {}, nodig[eigen::SPULLEN] = {};
	int nu = eigen::NIETS_VAST;              // wat je in je hand hebt
	std::string tip, titel, uitleg;          // leeg = niet te zien; uitleg is de regel onderaan
	std::vector<Stap> stappen;
	double balk = 0.0;                       // 0..1, alleen met een titel
	Kleur balk_kleur = GOUD, vizier = WIT;
	double boog = 0.0;                       // 0..1, rond het vizier
	double donker = 0.0;                     // 0..1, zwart over het hele scherm
	std::string aanbod;                      // de knop om de leiding in te schakelen; leeg = niet te zien
	std::string radio;                       // wat er op de radio is, links boven
	bool radio_aan = false;
	std::string week, dag;                   // op het zwart, terwijl de leiding bezig is
};

struct KlusBeeld {
	bool er = false;                         // alleen op de plas; de verfhoek en het houtwerk staan er dan altijd
	bool bezig = false;                      // je klust: camera op oog, de schipper zelf niet tekenen, muis voor het rondkijken
	Houding verfhoek;                        // loods_verfhoek
	Houding spul[eigen::SPULLEN];            // loods_spul_<sleutel>; zichtbaar als het er ligt
	int kijkt = eigen::NIETS_VAST;           // dit ding zit onder het vizier: laat het oplichten
	Houding hout[2];                         // loods_giek en loods_riem; de schade erop geeft VletSpel::hout_schade

	// first person, alleen als bezig
	Punt oog, kijk;                          // plek van de camera, en de richting (lengte 1)
	Houding hand[2], arm[2];                 // rechts en links: loods_hand_r en loods_hand_l, loods_hand_arm (1 m lang langs y, al op maat)
	std::string vast;                        // model in de assen van de rechterhand: loods_hand_<sleutel>, leeg = niets
	std::string pot;                         // model in de linkerhand, leeg = niets
	Houding pot_stand;
	bool schuim = false;                     // loods_hand_schuim erbij, op pot_stand
	Houding vlam;                            // loods_hand_vlam van de gasbrander
	std::vector<Punt> stof;                  // schuurstof of druppels, bolletjes van stof_maat m
	double stof_maat = 0.0024;
	uint32_t stof_kleur = 0;                 // 0xRRGGBB
	double tril = 0.0;                       // controller, 0..1
	KlusGeluid geluid;
	RadioBeeld radio;
	KlusStand stand;
};

}  // namespace vletspel
