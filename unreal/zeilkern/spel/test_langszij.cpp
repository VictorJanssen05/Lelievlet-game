// De Baldur maakt met drie lijnen langszij elk ander schip vast, en duwt, remt en draait het dan met het echte gewicht.
//   test_langszij <map van het spel> [rib|thor|avontuur|vlet|haven]
#include "test_slepen.h"

namespace {
constexpr double DRAAI_MAX = 45.0;      // graden per s: vol gas en vol roer draait de Baldur alleen er 43, met een schip ernaast kan het niet harder
double koers_van(const Houding& h) { return std::atan2(h.x.x, -h.x.z) * GRADEN; }
double hoek(double a, double b) { return std::remainder(a - b, 360.0); }
Punt naast(const Houding& h, double voor, double opzij) { return {h.plek.x + h.x.x * voor - h.x.z * opzij, 0.0, h.plek.z + h.x.z * voor + h.x.x * opzij}; }
double langs(const Houding& h, const Punt& was) { return (h.plek.x - was.x) * h.x.x + (h.plek.z - was.z) * h.x.z; }
double helt(const Houding& h) { return std::acos(std::fmin(1.0, h.y.y)) * GRADEN; }

/// De boot naast de Baldur: 0, 2 en 3 zijn motorboten, -1 je eigen zeilboot.
Houding schip(Proef& p, int k) { return k < 0 ? p.s.boot() : p.s.motorboten()[static_cast<size_t>(k)].boot; }
Houding baldur(Proef& p) { return p.s.motorboten()[BALDUR].boot; }

/// Vaar een tijd en onthoud hoe ver de twee ten opzichte van elkaar schoven en draaiden, en hoe scheef ze gingen.
struct Los { double schuif = 0.0, draai = 0.0, helling = 0.0, weg = 0.0; };      // weg: m door het water, vooruit voor de Baldur
Los vaar(Proef& p, int k, double t) {
	const auto ertussen = [&] {
		const Houding a = schip(p, k), b = baldur(p);
		const double x = b.plek.x - a.plek.x, z = b.plek.z - a.plek.z;
		return Punt{x * a.x.x + z * a.x.z, hoek(koers_van(b), koers_van(a)), x * -a.x.z + z * a.x.x};
	};
	const Punt was = ertussen();
	Los uit;
	for (int i = 0; i < t * 60.0; i++) {
		const Punt vorig = schip(p, k).plek;
		p.stap();
		uit.weg += langs(baldur(p), vorig) - langs(baldur(p), schip(p, k).plek);
		const Punt nu = ertussen();
		uit.schuif = std::fmax(uit.schuif, std::hypot(nu.x - was.x, nu.z - was.z));
		uit.draai = std::fmax(uit.draai, std::fabs(hoek(nu.y, was.y)));
		uit.helling = std::fmax(uit.helling, std::fmax(helt(schip(p, k)), helt(baldur(p))));
	}
	return uit;
}

void proef(const std::string& map, int k, double opzij, double voor, bool andersom) {
	Proef p(map);
	VletSpel& s = p.s;
	const std::string wie = k < 0 ? "je vlet" : std::string("de ") + NAAM[k];
	if (k < 0) {
		s.zet_start(0.0, 60.0, 90.0);
		p.knop(&Invoer::hijs_groot);
		p.knop(&Invoer::hijs_fok);
		p.tijd(25.0);
	} else {
		s.leg_motorboot(k, 0.0, 60.0, 90.0);
		p.stap(2);
		if (k == AVONTUUR) p.knop(&Invoer::vastmaken);
	}
	const Punt q = naast(schip(p, k), voor, opzij);
	s.leg_motorboot(BALDUR, q.x, q.z, koers_van(schip(p, k)) + (andersom ? 180.0 : 0.0));
	p.in.gas = 0.3;      // los van waar hij neergezet is
	p.tijd(0.3);
	p.in.gas = 0.0;
	p.tijd(0.3);
	const std::string wat = std::string("langszij ") + wie + (andersom ? ", andersom" : "");
	kijk(!s.meters().kan_langs.empty(), wat + ": hij biedt het aan, " + s.meters().kan_langs);
	p.knop(&Invoer::vastmaken);
	kijk(!s.meters().langszij.empty(), wat + ": " + s.meters().bericht);
	int stukjes = 0;
	for (const Houding& t : s.motorboten()[BALDUR].touwen) stukjes += t.zichtbaar ? 1 : 0;
	p.tijd(3.0);
	p.in.gas = 1.0;
	Los l = vaar(p, k, 20.0);
	const double v = s.meters().vaart_ms, af = l.weg;
	kijk(stukjes >= 9 && af > 3.0 && l.schuif < 1.0 && l.draai < 12.0, wat + ": vol gas vooruit, het schip gaat mee (m, m/s)", af, v);
	std::printf("       schuift %.2f m, draait %.1f graden, helt %.1f graden\n", l.schuif, l.draai, l.helling);
	kijk(l.helling < 20.0, wat + ": en niemand slaat om (graden)", l.helling, 20.0);
	// remmen en achteruit
	p.in.gas = -1.0;
	for (int i = 0; k == RIB && i < 600 && s.meters().gas > -0.2; i++) p.stap();      // naast de lichte RIB klapt hij met veel gas achteruit door, net als alleen: dan rustig aan
	if (k == RIB) p.in.gas = 0.0;
	l = vaar(p, k, k == AVONTUUR ? 60.0 : 25.0);
	l = vaar(p, k, 10.0);
	const double terug = l.weg;
	kijk(terug < -0.3 && l.schuif < 1.0, wat + ": achteruit trekt hij hem terug (m, geschoven)", terug, l.schuif);
	// draaien
	double som[2] = {};
	for (const double roer : {-1.0, 1.0}) {
		p.in.gas = 0.6;
		p.in.roer = roer;
		double vorig = koers_van(schip(p, k)), hoogst = 0.0;
		vaar(p, k, k >= THOR ? 20.0 : 5.0);      // eerst de vorige bocht eruit; zware schepen draaien lang door
		vorig = koers_van(schip(p, k));
		for (int i = 0; i < 40; i++) {
			hoogst = std::fmax(hoogst, vaar(p, k, 0.5).schuif);
			const double nu = koers_van(schip(p, k));
			som[roer > 0.0] += hoek(nu, vorig);
			vorig = nu;
		}
		kijk(hoogst < 1.0, wat + ": in de bocht blijft hij liggen (roer, m geschoven in een halve seconde)", roer, hoogst);
	}
	// het schip hangt aan een kant, dus naar die kant draait hij makkelijk; de zware Avontuur krijgt hij de andere kant bijna niet op
	kijk(som[0] < -10.0 && som[1] > (k == AVONTUUR ? som[0] + 10.0 : 10.0), wat + ": sturen draait het schip (graden in 20 s, bakboord en stuurboord)", som[0], som[1]);
	const double hardst = std::fmax(std::fabs(som[0]), std::fabs(som[1])) / 20.0;
	kijk(hardst < DRAAI_MAX, wat + ": maar niet harder dan de Baldur alleen (graden per s, hooguit)", hardst, DRAAI_MAX);
	p.in.roer = p.in.gas = 0.0;
	p.knop(&Invoer::vastmaken);
	kijk(s.meters().langszij.empty(), wat + ": weer los, " + s.meters().bericht);
}

/// Een boot aan de steiger gaat mee zodra je gas geeft.
void haven(const std::string& map) {
	Proef p(map);
	VletSpel& s = p.s;
	s.vul_haven(true);
	p.tijd(0.2);
	int gelukt = 0, kan = 0;
	for (int i = 0; i < s.ligplaatsen() && gelukt == 0; i++) {
		if (!s.ligplaats_te_zien(i)) continue;
		for (const double kant : {-1.0, 1.0}) {
			const Houding h = s.ligplaats_boot(i).boot;
			const Punt q = naast(h, 0.0, kant * 1.95);
			s.leg_motorboot(BALDUR, q.x, q.z, koers_van(h));
			p.tijd(0.3);
			if (s.meters().kan_langs.empty()) continue;
			kan++;
			p.knop(&Invoer::vastmaken);
			if (s.meters().langszij.empty()) continue;
			const Punt was = s.ligplaats_boot(i).boot.plek;
			for (const double gas : {1.0, -1.0}) {
				p.in.gas = gas;
				p.tijd(15.0);
				if (ver(s.ligplaats_boot(i).boot.plek, was) > 3.0) gelukt = 1;
			}
			p.in.gas = 0.0;
			if (gelukt) kijk(ver(s.ligplaats_boot(i).boot.plek, baldur(p).plek) < 4.0, "een boot van de steiger gaat langszij mee: " + s.meters().langszij);
			p.knop(&Invoer::vastmaken);
			if (gelukt) break;
		}
	}
	kijk(gelukt == 1, "boten aan de steiger (plekken geprobeerd)", kan, gelukt);
}
}

int main(int n, char** a) {
	const std::string map = a[1], deel = n > 2 ? a[2] : "";
	const auto wil = [&](const char* d) { return deel.empty() || deel == d; };
	if (wil("rib")) proef(map, RIB, 2.1, 0.0, false);
	if (wil("thor")) proef(map, THOR, 2.4, -0.5, false), proef(map, THOR, -2.4, 0.0, true);
	if (wil("avontuur")) proef(map, AVONTUUR, 3.6, -3.0, false), proef(map, AVONTUUR, -3.6, 0.0, true);
	if (wil("vlet")) proef(map, -1, 2.0, 0.0, false), proef(map, -1, -2.0, 0.0, true);
	if (wil("haven")) haven(map);
	return mis > 0;
}
