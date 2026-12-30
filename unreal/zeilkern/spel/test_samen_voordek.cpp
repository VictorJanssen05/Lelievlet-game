// Samen zeilen op één Avontuur: Bram stuurt, Anna staat op het dek met een tros in haar handen, en Casper kijkt toe op slechte wifi. Trekt haar lijn
// bij Bram aan het schip, en ziet iedereen hetzelfde?   test_samen_voordek <map van het spel>
#include <cmath>
#include <cstdio>
#include <deque>
#include <functional>
#include <map>
#include <memory>
#include <optional>
#include <set>
#include <sstream>
#include <string>
#include <unordered_map>
#include <vector>

#define private public      // het schip en de speler worden hier zelf neergezet
#include "vlet_spel.h"
#include "samen.h"
#undef private
#include "test_samen_velen.h"

#include "ole.h"
#include "voordek.h"

using namespace velen;

namespace {
constexpr int DRIE = 3;
using Binnen = VletSpel::Binnen;
Binnen& b(int i) { return *s(i).b; }
Binnen::Motorplek& schip(int i) { return b(i).motorboten[AVONTUUR]; }
const boten::Trossen::Lijn& lijn(int bij, int nr) { return schip(bij).wacht()->trossen.lijnen[static_cast<size_t>(nr)]; }
int touw(int bij) { return static_cast<int>(s(bij).motorboten()[AVONTUUR].touwen.size()); }
bool overal(int nr, bool vast) {
	for (int i = 0; i < DRIE; i++) if (lijn(i, nr).vast != vast) return false;
	return true;
}
/// Op deze plek van het dek.
void aan_dek(int wie, double x, double z) {
	Binnen& q = b(wie);
	Binnen::Motorplek& m = schip(wie);
	q.aan_stuur = -1;
	q.te_voet = true;
	m.dek->zet(m.boot->houding(), m.boot->plek());
	m.dek->lok = Vector3(x, m.hut->top(x, z), z);
	m.dek->aan_boord = m.boot->iemand = true;
	m.dek_koers = m.boot->koers();
	q.draag(1.0, 0.0);
}
void bij_bolder(int wie, int nr) {
	const Vector3 p = lijn(wie, nr).bolder;
	aan_dek(wie, p.x + (nr < 2 ? -0.3 : 0.3), p.z);
}
void kijk_naar(int wie, const Vector2& p) { in(wie).lopen.kijk = std::atan2(p.y - b(wie).loper.z, -(p.x - b(wie).loper.x)); }
void druk(int wie, bool Invoer::*knop) {
	in(wie).*knop = true;
	w.tot(0.01, [] { return true; });
	in(wie).*knop = false;
}
/// Bram vaart hier weg met de Avontuur langs een paal aan stuurboord, zo ver voor het midden van het schip.
Vector2 paal(const Vector2& open, double koers, double vaart, double vooruit) {
	s(BRAM).leg_motorboot(AVONTUUR, open.x, open.y, koers * 180.0 / GD_PI);
	boten::Wachtschip& a = *schip(BRAM).wacht();
	for (int i = 0; i < 4; i++) a.trossen.los(i);
	a.vast = false;
	a.neem_vaart(a.houding().kolom(0) * vaart);
	const Vector3 p = a.houding() * Vector3(vooruit, 0.0, 3.6) + a.plek();
	for (int i = 0; i < DRIE; i++) b(i).vormen.push_back({Vector2(p.x, p.z), Vector2(p.x, p.z), 0.15, false});
	return Vector2(p.x, p.z);
}

void langs(const Vector2& open, bool voor) {
	const std::string eind = voor ? "voorop" : "achterop";
	const double lx = voor ? 8.6 : -9.0;
	const Vector2 p = paal(open, 1.1, 2.0, lx + 9.0);
	w.loop(0.7);
	aan_dek(ANNA, lx, 0.6);
	kijk_naar(ANNA, p);
	w.loop(0.3);
	const int kaal = touw(CASPER);
	w.kijk(s(ANNA).meters().tros == "tros pakken" && s(BRAM).aan_stuur() == AVONTUUR, eind + ": Bram stuurt, Anna kan een tros pakken (" + s(ANNA).meters().tros + ")");
	druk(ANNA, &Invoer::vastmaken);
	const bool er = w.tot(8.0, [&] { kijk_naar(ANNA, p); return b(ANNA).voordek->paal().er && b(ANNA).voordek->heeft() && s(ANNA).meters().tros.find("zodra") == std::string::npos; });
	w.loop(0.1);
	w.kijk(er && touw(BRAM) > 40 && touw(CASPER) > kaal + 40, eind + ": de anderen zien de tros in haar handen (" + std::to_string(touw(BRAM)) + " en " + std::to_string(touw(CASPER)) + " stukjes)");
	double scheef = 9.0;      // eindigt het touw bij haar hand, ook bij wie haar van een tel geleden ziet?
	if (const AndereLoper* a = w.loper(CASPER, "Anna")) for (const Houding& h : s(CASPER).motorboten()[AVONTUUR].touwen) {
		const Punt q = in_boot(s(CASPER).motorboten()[AVONTUUR].boot, a->plek);
		scheef = std::fmin(scheef, std::hypot(h.plek.x - q.x, h.plek.z - q.z));
	}
	w.kijk(scheef < 0.7, eind + ": bij Casper hangt het touw bij Anna, " + getal(scheef) + " m");
	const double vaart = schip(BRAM).boot->vaart();
	const int nr = b(ANNA).voordek->in_hand();      // die blijft het, ook als het schip net dit beeld voorbij de paal komt
	druk(ANNA, &Invoer::vastmaken);
	const std::string zei = s(ANNA).meters().bericht;
	std::string hoort;
	const bool vast = w.tot(1.5, [&] { if (hoort.empty()) hoort = s(BRAM).meters().bericht; return overal(nr, true); });
	w.kijk(vast && vaart > 1.0, eind + ": bij " + getal(vaart) + " m/s gooit ze hem om de paal, bij alle drie vast; Anna leest \"" + zei + "\", Bram \"" + hoort + "\"");
	if (voor) {      // Ole maakt plaats voor Anna, bij iedereen
		const bool weg = w.tot(20.0, [] { for (int i = 0; i < DRIE; i++) if (!b(i).ole->achter || b(i).ole->plek.x > -7.0) return false; return true; });
		w.kijk(weg, eind + ": Ole is bij alle drie naar achteren, bij Casper op " + velen::getal(b(CASPER).ole->plek.x) + " m");
	}
	double meest = 0.0, zien = 0.0;
	w.tot(25.0, [&] {
		meest = std::fmax(meest, lijn(BRAM, nr).spanning);
		zien = std::fmax(zien, lijn(CASPER, nr).spanning);
		return false;
	});
	w.kijk(meest > 5000.0 && meest < 25001.0 && schip(BRAM).boot->vaart() < 0.5, eind + ": de lijn houdt het schip van Bram, " + getal(meest / 1000.0) + " kN, nog " + getal(schip(BRAM).boot->vaart()) + " m/s");
	bool gelijk = true;
	for (int i = 0; i < DRIE; i++) gelijk = gelijk && lijn(i, nr).wal.distance_to(lijn(BRAM, nr).wal) < 0.02 && std::fabs(lijn(i, nr).lengte - lijn(BRAM, nr).lengte) < 0.3 && lijn(i, nr).bolder.distance_to(lijn(BRAM, nr).bolder) < 0.01;
	w.kijk(gelijk && std::fabs(zien - meest) < 0.2 * meest, eind + ": iedereen ziet dezelfde lijn, Casper ziet er " + getal(zien / 1000.0) + " kN op");
	// Bram stapt van het stuur en Anna neemt het over: de lijn blijft liggen
	if (voor) {
		druk(BRAM, &Invoer::in_uit);
		w.loop(1.5);
		aan_dek(ANNA, -4.6, 0.3);
		b(ANNA).voordek->leg_weg();
		s(ANNA).neem_motorboot(AVONTUUR);
		w.loop(2.0);
		w.kijk(s(ANNA).aan_stuur() == AVONTUUR && !schip(ANNA).volgt && schip(BRAM).volgt && overal(nr, true), eind + ": Anna neemt het stuur over en de lijn ligt er nog");
		druk(ANNA, &Invoer::in_uit);
		w.loop(1.0);
		s(BRAM).neem_motorboot(AVONTUUR);
		w.loop(2.0);
		w.kijk(s(BRAM).aan_stuur() == AVONTUUR && overal(nr, true), eind + ": Bram pakt het stuur weer, en nog steeds");
	}
	bij_bolder(ANNA, nr);
	w.loop(0.3);
	const std::string knop = s(ANNA).meters().bolder;
	const double lang = lijn(BRAM, nr).lengte;
	in(ANNA).strak = -1.0;      // Bram rekent het schip uit, Anna viert
	w.loop(3.0);
	in(ANNA).strak = 0.0;
	w.loop(1.5);
	const double na = lijn(BRAM, nr).lengte;
	bool zo = true;
	for (int i = 0; i < DRIE; i++) zo = zo && lijn(i, nr).zelf && std::fabs(lijn(i, nr).lengte - na) < 0.1;
	w.kijk(na - lang > 1.8 && na - lang < 3.2 && zo && s(ANNA).meters().lijn_m > 0.0, eind + ": Anna viert de lijn, bij alle drie " + getal(na - lang) + " m langer");
	in(ANNA).strak = 1.0;
	w.loop(3.0);
	in(ANNA).strak = 0.0;
	w.loop(1.0);
	w.kijk(lijn(BRAM, nr).lengte < na - 0.8 && std::fabs(lijn(CASPER, nr).lengte - lijn(BRAM, nr).lengte) < 0.2, eind + ": en weer strakker, " + getal(na - lijn(BRAM, nr).lengte) + " m korter");
	druk(ANNA, &Invoer::vastmaken);
	w.kijk(knop.find("losgooien") != std::string::npos && w.tot(1.5, [&] { return overal(nr, false); }), eind + ": Anna gooit los en bij iedereen is hij los (" + knop + ")");
	for (int i = 0; i < DRIE; i++) b(i).vormen.pop_back();
}

/// Niemand aan het stuur, het schip aan zijn steiger: Casper maakt een lijn los en weer vast.
void leeg() {
	if (s(BRAM).aan_stuur() >= 0) s(BRAM).leg_motorboot(AVONTUUR, schip(BRAM).lig.x, schip(BRAM).lig.y, schip(BRAM).koers * 180.0 / GD_PI);
	w.loop(1.0);
	druk(BRAM, &Invoer::in_uit);
	w.loop(3.0);
	w.kijk(b(BRAM).samen->mijn_motor < 0 && b(ANNA).samen->schipper(AVONTUUR) == nullptr && overal(0, true), "leeg: hij ligt vast aan de steiger en is van niemand");
	bij_bolder(CASPER, 0);
	w.loop(0.3);
	const std::string eerst = s(CASPER).meters().bolder;
	druk(CASPER, &Invoer::vastmaken);
	const bool los = w.tot(2.0, [] { return overal(0, false); });
	w.loop(0.3);
	const std::string dan = s(CASPER).meters().bolder;
	druk(CASPER, &Invoer::vastmaken);
	const bool vast = w.tot(2.0, [] { return overal(0, true); });
	w.kijk(los && vast, "leeg: Casper doet de koplijn los en weer vast, en iedereen ziet dat (" + eerst + ", " + dan + ")");
	w.loop(4.0);
	w.kijk(b(ANNA).ole->achter == b(CASPER).ole->achter && b(BRAM).ole->achter == b(CASPER).ole->achter, "leeg: Ole staat bij iedereen op hetzelfde eind");
	w.kijk(b(CASPER).samen->mijn_motor < 0 && overal(0, true), "leeg: daarna is het schip weer van niemand");
}
}  // namespace

int main(int argc, char** argv) {
	setvbuf(stdout, nullptr, _IONBF, 0);
	w.map = argc > 1 ? argv[1] : ".";
	w.p.reserve(DRIE);
	for (int i = 0; i < DRIE; i++) w.erbij(NAMEN[i]);
	if (!w.open(48980, false)) return 1;
	for (int i = 0; i < DRIE; i++) w.doe_mee(w.p[static_cast<size_t>(i)], i == CASPER ? 48981 : 0, 0.05, 0.08);
	w.kijk(w.tot(8.0, [] { for (int i = 0; i < DRIE; i++) if (!s(i).samen()) return false; return true; }), "drie spelers doen mee");
	w.loop(1.0);
	Vector2 open;
	double beste = 0.0;
	for (double x = -600.0; x < 600.0; x += 20.0) for (double z = -600.0; z < 600.0; z += 20.0) if (const double vrij = -b(ANNA).plas.land_sdf(x, z); vrij > beste) beste = vrij, open = Vector2(x, z);
	s(BRAM).neem_motorboot(AVONTUUR);
	w.loop(1.0);
	langs(open, true);
	langs(open, false);
	leeg();
	std::printf("samen voordek: %d fout\n", w.mis);
	const int mis = w.mis;
	w.p.clear();
	return mis;
}
