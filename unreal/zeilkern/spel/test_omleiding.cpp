// Blijft een lijn achter een paal haken en ligt hij er dan omheen, ook in de trekkracht? Eerst de lijn alleen, dan een sleep, een landvast van de
// Avontuur en je eigen boot met de neus aan een paal.   test_omleiding <map van het spel>
#include <algorithm>
#include <chrono>
#include <cmath>

#define private public      // de palen worden hier zelf neergezet
#include "vlet_spel.h"
#undef private
#include "slepen.h"
#include "test_slepen.h"

namespace {
using boten::Omleiding;
using boten::Palen;
using zeil::Vector2;
using zeil::Vector3;
constexpr double PI = 3.14159265358979;

/// Hoe dicht een rij punten bij het hart van een paal komt, in het platte vlak.
double dichtst(const std::vector<Vector3>& v, double x, double z) {
	double uit = 1e9;
	for (size_t i = 1; i < v.size(); i++) uit = std::fmin(uit, wedstrijd::afstand_lijnstuk(Vector2(x, z), Vector2(v[i - 1].x, v[i - 1].z), Vector2(v[i].x, v[i].z)));
	return uit;
}

void lijn_alleen() {
	Palen palen;
	palen.erbij(Vector2(5.0, 0.0), Vector2(5.0, 0.0), 0.15);
	palen.erbij(Vector2(0.0, 0.0), Vector2(9.0, 0.0), 0.15);
	kijk(palen.lijst.size() == 1, "een steiger is geen paal");
	const double r = palen.lijst[0].r;
	const Vector3 a(0.0, 1.0, 0.0);
	Omleiding om;
	// b draait in een grote boog om de paal: van naast hem, twee keer rond, en weer terug
	const auto b_op = [&](double hoek) { return Vector3(5.0 + 4.0 * std::cos(hoek), 1.0, 4.0 * std::sin(hoek)); };
	const auto draai = [&](double van, double naar, double& laagst, double& grootste_sprong) {
		double was = om.volg(&palen, a, b_op(van)).lang;
		const int n = static_cast<int>(std::fabs(naar - van) / 0.01);
		for (int i = 1; i <= n; i++) {
			const Vector3 b = b_op(van + (naar - van) * i / n);
			const double lang = om.volg(&palen, a, b).lang;
			grootste_sprong = std::fmax(grootste_sprong, std::fabs(lang - was));
			was = lang;
			if (om.haakt()) laagst = std::fmin(laagst, dichtst(om.punten(a, b, 24), 5.0, 0.0));
		}
		return was;
	};
	double laagst = 1e9, sprong = 0.0;
	draai(-1.0, 1.0, laagst, sprong);
	kijk(om.haakt() == 1, "hij haakt achter de paal");
	const double half = om.volg(&palen, a, b_op(1.0)).lang;
	kijk(std::fabs(half - (std::sqrt(25.0 - r * r) + std::sqrt(16.0 - r * r) + r * (1.0 + std::asin(r / 5.0) + std::asin(r / 4.0)))) < 1e-4, "zo lang als een touw om een schijf (m)", half);
	const double om_en_om = draai(1.0, 1.0 + 4.0 * PI, laagst, sprong);
	kijk(om.haakt() == 1 && std::fabs(om_en_om - half - 4.0 * PI * r) < 1e-3, "twee slagen erbij: twee keer de omtrek langer (m)", om_en_om - half, 4.0 * PI * r);
	kijk(laagst > r - 0.005, "in beeld gaat hij niet door de paal (m van het hart, straal)", laagst, r);
	kijk(sprong < 0.045, "de lengte verspringt nergens (m per stap)", sprong);
	draai(1.0 + 4.0 * PI, -1.0, laagst, sprong);
	kijk(om.haakt() == 0, "weer terug: hij komt aan dezelfde kant vrij");
	// de kracht: de lijn trekt aan allebei de einden naar de paal toe, en de lengte verandert precies zoals die richting zegt
	draai(-1.0, 1.2, laagst, sprong);
	const Vector3 b = b_op(1.2);
	const Omleiding::Pad p = om.volg(&palen, a, b);
	const Vector3 stukje(0.01, 0.0, 0.005);
	const double verschil = om.volg(&palen, a, b + stukje).lang - p.lang;
	kijk(std::fabs(verschil + p.bij_b.dot(stukje)) < 1e-4, "de trekrichting hoort bij de lengte (mm)", verschil * 1000.0, -p.bij_b.dot(stukje) * 1000.0);
	// met een klap eroverheen
	om.vergeet();
	om.volg(&palen, Vector3(0.0, 1.0, -0.6), Vector3(10.0, 1.0, -0.6));
	om.volg(&palen, Vector3(0.0, 1.0, 0.6), Vector3(10.0, 1.0, 0.6));
	kijk(om.haakt() == 1, "in een stap helemaal over de paal heen (de turbo-RIB) haakt hij ook");
	om.volg(&palen, Vector3(0.0, 1.0, 40.0), Vector3(10.0, 1.0, 40.0));
	kijk(om.haakt() == 0, "ergens anders neergezet: hij is het vergeten");
	om.vergeet();
	om.volg(&palen, Vector3(5.0, 1.0, 0.0), Vector3(9.0, 1.0, 0.0));
	om.volg(&palen, Vector3(5.0, 1.0, 0.0), Vector3(1.0, 1.0, 1.0));
	kijk(om.haakt() == 0, "de paal waar hij aan vastzit telt niet mee");
	// een lage paal: een hoge lijn gaat eroverheen, een lage blijft haken
	Palen laag;
	laag.erbij(5.0, 0.0, 0.1, 1.0);
	for (const double y : {1.6, 0.5}) {
		Omleiding o;
		o.volg(&laag, Vector3(0.0, y, -0.6), Vector3(10.0, y, -0.6));
		o.volg(&laag, Vector3(0.0, y, 0.6), Vector3(10.0, y, 0.6));
		kijk((o.haakt() == 1) == (y < 1.0), "paal van 1 m hoog, lijn op zoveel m", y);
	}
	// slalom langs een rij palen, op allebei de kanten
	Palen rij;
	for (int i = 0; i < 6; i++) rij.lijst.push_back({3.0 + 3.0 * i, 0.0, 0.12});
	Omleiding s;
	Vector3 eind(1.0, 1.0, 0.0);
	for (int i = 0; i < 2000; i++) s.volg(&rij, Vector3(), eind = Vector3(1.0 + 0.01 * i, 1.0, 1.2 * std::sin(PI * (1.0 + 0.01 * i) / 3.0)));
	double raakt = 1e9;
	for (const Palen::Paal& q : rij.lijst) raakt = std::fmin(raakt, dichtst(s.punten(Vector3(), eind, 40), q.x, q.z) - q.r);
	kijk(s.haakt() == 6 && raakt > -0.004, "slalom tussen zes palen (bochten, m door een paal)", static_cast<double>(s.haakt()), raakt);
}

/// Een rekenstap van een lijn, zonder palen in de buurt en met een bocht om een paal.
void tijd_meten() {
	Palen palen;
	for (int i = 0; i < 160; i++) palen.lijst.push_back({100.0 * i, 300.0, 0.15});
	const auto meet = [&](double z) {
		Omleiding om;
		double som = 0.0;
		constexpr int N = 400000;
		const auto t0 = std::chrono::steady_clock::now();
		for (int i = 0; i < N; i++) som += om.volg(&palen, Vector3(-5.0, 1.0, z), Vector3(5.0, 1.0, z + 2.0 * std::sin(i * 0.001))).lang;
		return std::chrono::duration<double>(std::chrono::steady_clock::now() - t0).count() / N * 1e6 + som * 0.0;
	};
	const double leeg = meet(0.0), paal = meet(299.5);
	kijk(leeg < 1.0 && paal < 5.0, "rekentijd per lijn per stap (microseconden: open water, om een paal)", leeg, paal);
}

/// Alle stukjes touw van een boot op de kaart: hoe dicht komen ze bij de paal?
double touw_bij(const Houding& b, const std::vector<Houding>& touwen, double x, double z) {
	double uit = 1e9;
	for (const Houding& t : touwen) {
		if (!t.zichtbaar) continue;
		const auto op = [&](double k) {
			const double px = t.plek.x + k * t.y.x, py = t.plek.y + k * t.y.y, pz = t.plek.z + k * t.y.z;
			return Vector2(b.plek.x + px * b.x.x + py * b.y.x + pz * b.z.x, b.plek.z + px * b.x.z + py * b.y.z + pz * b.z.z);
		};
		uit = std::fmin(uit, wedstrijd::afstand_lijnstuk(Vector2(x, z), op(-0.5), op(0.5)));
	}
	return uit;
}

void zet_paal(VletSpel& s, double x, double z) {
	s.b->vormen.push_back({Vector2(x, z), Vector2(x, z), 0.15, false});
	s.b->palen.erbij(Vector2(x, z), Vector2(x, z), 0.15);
	s.b->vormen_bij = Vector2(1e9, 1e9);
	for (auto& m : s.b->motorboten) m.vormen_bij = Vector2(1e9, 1e9);
}

/// De Thor sleept de Baldur door een krappe bocht. Eerst zonder paal, om een plek te vinden waar de lijn overheen veegt maar waar de boten vrij
/// van blijven; daarna met een paal precies daar.
void sleep_om_paal(const std::string& map) {
	struct Beeld { Vector2 a, b, thor[2], baldur[2]; };
	std::vector<Beeld> vrij;
	double px = 0.0, pz = 0.0;
	for (const bool paal : {false, true}) {
		Proef p(map);
		VletSpel& s = p.s;
		s.zet_start(0.0, 0.0, 90.0);
		p.op_een_rij(THOR, BALDUR, 10.0);
		p.knop(&Invoer::slepen);
		p.sleep(8.0);
		if (paal) zet_paal(s, px, pz);
		p.in.gas = 1.0;
		p.in.roer = 1.0;
		size_t haakt = 0;
		double laagst = 1e9, hardst = 0.0, rek = 0.0, hardst_v = 0.0;
		for (int i = 0; i < 60 * 14; i++) {
			p.stap(1);
			const auto& m = s.b->motorboten[THOR];
			if (m.sleep.links.empty()) break;
			const boten::Sleep::Link& l = m.sleep.links[0];
			haakt = std::max(haakt, l.om.haakt());
			hardst = std::fmax(hardst, l.f);
			rek = std::fmax(rek, l.d - l.lang);
			for (const int k : {THOR, BALDUR}) hardst_v = std::fmax(hardst_v, s.b->motorboten[static_cast<size_t>(k)].boot->vaart());
			if (l.om.haakt()) laagst = std::fmin(laagst, touw_bij(s.motorboten()[THOR].boot, s.motorboten()[THOR].touwen, px, pz));
			if (paal) continue;
			const auto& q = s.b->motorboten[BALDUR];
			const Vector3 a = m.boot->houding() * m.sleep.beting + m.boot->plek(), b = q.boot->houding() * q.oog_voor + q.boot->plek();
			vrij.push_back({Vector2(a.x, a.z), Vector2(b.x, b.z), {m.vorm().a, m.vorm().b}, {q.vorm().a, q.vorm().b}});
		}
		const std::string wat = paal ? "slepen, bocht om een paal" : "dezelfde bocht zonder paal";
		kijk(!s.b->motorboten[THOR].sleep.links.empty() && (haakt > 0) == paal, wat + ": bochten in de lijn, N hoogstens", static_cast<double>(haakt), hardst);
		kijk(rek < (paal ? 1.0 : 0.1), wat + ": de lijn rekt gewoon (m)", rek);      // zit de Baldur klem achter de paal, dan komt de Thor met een ruk tot stilstand
		const Houding t = s.motorboten()[THOR].boot, q = s.motorboten()[BALDUR].boot;
		kijk(t.y.y > 0.8 && q.y.y > 0.8 && hardst_v < 4.5, wat + ": geen boot slaat om of schiet weg (m/s hoogstens)", hardst_v);
		if (paal) {
			kijk(laagst > 0.14 && laagst < 0.5, wat + ": het touw in beeld blijft buiten de paal (m van het hart)", laagst);
			break;
		}
		double ruimst = 0.0;      // tot de boten, waar de lijn eroverheen veegt
		for (double x = vrij[0].a.x - 5.0; x < vrij[0].a.x + 25.0; x += 0.25) for (double z = vrij[0].a.y - 5.0; z < vrij[0].a.y + 20.0; z += 0.25) {
			const Vector2 q(x, z);
			double ruim = wedstrijd::afstand_lijnstuk(q, vrij[0].a, vrij[0].b), lijn = 1e9;
			for (const Beeld& v : vrij) {
				ruim = std::fmin(ruim, std::fmin(wedstrijd::afstand_lijnstuk(q, v.thor[0], v.thor[1]) - 1.2, wedstrijd::afstand_lijnstuk(q, v.baldur[0], v.baldur[1]) - 0.9));
				lijn = std::fmin(lijn, wedstrijd::afstand_lijnstuk(q, v.a, v.b));
				if (lijn < 0.12) break;      // vanaf hier vaart hij met een paal anders
			}
			if (lijn < 0.12 && ruim > ruimst) ruimst = ruim, px = x, pz = z;
		}
		kijk(ruimst > 0.0, "daar veegt de lijn over een plek waar de boten niet komen (m vrij)", ruimst);
	}
}

/// De Avontuur aan een lijn, met een paal onderweg: de lijn legt zich eromheen en houdt het schip daar vast.
void landvast_om_paal() {
	Palen palen;
	palen.erbij(Vector2(0.0, 4.0), Vector2(0.0, 4.0), 0.15);
	const auto trek = [&](bool met) {
		zeil::WachtschipPhysics schip;
		boten::Trossen t;
		t.palen = met ? &palen : nullptr;
		boten::Trossen::Lijn l;
		l.wal = l.thuis_wal = Vector3(0.0, 1.0, 8.0);
		l.lengte = l.thuis = 9.0;
		t.lijnen.push_back(l);
		Vector3 f;
		for (int i = 0; i <= 1200; i++) {      // het midden van het schip gaat van links voor de paal langs naar rechts
			schip.pos = Vector3(-2.0 + 0.01 * i, 0.0, 0.0);
			f = t.kracht(schip, false, 1.0 / 60.0);
		}
		return std::pair<double, double>(t.lijnen[0].spanning, std::atan2(f.y, f.x) * GRADEN);
	};
	const auto met = trek(true), zonder = trek(false);
	kijk(met.first > 0.0 && std::fabs(met.second - zonder.second) > 10.0, "landvast om een paal trekt naar de paal toe (graden, en zonder paal)", met.second, zonder.second);
}

/// Je eigen boot met de neus aan een paal, zoals hij met de wind meedraait. Ernaast staat nog een paal: de lijn legt zich daaromheen.
void neus_aan_paal(const std::string& map) {
	Proef p(map);
	VletSpel& s = p.s;
	auto& b = *s.b;
	s.zet_start(0.0, 0.0, 90.0);
	const double x = b.vlet.pos.x + 4.5, z = b.vlet.pos.z;
	zet_paal(s, x, z);
	const auto draai = [&](double hoek) {      // de neus 2,5 m van de paal, en de boot in het verlengde van de lijn
		const double ver = 2.5 + b.boeg.x;
		b.vlet.pos.x = x + std::cos(hoek) * ver;
		b.vlet.pos.z = z + std::sin(hoek) * ver;
		b.vlet.yaw = PI - hoek;
		b.vlet.u = b.vlet.v = b.vlet.r = 0.0;
	};
	draai(PI);
	p.stap(1);
	draai(PI);
	p.knop(&Invoer::vastmaken);
	kijk(b.vast == 2, "vast aan de paal: " + s.meters().bericht);
	if (b.vast != 2) return;
	const double px = x + 1.2 * std::cos(2.4), pz = z + 1.2 * std::sin(2.4);
	zet_paal(s, px, pz);
	b.landvasten[0].om.vergeet();      // hij zoekt de palen in de buurt niet elke stap opnieuw
	size_t haakt = 0;
	double laagst = 1e9, trek = 0.0;
	for (int i = 0; i < 300 && b.vast == 2; i++) {
		draai(PI - 1.4 * i / 300.0);
		b.landvasten[0].lang = 2.6;
		p.stap(1);
		if (b.vast != 2 || b.landvasten[0].om.haakt() == 0) continue;
		haakt = std::max(haakt, b.landvasten[0].om.haakt());
		std::vector<Houding> voor;      // alles voor de boeg is landvast
		for (const Houding& h : b.nieuw.lijnen) if (h.zichtbaar && h.plek.x > b.boeg.x) voor.push_back(h);
		laagst = std::fmin(laagst, touw_bij(b.nieuw.boot, voor, px, pz));
		if (b.vlet.trek.size() > 0) trek = Vector3(b.vlet.trek[0][1]).length();
	}
	kijk(b.vast == 2 && haakt == 1 && trek > 0.0, "de lijn van de neus haakt achter de paal ernaast (N)", trek);
	kijk(laagst > 0.13 && laagst < 0.5, "en gaat er in beeld omheen (m van het hart)", laagst);
}

/// Aan zijn eigen steiger liggen de landvasten van de Avontuur vrij van de palen ernaast, en gooi je een lijn los en weer vast, dan blijft dat zo.
void thuis(const std::string& map) {
	Proef p(map);
	VletSpel& s = p.s;
	auto& b = *s.b;
	kijk(b.palen.lijst.size() > 2000, "alle palen van de plas en de route tellen mee", static_cast<double>(b.palen.lijst.size()));
	s.zet_start(0.0, 0.0, 90.0);
	s.neem_motorboot(AVONTUUR);
	p.stap(5);
	const Punt was = s.vaartuig().plek;
	p.druk([](Invoer& i) { i.landvast = 1; });      // koplijn los, dan rekenen de andere drie
	p.tijd(20.0);
	const auto haken = [&] {
		size_t n = 0;
		for (const auto& l : b.motorboten[AVONTUUR].wacht()->trossen.lijnen) n += l.om_palen.haakt();
		return static_cast<double>(n);
	};
	kijk(haken() == 0.0 && ver(was, s.vaartuig().plek) < 1.0, "Avontuur aan drie lijnen thuis (bochten, m verschoven)", haken(), ver(was, s.vaartuig().plek));
	p.druk([](Invoer& i) { i.landvast = 1; });
	p.tijd(30.0);
	kijk(haken() == 0.0 && ver(was, s.vaartuig().plek) < 0.5, "en weer met alle vier (bochten, m verschoven)", haken(), ver(was, s.vaartuig().plek));
}
}  // namespace

int main(int argc, char** argv) {
	if (argc < 2) return 2;
	lijn_alleen();
	tijd_meten();
	landvast_om_paal();
	sleep_om_paal(argv[1]);
	neus_aan_paal(argv[1]);
	thuis(argv[1]);
	std::printf(mis ? "%d FOUT\n" : "Lijnen blijven achter palen haken.\n", mis);
	return mis ? 1 : 0;
}
