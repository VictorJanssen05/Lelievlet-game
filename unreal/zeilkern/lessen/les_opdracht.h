// Eén opdracht in een les of examen: kijkt elke rekenstap of hij klaar is en hoe netjes het ging (3 = netjes, 1 = gelukt).
// Soorten (veld "soort" in data/leerlijn/*.json):
//   vaar       naar [x, y], straal            koers     van/tot graden van de wind, sec
//   overstag   keer, min_vaart                gijp      keer, plat (true = van voor de wind naar voor de wind)
//   vaart      ms, sec                        tempo     van/tot m/s, sec
//   stop       sec                            deins     lengtes
//   vlaag      sec, max_helling               aanleg    bij [x, y], wal hoger/lager, breed, manier
//   afvaart    weg (m van de steiger)         drenkeling bij [x, y]
//   strijk     zeil groot/fok/beide           hijs      zeil
//   anker      sec (vast aan een strakke lijn)
#pragma once
#include <set>
#include <string>
#include <vector>

#include "les_stand.h"

namespace lessen {

constexpr double LENGTE = 5.7;       // m, de vlet over alles
constexpr double BOEG = 2.85;        // m van het midden tot de punt
constexpr double STEIGER = 14.0;     // m lang, als de les niets anders zegt

/// Wat er in een rekenstap gebeurde: "overstag", "overstag_mislukt", "gijp", "klapgijp" of "stoot" (met v in m/s).
struct Gebeurtenis {
	std::string soort;
	double v = 0.0;
};
using Gebeurtenissen = std::vector<Gebeurtenis>;

struct Oorzaak {
	std::string fout, id, wat, beter;
	bool leeg() const { return id.empty(); }
};

class LesOpdracht {
public:
	explicit LesOpdracht(const Variant& def);
	Variant d;
	std::string soort;
	bool klaar = false, mislukt = false;      // mislukt: te hard aangelegd, opnieuw
	double deel = 0.0;                        // 0..1, voor de voortgangsbalk
	int punten = 0;
	std::vector<std::string> fouten;          // wat er misging, in gewone taal
	std::vector<std::string> gemeld;          // de sleutels daarvan, op volgorde
	std::string tip;                          // wat er beter kan
	Oorzaak oorzaak;
	double t = 0.0;                           // s bezig
	int gedraaid = 0;                         // zoveel keer overstag of gegijpt
	double wending_t = 0.0;                   // s sinds de laatste wending, 0 = nog niet
	double aankomst = -1.0;                   // m/s waarmee je bij de steiger kwam

	Vector2 doel() const;
	bool heeft_doel() const { return d.has("naar") || d.has("bij"); }
	bool is_een_van(std::initializer_list<const char*> soorten) const;
	double getal_uit(const char* sleutel, double anders) const { return getal(d.get(sleutel, anders)); }
	std::string tekst_uit(const char* sleutel) const { return tekst(d.get(sleutel, "")); }
	bool lagerwal() const { return tekst_uit("wal") == "lager"; }
	/// Iets wat minder netjes ging. Dezelfde fout telt één keer per opdracht.
	void fout(const std::string& id, const std::string& zin);
	void stap(const LesStand& s, double dt, const Gebeurtenissen& g);
	/// Aanleggen: voorbij het eind van de steiger gevaren?
	bool gemist(const LesStand& s) const;
	/// Afstand van de romp tot de rand van de steiger.
	double tot_steiger(const LesStand& s) const;

private:
	Vector2 begin;
	double houd = 0.0, laagste = GD_INF, in_wind = 0.0;
	bool ruim = false, te_hard_nu = false, ligt = false;      // ligt: het anker is uit
	bool is_gemeld(const std::string& id) const;
	void let_op(const LesStand& s, double dt, const Gebeurtenissen& g);
	void af(int basis, const std::string& wat = "");
	void vaar(const LesStand& s);
	void koers(const LesStand& s, double dt);
	void overstag(const LesStand& s, double dt, const Gebeurtenissen& g);
	void gijp(const LesStand& s, double dt, const Gebeurtenissen& g);
	void vaart(const LesStand& s, double dt);
	void tempo(const LesStand& s, double dt);
	void stop(const LesStand& s, double dt);
	void deins(const LesStand& s, double dt);
	void vlaag(const LesStand& s, double dt);
	void aanleg(const LesStand& s, double dt, const Gebeurtenissen& g);
	void afvaart(const LesStand& s, const Gebeurtenissen& g);
	void drenkeling(const LesStand& s);
	void zeilen(const LesStand& s, bool strijken);
	void anker(const LesStand& s, double dt);
};

}  // namespace lessen
