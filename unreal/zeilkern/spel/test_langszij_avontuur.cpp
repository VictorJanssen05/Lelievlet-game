// Op de Avontuur aanleggen met een voorlijn en een achterlijn: elke motorboot en je zeilboot, aan een bolder of aan het gangboord, met meer tegelijk.
//   test_langszij_avontuur <map van het spel> [boten|plekken|samen|zeil]
#include "test_slepen.h"

namespace {
constexpr int VLET = -1, APHRODITE = 5;
Punt op(const Houding& h, double voor, double opzij) { return {h.plek.x + h.x.x * voor - h.x.z * opzij, 0.0, h.plek.z + h.x.z * voor + h.x.x * opzij}; }
double koers_van(const Houding& h) { return std::atan2(h.x.x, -h.x.z) * GRADEN; }

struct Kade : Proef {
	/// De Avontuur ligt los op de plas. Met opzij ligt je vlet er al naast, met de zeilen neer.
	explicit Kade(const std::string& map, double opzij = 0.0) : Proef(map) {
		if (opzij != 0.0) {
			s.zet_start(0.0, 60.0, 90.0);
			knop(&Invoer::hijs_groot);
			knop(&Invoer::hijs_fok);
			tijd(25.0);
		}
		const Punt q = op(s.boot(), 2.0, -opzij);
		s.leg_motorboot(AVONTUUR, opzij != 0.0 ? q.x : 0.0, opzij != 0.0 ? q.z : 60.0, opzij != 0.0 ? koers_van(s.boot()) : 90.0);
		stap(2);
		knop(&Invoer::vastmaken);      // los van de wal
	}
	Houding schip() { return s.motorboten()[AVONTUUR].boot; }
	Houding boot(int k) { return k == VLET ? s.boot() : s.motorboten()[static_cast<size_t>(k)].boot; }
	std::string naam(int k) { return k == VLET ? "je vlet" : "de " + s.motorboten()[static_cast<size_t>(k)].naam; }
	void leg(int k, double voor, double opzij, double scheef = 0.0) {
		const Punt q = op(schip(), voor, opzij);
		if (k == VLET) s.stap_over(-1);
		else {
			s.leg_motorboot(k, q.x, q.z, koers_van(schip()) + scheef);
			in.gas = 0.3;
			tijd(0.2);
			in.gas = 0.0;
		}
		tijd(0.2);
	}
	/// De lijnen van deze boot in de assen van de Avontuur, van stukje tot stukje. De eerste tien stukjes lopen naar haar reling, dan gaat hij naar binnen.
	std::vector<std::vector<Punt>> lijnen(int k) {
		const Houding a = schip(), h = boot(k);
		std::vector<Punt> alle;      // het eind van elk stukje: plek is zijn midden, y zijn hele lengte
		for (const Houding& e : s.motorboten()[static_cast<size_t>(k)].touwen) {
			const Punt q{e.plek.x + e.y.x * 0.5, e.plek.y + e.y.y * 0.5, e.plek.z + e.y.z * 0.5};
			const Punt w{h.plek.x + h.x.x * q.x + h.y.x * q.y + h.z.x * q.z - a.plek.x, h.plek.y + h.x.y * q.x + h.y.y * q.y + h.z.y * q.z - a.plek.y, h.plek.z + h.x.z * q.x + h.y.z * q.y + h.z.z * q.z - a.plek.z};
			alle.push_back({w.x * a.x.x + w.y * a.x.y + w.z * a.x.z, w.x * a.y.x + w.y * a.y.y + w.z * a.y.z, w.x * a.z.x + w.y * a.z.y + w.z * a.z.z});
		}
		std::vector<std::vector<Punt>> uit;
		for (size_t i = 0; i + 12 <= alle.size();) {
			const bool bolder = i + 20 <= alle.size() && std::fabs(alle[i + 11].y - alle[i + 10].y) < 0.03;      // dan komt er een slag omheen
			const size_t n = bolder ? 20 : 12;
			uit.emplace_back(alle.begin() + static_cast<std::ptrdiff_t>(i), alle.begin() + static_cast<std::ptrdiff_t>(i + n));
			i += n;
		}
		return uit;
	}
};

/// Hoe ver haar reling uit het midden zit, uit het model (vorm.json).
double reling(double x) {
	const double R[][2] = {{-11.0, 1.327}, {-10.2, 1.545}, {-9.0, 1.629}, {-7.0, 1.745}, {-4.0, 1.874}, {-1.0, 1.939}, {2.0, 1.953}, {5.0, 1.945}, {7.5, 1.890}, {9.6, 1.784}, {10.4, 1.668}, {11.0, 1.330}};
	size_t i = 1;
	while (i < 11 && x > R[i][0]) i++;
	return R[i - 1][1] + (R[i][1] - R[i - 1][1]) * (x - R[i - 1][0]) / (R[i][0] - R[i - 1][0]);
}

/// Hoeveel een lijn door de romp of door een stootblok snijdt (m), op het stuk tussen de boot en de reling.
double door_haar(const std::vector<Punt>& l) {
	double uit = 0.0;
	for (size_t i = 0; i < 9; i++) for (int k = 0; k <= 10; k++) {
		const double t = k / 10.0, x = l[i].x + (l[i + 1].x - l[i].x) * t, z = std::fabs(l[i].z + (l[i + 1].z - l[i].z) * t);
		const bool blok = std::fabs(x - 2.70) < 0.09 || std::fabs(x - 4.45) < 0.09;
		uit = std::fmax(uit, reling(x) + (blok ? 0.112 : 0.0) - z);
	}
	return uit;
}

/// Elke boot legt aan, en de Avontuur vaart ermee weg.
void legaan(const std::string& map, int k, double opzij, double scheef) {
	Kade p(map, k == VLET ? opzij : 0.0);
	const std::string wat = p.naam(k) + (opzij > 0.0 ? " aan stuurboord" : " aan bakboord");
	p.leg(k, -2.0, opzij, scheef);
	kijk(p.s.meters().kan_langs == "de Avontuur", wat + ": hij biedt het aan, " + p.s.meters().kan_langs);
	p.knop(&Invoer::vastmaken);
	kijk(p.s.meters().langszij == "de Avontuur", wat + ": " + p.s.meters().bericht);
	p.tijd(8.0);
	const Punt a = p.schip().plek, b = p.boot(k).plek;
	if (k != VLET) {      // de lijnen van je vlet tekent de Avontuur
		double diep = 0.0;
		for (const auto& l : p.lijnen(k)) diep = std::fmax(diep, door_haar(l));
		kijk(p.lijnen(k).size() == (k == BALDUR ? 3 : 2) && diep < 0.01, wat + ": zijn lijnen lopen over de reling, niet door de romp (lijnen, m)", static_cast<double>(p.lijnen(k).size()), diep);
	}
	p.s.stap_over(AVONTUUR);
	p.tijd(0.5);
	kijk(!p.s.meters().langszij.empty(), wat + ": hij blijft vast als je op de Avontuur stapt, " + p.s.meters().langszij);
	double ergst = 0.0, scheefst = 0.0;
	p.in.gas = 1.0;
	for (int i = 0; i < 40 * 60; i++) {
		if (i == 20 * 60) p.in.roer = 1.0;
		p.stap();
		ergst = std::fmax(ergst, std::fabs(ver(p.schip().plek, p.boot(k).plek) - ver(a, b)));
		scheefst = std::fmax(scheefst, std::acos(std::fmin(1.0, p.boot(k).y.y)) * GRADEN);
	}
	kijk(ergst < 1.5 && scheefst < 25.0 && ver(a, p.schip().plek) > 25.0, wat + ": vol gas en de bocht om, hij blijft naast haar (m verschoven, graden scheef)", ergst, scheefst);
}

/// Langs het hele schip: de lijnen gaan naar een bolder als die goed staat, en anders naar het gangboord op de echte hoogte.
void plekken(const std::string& map) {
	const double X[] = {9.97, 9.58, -6.82, -10.20, -11.22};
	bool gebruikt[2][5] = {};
	int boord = 0;
	double diepst = -1.0;
	for (const double kant : {-1.0, 1.0}) for (double x = -9.0; x < 9.5; x += 1.0) {
		Kade p(map);
		p.leg(RIB, x, kant * 3.3);
		if (p.s.meters().kan_langs.empty()) continue;
		p.knop(&Invoer::vastmaken);
		p.stap(2);
		p.tijd(8.0);      // ingehaald
		const auto l = p.lijnen(RIB);
		if (l.size() != 2) {
			kijk(false, "twee lijnen", x, static_cast<double>(l.size()));
			continue;
		}
		const std::vector<Punt> e = {l[0][10], l[1][10]};
		diepst = std::fmax(diepst, std::fmax(door_haar(l[0]), door_haar(l[1])));
		if (std::fmax(door_haar(l[0]), door_haar(l[1])) > 0.0) std::printf("       RIB op %.1f, kant %.0f: door de romp %.3f en %.3f\n", x, kant, door_haar(l[0]), door_haar(l[1]));
		for (const Punt& q : e) {
			bool raak = false;
			for (int i = 0; i < 5; i++) if (std::fabs(q.x - X[i]) < 0.2) raak = gebruikt[kant > 0.0][i] = true;
			if (!raak) boord++;
			if (q.y < 0.7 || q.y > 2.1 || std::fabs(q.z) > 2.6 || q.z * kant < 0.0) kijk(false, "een lijn eindigt niet op het schip", q.x, q.y);
		}
		kijk(e[0].x > e[1].x + 1.0, "RIB op " + std::to_string(x) + ": voorlijn en achterlijn (m)", e[0].x, e[1].x);
	}
	int n = 0;
	for (const auto& rij : gebruikt) for (const bool g : rij) n += g;
	kijk(diepst < 0.01, "geen lijn gaat door de romp of door een stootblok (m)", diepst);
	kijk(n == 9 && boord > 5, "bolders gebruikt, en lijnen aan het gangboord", n, boord);
}

/// Met de zeilen op langs haar komen: bij het vastmaken gaan ze neer.
void onder_zeil(const std::string& map) {
	Kade p(map);
	p.s.zet_windkracht(1.0);
	p.s.zet_start(0.0, 60.0, 90.0);
	p.tijd(1.0);
	const bool op_toen = p.s.meters().grootzeil_op;
	int i = 0;
	for (bool vast = false; i < 60 && !vast; i++) {      // zij komt naast je liggen, en je maakt vast zodra je bijna stil ligt
		const Punt q = op(p.s.boot(), 2.0, -3.6);
		p.s.leg_motorboot(AVONTUUR, q.x, q.z, koers_van(p.s.boot()));
		p.s.stap_over(-1);
		p.tijd(0.3);
		p.knop(&Invoer::vastmaken);
		vast = !p.s.meters().langszij.empty();
		if (!vast) p.tijd(1.0);
	}
	kijk(p.s.meters().langszij == "de Avontuur" && op_toen, "je vlet onder zeil: " + p.s.meters().bericht, i);
	p.tijd(20.0);
	kijk(!p.s.meters().langszij.empty() && !p.s.meters().grootzeil_op && !p.s.meters().fok_op, "en daarna zijn de zeilen neer");
}

/// Vier boten tegelijk, en ze gaan een voor een weer los.
void samen(const std::string& map) {
	const int wie[] = {VLET, RIB, THOR, BALDUR};
	const double voor[] = {-2.0, 4.5, -3.0, 5.0}, opzij[] = {-3.6, 3.4, 3.9, -3.5};
	Kade p(map, opzij[0]);
	for (int i = 0; i < 4; i++) {
		p.leg(wie[i], voor[i], opzij[i]);
		p.knop(&Invoer::vastmaken);
		kijk(p.s.meters().langszij == "de Avontuur", p.naam(wie[i]) + " erbij: " + p.s.meters().bericht);
	}
	p.s.stap_over(AVONTUUR);
	p.in.gas = 1.0;
	p.tijd(30.0);
	double ergst = 0.0;
	for (const int k : wie) ergst = std::fmax(ergst, ver(p.boot(k).plek, p.schip().plek));
	kijk(ergst < 9.0 && p.s.meters().vaart_ms > 1.0, "alle vier varen mee met de Avontuur (verste m, m/s)", ergst, p.s.meters().vaart_ms);
	p.in.gas = 0.0;
	p.knop(&Invoer::vastmaken);
	int nog = 0;
	for (; nog < 6 && !p.s.meters().langszij.empty(); nog++) {
		p.in.sleep = 3;
		p.stap();
		p.in.sleep = 0;
		p.stap(2);
	}
	kijk(nog == 4, "de knop van de Avontuur gooide er geen los; uit het keuzewiel gaan ze een voor een", nog);
}
}

int main(int n, char** a) {
	const std::string map = a[1], deel = n > 2 ? a[2] : "";
	const auto wil = [&](const char* d) { return deel.empty() || deel == d; };
	if (wil("boten")) {
		legaan(map, RIB, 3.4, 0.0), legaan(map, THOR, 3.8, 20.0), legaan(map, BALDUR, -3.4, 0.0), legaan(map, VLET, 3.6, 0.0), legaan(map, VLET, -3.6, 0.0), legaan(map, JEUGD, 3.1, 0.0), legaan(map, APHRODITE, -4.2, 0.0);
	}
	if (wil("plekken")) plekken(map);
	if (wil("samen")) samen(map);
	if (wil("zeil")) onder_zeil(map);
	return mis > 0;
}
