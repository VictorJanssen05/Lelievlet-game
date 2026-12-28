// De spelregels van een parkoers of race: start, poortjes op volgorde, boeien ronden, straf en finish (scripts/gameplay/course_runner.gd).
#pragma once
#include <map>

#include "aanlegkeuring.h"

namespace wedstrijd {

class BaanLoop {
public:
	BaanLoop(const Baan& b, Melding m);
	/// Na elke rekenstap, met de plek op de kaart en waar de boeg heen wijst.
	void volg(const Vector2& plek, const Vector2& boeg, double t);
	void klap(double hard, const std::string& waartegen, const Vector2& punt);

	enum Stand { WACHT, BEZIG, BINNEN, GESTOPT } stand = WACHT;
	bool af() const { return stand == BINNEN || stand == GESTOPT; }
	double gevaren() const;                    // s sinds de startlijn
	double netto() const { return gevaren() + straf; }
	const Poort* doel() const { return volgende < baan.poorten.size() ? &baan.poorten[volgende] : nullptr; }
	const AanlegKeuring* keuring() const;      // van het doel van nu, of niets
	int sterren() const;
	std::string tip() const;                   // één ding om op te letten

	const Baan baan;
	size_t volgende = 0;
	double straf = 0.0, begin_t = 0.0, eind_t = 0.0;
	int boeien_geraakt = 0, harde_klappen = 0;
	std::vector<double> tussentijden;
	std::map<size_t, AanlegKeuring> keuringen;

private:
	static constexpr int ERNAAST = 2;
	struct Boei { Vector2 p; bool telt; };
	Melding meld;
	std::vector<Boei> boeien;
	Vector2 vorige;
	double vorige_t = 0.0, nu = 0.0, gedraaid = 0.0, vorige_hoek = 0.0;
	bool begonnen = false, in_ring = false, gezegd = false, gemist = false;

	void boei_erbij(const Vector2& p);
	int kruist(const Poort& p, const Vector2& a, const Vector2& b, double& deel) const;      // 1 goed, -1 verkeerd om, ERNAAST er vlak langs, 0 niet
	void rond(const Poort& p, const Vector2& plek);
	void raak(const Vector2& plek, const Vector2& boeg);
	void gehaald(double t);
	std::string naam(size_t i) const { return i < baan.poorten.size() ? baan.poorten[i].naam : "de finish"; }
};

}  // namespace wedstrijd
