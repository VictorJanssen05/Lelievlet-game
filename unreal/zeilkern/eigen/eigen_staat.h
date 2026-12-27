// Wie je bent en welke vlet van jou is (Mijn Vlet): je zeiler, en naam, nummer, kleur, schade en vaaruren van je eigen vlet
// (scripts/accounts/speler_profiel.gd). Alleen gegevens; de regels staan in de bestanden hiernaast. Unreal bewaart regel() op schijf.
#pragma once
#include <cstdint>
#include <string>
#include <vector>

namespace eigen {

struct Plaats { double x = 0.0, y = 0.0, z = 0.0; };      // m, in de assen van de boot

/// Wat er op die plek onder de verf zit, en dus welke verf erop hoort.
enum Zone { ROOD, GEEL, BEIGE, LAK, ZONES };              // romp, berghout, dolboord, houtwerk in de loods
enum Soort { SCHRAM, KRAS, SCHUUR };                      // kapotte lak, kras, schuurspoor
enum Stap { SCHUREN, WASSEN, SPOELEN, DROGEN, VERVEN, KLAAR, GRONDEN };      // GRONDEN achteraan, net als in Godot

/// Een plek in de verf. ernst: tot 0,35 alleen in de lak, tot 0,7 tot op de grondverf, daarboven blank staal.
struct SchadePlek {
	int id = 0;
	Zone zone = ROOD;
	Plaats p, n{0.0, 0.0, 1.0};
	double r = 0.2, ernst = 0.5, hoek = 0.0;              // r: m, halve zijde van de plek
	int zaad = 0;
	Stap stap = SCHUREN;
	bool gaaf = false;                                    // geen schade: hier ben je zelf gaan schuren op goede verf
	Soort soort = SCHRAM;
	int64_t tijd = 0;                                     // s sinds 1970
};

struct Deuk {
	int id = 0;
	Plaats p, n{0.0, 0.0, 1.0};
	double r = 0.2, diep = 0.01;                          // m
	int zaad = 0;
	int64_t tijd = 0;
};

/// Wat er aan een romp te zien is.
struct Schade {
	std::vector<SchadePlek> plekken;
	std::vector<Deuk> deuken;
	int teller = 0;                                       // hoogste nummer dat ooit gegeven is
};

struct EigenVlet : Schade {
	bool er = false;                                      // nog geen vlet in ontvangst genomen
	std::string naam, nummer;
	std::string id;                                       // 32 tekens, voor altijd: daaraan herkent een server deze vlet
	int64_t gemaakt = 0;                                  // in ontvangst genomen, s sinds 1970
	int beslag = 0;                                       // welke van KLEUREN
	int plek = 0;                                         // van welke boot in de vloot hij de plaats inneemt
	int versie = 1;                                       // gaat omhoog als er iets te zien verandert
	double vuil = 0.0, uren = 0.0, meters = 0.0;          // vuil 0..1
	int botsingen = 0, reparaties = 0;
};

/// Je zeiler: welke van de kleuren uit zeiler.h.
struct Zeiler {
	std::string naam;
	int huid = 1, haar = 1, jas = 0, broek = 6;           // zo ziet het model eruit
	bool gekozen = false;                                 // nee: de kleren van het model
	int wie = 0;                                          // welk mens, uit zeiler.h
	bool operator==(const Zeiler&) const = default;
};

constexpr int LOODS_STUKKEN = 3;                          // de reservevlet, de giek en de riem

struct Profiel {
	std::string geheim;                                   // 64 tekens, bewijst aan een server dat de vlet van jou is; nooit doorgeven aan andere spelers
	EigenVlet vlet;
	Zeiler zeiler;
	Schade loods[LOODS_STUKKEN];                          // wat daar nog aan te doen is
};

struct Kleur { const char* naam; uint32_t rgb; };
constexpr int KLEUR_AANTAL = 12;
extern const Kleur KLEUREN[KLEUR_AANTAL];                 // van het beslag

/// Het hele profiel als tekst, met een controlegetal vooraan. lees: nee als de tekst beschadigd is; p blijft dan zoals hij was.
std::string profiel_tekst(const Profiel& p);
bool lees_profiel(const std::string& tekst, Profiel& p);
/// Geeft het profiel een id en een geheim als die er nog niet zijn. Ja: er veranderde iets.
bool geef_id(Profiel& p);
/// Alles binnen de grenzen, voor gegevens van buiten.
void keur(Schade& s);
/// Onderhoudsstaat in woorden, voor het paspoort.
std::string staat_tekst(const EigenVlet& v);

}  // namespace eigen
