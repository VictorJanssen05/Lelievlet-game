// Sloepen: over de Rotte, door de sluis, een rondje over de plas. Ze raken niets, wijken voor wie voorrang heeft en laten de sluis voor jou werken.
//   test_sloepen <map van het spel> heen|terug|rondje0a..2b|regels|sluis|komen
#include <algorithm>
#include <string>

#include "test_botsen.h"
#include "lees_los.h"
#define private public
#include "sloepen.h"
#include "sluisgast.h"
#undef private
#include "vrij.h"

using namespace vletspel;

namespace {
using Sloepen = VletSpel::Binnen::Sloepen;
using Sloep = Sloepen::Sloep;

struct Toets {
	VletSpel s;
	VletSpel::Binnen& b;
	Sloepen& v;
	int mis = 0;
	Invoer in;
	bool zonder_gast = false;       // de vlet die met je mee de sluis in gaat blijft weg
	double kant = 1e9, deur = 1e9, sprong = 0.0, snelst = 0.0;      // het krapste, van alle sloepen

	explicit Toets(const std::string& spel) : b(*s.b), v(*b.sloepen) {
		s.laad([&](const char* n) { return lees_los(spel, n); });
		v.zaad = 7;
		s.zet_windkracht(3.0);
		s.laat_rondvaren(true);
		s.verder(DT, {});
		v.lijst.clear();
		v.volgende = 1e9;
	}
	void meld(bool goed, const std::string& wat, double a, double c = 0.0) {
		if (!goed) mis++;
		std::printf("%s sloepen, %s: %.2f, %.2f\n", goed ? "[GOED]" : "[FOUT]", wat.c_str(), a, c);
	}
	double vrij(const Vector2& p) const {
		double d = -b.plas.land_sdf(p.x, p.y);
		for (const auto& q : b.vormen) d = std::fmin(d, wedstrijd::afstand_lijnstuk(p, q.a, q.b) - q.r);
		return d;
	}
	/// Boeg, schouders, midden en hek: m van het boord tot de wal, en tot de deuren.
	void meet(const Sloep& q) {
		const Vector2 f = q.boeg(), z(-f.y, f.x);
		for (const Vector2& w : {Vector2(3.2, 0.0), Vector2(1.5, 1.1), Vector2(1.5, -1.1), Vector2(-3.2, 0.95), Vector2(-3.2, -0.95), Vector2(-1.0, 1.17), Vector2(-1.0, -1.17)}) {
			const Vector2 p = q.nu.plek + f * w.x + z * w.y;
			kant = std::fmin(kant, vrij(p));
			route::Sluizen::Blad blad[2];
			const route::Sluizen& r = b.plas.route->sluizen;
			for (int k = 0; k < 2; k++) {
				r.bladen(0, k, r.deur_open(0, k, b.env.sim_time), blad);
				for (const auto& d : blad) deur = std::fmin(deur, wedstrijd::afstand_lijnstuk(p, d.scharnier, d.eind));
			}
		}
		sprong = std::fmax(sprong, q.nu.plek.distance_to(q.vorig.plek));
		snelst = std::fmax(snelst, q.vaart);
	}
	/// Tot klaar ja zegt; geeft hoe lang dat duurde.
	double vaar(double seconden, const std::function<bool()>& klaar = [] { return false; }) {
		int i = 0;
		for (; i < seconden * 60.0 && !klaar(); i++) {
			s.verder(DT, in);
			if (zonder_gast) b.gast->vloot = -1, b.gast->geweest = true;
			if (i % 6 == 0) for (const Sloep& q : v.lijst) meet(q);
		}
		return i / 60.0;
	}
	Vector2 bij_sluis(double langs, double dwars) const { const route::Sluis& k = b.plas.route->sluizen.lijst[0]; return k.a + k.r * langs + k.q * dwars; }
	/// Jouw vlet ligt hier stil, met de zeilen neer; van_a: hij wijst van deur a naar b.
	void leg(const Vector2& p, bool van_a) {
		const Vector2 r = b.plas.route->sluizen.lijst[0].r * (van_a ? 1.0 : -1.0);
		s.zet_start(p.x, p.y, std::atan2(r.x, -getal(r.y)) * 180.0 / GD_PI);
		b.invoer["main_hoist"] = b.invoer["jib_hoist"] = 0.0;
		b.vlet.pos.x = p.x, b.vlet.pos.z = p.y, b.vlet.u = b.vlet.v = b.vlet.r = 0.0;      // zet_start vaart alvast een paar meter
	}
	/// Jij komt met de RIB aan: hoek van zijn boeg (0 recht tegemoet, 90 van stuurboord), en over zoveel s kruisen jullie wegen. Hoe dicht komen jullie bij elkaar, en hoe lang week hij uit?
	void kruis(const std::string& naam, double hoek, bool hij_wijkt, double ms, bool zeil = false) {
		v.lijst.clear();
		Sloep* q = &v.zet(0, 0.0);
		const double begin = q->weg->sluis[0].eruit + 560.0, over = 26.0;
		v.lijst.clear();
		q = &v.zet(0, begin);
		const Vector2 l = q->weg->langs(begin + 1.35 * over), rechts(-l.y, l.x), trefpunt = q->weg->op(begin + 1.35 * over);
		const double h = deg_to_rad(hoek);
		const Vector2 van = l * std::cos(h) + rechts * std::sin(h), p = trefpunt + van * (ms * over);
		const double koers = std::atan2(-van.x, getal(van.y)) * 180.0 / GD_PI;
		if (zeil) {
			const Vector2 w = b.env.wind_vec();
			s.zet_start(p.x, p.y, koers);
			b.invoer["main_hoist"] = b.invoer["jib_hoist"] = 1.0;
		} else s.leg_motorboot(0, p.x, p.y, koers);
		double dichtst = 1e9, week = 0.0, regel = 0.0;
		in = Invoer();
		for (int i = 0; i < 60 * 55; i++) {
			if (zeil) in.automaat = true, in.koers_doel = koers;
			else {
				const auto& m = *b.motorboten[0].boot;
				in.gas = clampf((ms - m.vaart()) * 0.5 + m.gas() * 0.0, -1.0, 1.0);
				in.roer = clampf(wrapf(deg_to_rad(koers) - m.koers(), -GD_PI, GD_PI) * 3.0, -1.0, 1.0);
			}
			s.verder(DT, in);
			const Sloep& a = v.lijst.back();
			const Vector2 ik = b.mijn_plek();
			for (const double u : {-2.6, 0.0, 2.6}) dichtst = std::fmin(dichtst, ik.distance_to(a.nu.plek + a.boeg() * u));
			week += absf(a.wijk) > 0.05 || a.hard < 0.9 ? DT : 0.0;
			regel += s.meters().voorrang.empty() ? 0.0 : DT;
		}
		in = Invoer();
		meld(dichtst > (hij_wijkt ? 7.0 : hoek > 150.0 ? 2.1 : 3.0) && (hij_wijkt ? week > 2.0 : week < 30.0), naam + (hij_wijkt ? ", hij wijkt (m, s)" : ", jij wijkt niet: hij voorkomt een botsing (m, s)"), dichtst, week);
		meld(regel > 1.0, naam + ", je krijgt hulp bij voorrang (s)", regel);
	}
};

int heen_terug(Toets& t, bool heen) {
	const std::string naam = heen ? "van de Rotte naar de plas" : "van de plas naar de Rotte";
	Sloep& q = t.v.zet(0, 0.0);
	const SloepWeg w = *q.weg;
	t.v.lijst.clear();
	Sloep& a = t.v.zet(0, w.sluis[heen ? 0 : 1].wacht - 70.0);
	t.meld(a.sluis == (heen ? 0 : 1), naam + ", begint voor de sluis", a.sluis);
	std::string gang;
	double hoog0 = a.nu.hoogte, duurt = 0.0;
	int was = -1;
	duurt = t.vaar(420.0, [&] {
		if (t.v.lijst.empty()) return true;
		const Sloep& s = t.v.lijst[0];
		if (s.fase != was) gang += "vwelut"[was = s.fase];
		return s.sluis == (heen ? 1 : 2);
	});
	t.meld(gang == (heen ? "vweluv" : "veluv"), naam + ", wacht, erin, ligt, eruit (" + gang + ", s)", duurt);
	t.meld(!t.v.lijst.empty() && absf(t.v.lijst[0].nu.hoogte - hoog0 - (heen ? -1.35 : 1.35)) < 0.25, naam + ", ander water (m)", t.v.lijst.empty() ? 0.0 : t.v.lijst[0].nu.hoogte - hoog0);
	t.vaar(60.0);
	t.meld(t.kant > 0.15 && t.sprong < 0.06, naam + ", raakt de wal niet (m, grootste stap m)", t.kant, t.sprong);
	t.meld(t.deur > 0.2, naam + ", raakt de deuren niet (m)", t.deur);
	return t.mis;
}

/// deel a: de eerste helft, b: de tweede; zo kunnen ze naast elkaar.
int rondje(Toets& t, int nr, bool tweede) {
	t.v.zet(nr, 0.0);
	const SloepWeg w = *t.v.lijst[0].weg;
	t.v.lijst.clear();
	double land = 1e9, boten = 1e9;
	for (double m = w.sluis[0].eruit + 30.0; m < w.sluis[1].erin - 30.0; m += 1.0) land = std::fmin(land, t.vrij(w.op(m)));
	t.meld(land > 2.0, "rondje " + std::to_string(nr) + ", de lijn is vrij (m, lang)", land, w.lang());
	const double begin = w.sluis[0].eruit + 60.0, eind = w.sluis[1].wacht - 30.0, half = (begin + eind) * 0.5;
	t.v.zet(nr, tweede ? half : begin);
	const double duurt = t.vaar(1100.0, [&] {
		if (t.v.lijst.empty()) return true;
		const Sloep& s = t.v.lijst[0];
		for (const auto& q : t.b.vrij->boten) for (const double u : {-2.5, 0.0, 2.5}) boten = std::fmin(boten, q.schipper.boot.plek().distance_to(s.nu.plek + s.boeg() * u));
		return s.m > (tweede ? eind : half + 5.0);
	});
	t.meld(duurt < 1000.0 && !t.v.lijst.empty(), "hij komt rond (s)", duurt);
	t.meld(boten > 4.0, "hij blijft vrij van de andere boten (m)", boten);
	t.meld(t.kant > 0.5 && t.sprong < 0.06 && t.snelst < 1.40, "vrij van de wal, en niet harder dan 5 km/u (m, m/s)", t.kant, t.snelst);
	return t.mis;
}

int regels(Toets& t) {
	zet_voorkeur(ANDERE_BOTEN, 1.0);
	t.kruis("motorboot van stuurboord", 80.0, true, 2.0);
	t.kruis("motorboot van bakboord", -80.0, false, 2.0);
	t.kruis("motorboot recht tegemoet", 0.0, true, 2.0);
	t.kruis("motorboot haalt in", 180.0, false, 2.2);
	zet_voorkeur(ANDERE_BOTEN, 3.0);
	return t.mis;
}

/// Jij ligt in de weg, of je wilt er zelf uit.
int sluis(Toets& t) {
	zet_voorkeur(ANDERE_BOTEN, 1.0);
	t.zonder_gast = true;
	t.v.zet(0, 0.0);
	const SloepWeg w = *t.v.lijst[0].weg;
	const auto& r = t.b.plas.route->sluizen;
	const auto lang = [&](const Sloep& s) { return (s.nu.plek - r.lijst[0].a).dot(r.lijst[0].r); };
	// jij ligt in de kolk en de deuren naar de plas zijn open: hij laat je er eerst uit, en gaat dan pas
	const auto houd = [&](const Vector2& p, bool van_a, double s, const std::function<bool()>& klaar) {
		double t0 = 0.0;
		for (; t0 < s && !klaar(); t0 += 10.0) t.leg(p, van_a), t.vaar(10.0, klaar);
		return t0;
	};
	t.v.lijst.clear();
	t.v.zet(0, w.sluis[1].wacht - 40.0);
	t.b.plas.route->sluizen.stand[0] = {1, t.b.env.sim_time - 30.0};      // ze gaan net open, met jou erin
	houd(t.bij_sluis(13.0, 0.8), true, 60.0, [] { return false; });
	t.meld(lang(t.v.lijst[0]) > 60.0 && t.v.lijst[0].fase == Sloepen::WACHT, "jij ligt nog in de kolk: hij wacht buiten (m langs)", lang(t.v.lijst[0]));
	const double na = houd(t.bij_sluis(84.0, 3.0), true, 90.0, [&] { return t.v.lijst[0].fase == Sloepen::ERIN; });
	t.meld(na < 80.0, "jij bent eruit: nu gaat hij (s)", na);
	// jij komt achter hem aan de kolk in: er wordt geschut met jullie allebei
	houd(t.bij_sluis(84.0, 3.0), false, 150.0, [&] { return t.v.lijst[0].fase == Sloepen::LIGT; });
	const double naast = lang(t.v.lijst[0]);
	const double samen = houd(t.bij_sluis(21.5, 0.9), false, 200.0, [&] { return t.v.lijst[0].fase == Sloepen::VAART; });
	t.meld(naast < 9.0 && samen < 150.0, "samen in de kolk: hij ligt vooraan en drukt zelf op de knop (m langs, s)", naast, samen);
	// jij ligt pal voor de deuren: hij vaart niet tegen je aan
	t.v.lijst.clear();
	t.v.zet(0, w.sluis[1].wacht - 40.0);
	t.b.plas.route->sluizen.stand[0] = {1, -1000.0};
	double dicht = 1e9;
	houd(t.bij_sluis(33.0, 0.0), false, 80.0, [&] { dicht = std::fmin(dicht, t.v.lijst[0].nu.plek.distance_to(Vector2(t.b.vlet.pos.x, t.b.vlet.pos.z))); return false; });
	t.meld(dicht > 6.0, "jij ligt voor de deuren: hij blijft op afstand (m)", dicht);
	// iemand vaart op de open deuren af terwijl hij aan de andere kant wacht: die mag eerst
	t.v.lijst.clear();
	t.v.zet(0, w.sluis[0].wacht - 6.0);
	t.b.plas.route->sluizen.stand[0] = {1, -1000.0};
	t.vaar(14.0);
	const Vector2 p = t.bij_sluis(75.0, 9.0), k = r.lijst[0].r * -1.0;
	t.s.leg_motorboot(0, p.x, p.y, std::atan2(k.x, -getal(k.y)) * 180.0 / GD_PI);
	t.in.gas = 0.12;
	const double toen = t.b.env.sim_time;
	t.vaar(8.0);
	t.meld(r.stand[0].toen < toen, "jij komt aanvaren: hij doet de deuren niet voor je neus dicht", r.stand[0].toen, toen);
	t.in = Invoer();
	zet_voorkeur(ANDERE_BOTEN, 3.0);
	return t.mis;
}

/// Wanneer ze komen, wat ze roepen, en een duw.
int komen(Toets& t) {
	t.s.zet_start(-541.3, -73.7, 138.4);
	t.v.volgende = -1.0;
	const double eerst = t.vaar(200.0, [&] { return !t.v.lijst.empty(); });
	t.meld(eerst > 55.0 && eerst < 185.0 && t.v.lijst.size() == 1, "de eerste komt na een paar minuten (s)", eerst);
	const double ver = t.v.lijst.empty() ? 0.0 : t.v.tot_speler(t.v.lijst[0].nu.plek);
	t.meld(ver > 200.0, "je ziet hem niet verschijnen (m)", ver);
	t.meld(t.v.volgende > 530.0, "de volgende laat op zich wachten (s)", t.v.volgende);
	for (int i = 0; i < 400; i++) t.v.volgende = 0.0, t.v.verder(DT);
	t.meld(t.v.lijst.size() == 2, "nooit meer dan twee", t.v.lijst.size());
	t.v.lijst.clear();
	t.v.volgende = 1e9;

	zet_voorkeur(ANDERE_BOTEN, 1.0);
	Sloep& a = t.v.zet(0, 2300.0);
	const Vector2 p = a.nu.plek + a.weg->langs(a.m) * 30.0 + Vector2(-a.boeg().y, a.boeg().x) * 9.0;
	t.leg(p, true);
	std::vector<std::string> gezegd;
	double stil = 0.0;
	t.vaar(70.0, [&] {
		const std::string& z = t.v.lijst[0].praat.zegt();
		if (!z.empty() && (gezegd.empty() || gezegd.back() != z)) gezegd.push_back(z);
		return false;
	});
	for (const std::string& z : gezegd) std::printf("   \"%s\"\n", z.c_str());
	t.meld(gezegd.size() >= 2 && gezegd.size() <= 3, "ze roepen iets over zwemvesten, en houden dan weer op", gezegd.size());
	t.v.lijst.clear();
	t.v.zet(1, 2300.0);
	gezegd.clear();
	t.s.zet_start(100.0, -300.0, 90.0);
	t.vaar(40.0, [&] { stil += !t.v.lijst[0].praat.zegt().empty(); return false; });
	t.meld(stil == 0.0, "zonder scouts in de buurt zijn ze stil", stil);

	// de RIB vaart hem midscheeps aan
	t.v.lijst.clear();
	Sloep& q = t.v.zet(0, 2300.0);
	const Vector2 dwars(-q.boeg().y, q.boeg().x), van = q.nu.plek - dwars * 9.0 + q.boeg() * 3.0;
	t.s.leg_motorboot(0, van.x, van.y, std::atan2(dwars.x, -getal(dwars.y)) * 180.0 / GD_PI);
	t.in.gas = 1.0;
	double opzij = 0.0;
	t.vaar(6.0, [&] { opzij = std::fmax(opzij, t.v.lijst[0].duw.length()); return false; });
	t.in.gas = 0.0;
	t.s.leg_motorboot(0, van.x + 100.0, van.y - 80.0, 0.0);
	t.vaar(60.0);
	const Sloep& n = t.v.lijst[0];
	const double naast = n.nu.plek.distance_to(n.weg->op(n.m));
	t.meld(opzij > 0.1 && opzij < 3.0 && naast < 1.5 && n.vaart > 1.0, "een aanvaring duwt hem opzij, daarna vaart hij weer zijn lijn (m/s, m ernaast)", opzij, naast);
	zet_voorkeur(ANDERE_BOTEN, 0.0);
	t.s.verder(DT, {});
	t.meld(t.v.lijst.empty(), "andere boten uit: geen sloepen", t.v.lijst.size());
	zet_voorkeur(ANDERE_BOTEN, 3.0);
	return t.mis;
}
}

int main(int n, char** w) {
	if (n < 3) return 2;
	Toets t(w[1]);
	const std::string wat = w[2];
	const int mis = wat == "heen" || wat == "terug" ? heen_terug(t, wat == "heen") : wat.rfind("rondje", 0) == 0 ? rondje(t, wat[6] - '0', wat.back() == 'b') : wat == "sluis" ? sluis(t) : wat == "komen" ? komen(t) : regels(t);
	return mis > 0;
}
