// Ole op het voordek van de Avontuur: gooit hij uit zichzelf als het gas eraf is, laat hij je met rust als je langsvaart, luistert hij naar de knop,
// en maakt hij plaats?   test_ole <map van het spel>
#include <cmath>
#include <cstdio>

#define private public      // het schip wordt hier zelf neergelegd
#include "vlet_spel.h"
#include "ole.h"
#undef private
#include "lees_los.h"

using namespace vletspel;

namespace {
int mis = 0;
void kijk(bool goed, const std::string& wat, double a = 0.0, double b = 0.0) {
	if (!goed) mis++;
	std::printf("%s ole: %s (%.2f, %.2f)\n", goed ? "[GOED]" : "[FOUT]", wat.c_str(), a, b);
}

VletSpel s;
VletSpel::Binnen* b = nullptr;
int nr = -1;
Vector2 open;
Vector3 was;
double sprong = 0.0, muur = 0.0;      // m: de grootste stap van Ole in een beeld, en hoe ver hij ooit van het dek onder hem was

VletSpel::Binnen::Motorplek& m() { return b->motorboten[static_cast<size_t>(nr)]; }
boten::Wachtschip& w() { return *m().boot->wachtschip(); }
VletSpel::Binnen::Ole& ole() { return *b->ole; }

const AndereLoper* zie_ole() {
	for (const AndereLoper& l : s.klussers()) if (l.kleren.haar == 3 && l.zegt && m().tot(l.plek.x, l.plek.z) < 0.1) return &l;
	return nullptr;
}
void tik(Invoer in) {
	s.verder(1.0 / 60.0, in);
	const Vector3 p = ole().plek;
	if (was.length() > 0.0) sprong = std::fmax(sprong, p.distance_to(was));
	was = p;
	const double top = m().hut->top(p.x, p.z);
	muur = std::fmax(muur, std::isnan(top) ? 9.0 : std::fabs(top - p.y));
}
template <class F> bool tot(double tijd, const Invoer& in, F&& klaar) {
	for (int i = 0; i < tijd * 60; i++) {
		tik(in);
		if (klaar()) return true;
	}
	return false;
}
void loop(double tijd, const Invoer& in = {}) { tot(tijd, in, [] { return false; }); }
void druk() {
	Invoer in;
	in.vastmaken = true;
	tik(in);
}

/// Op open water met deze vaart langs een paal aan stuurboord (1) of bakboord (-1), zoveel m voor het midden.
void langs(double vaart, double vooruit, double kant) {
	b->vormen.resize(b->vaste_vormen);
	b->leg_neer(m(), open.x, open.y, 0.8);
	w().trossen.zet_alle(false);
	w().vast = false;
	w().neem_vaart(w().houding().kolom(0) * vaart);
	b->aan_stuur = nr;
	b->te_voet = false;
	const Vector3 p = w().houding() * Vector3(vooruit, 0.0, 3.4 * kant) + w().plek();
	b->vormen.push_back({Vector2(p.x, p.z), Vector2(p.x, p.z), 0.15, false});
	ole().los_bij = Vector3(1e6, 0.0, 0.0);
	ole().mag = ole().tweede = true;
}
int vast() { return w().trossen.aantal_vast(); }

void uit_zichzelf(double vaart, double kant) {
	const std::string naam = kant > 0.0 ? "stuurboord" : "bakboord";
	langs(vaart, 17.0, kant);
	const bool pakte = tot(12.0, {}, [&] { return ole().lijn >= 0 && ole().pakt > 0.9 && ole().plek.z * kant > 0.5; });
	const size_t touw = s.motorboten()[static_cast<size_t>(nr)].touwen.size();
	kijk(pakte && vast() == 0 && ole().plek.z * kant > 0.0, naam + ": er komt een paal aan en Ole staat aan die kant met de tros (stukjes touw)", static_cast<double>(touw));
	std::string zei;
	const bool lag = tot(12.0, {}, [&] { zei = s.meters().bericht; return vast() > 0; });
	const double v = w().vaart();
	tik({});
	const AndereLoper* o = zie_ole();
	kijk(lag && o && !o->naam.empty(), naam + ": gas eraf, hij gooit zelf (m/s): " + zei + " / " + (o ? o->naam : ""), v);
	double meest = 0.0;
	tot(40.0, {}, [&] { for (const auto& l : w().trossen.lijnen) meest = std::fmax(meest, l.spanning); return false; });
	kijk(vast() > 0 && w().vaart() < 0.4 && meest > 1000.0 && meest < 25001.0, naam + ": de lijn houdt het schip (N, m/s)", meest, w().vaart());
	druk();
	kijk(vast() == 0, naam + ": op de knop gooit hij los: " + s.meters().bericht);
	loop(6.0);
	kijk(vast() == 0, naam + ": en hij gooit niet meteen weer");
}

void met_gas() {
	langs(2.2, 20.0, 1.0);
	Invoer gas;
	gas.gas = 1.0;
	std::string kan;
	const bool lang = tot(9.0, gas, [&] { if (kan.empty()) kan = s.meters().ole; return m().dek->naar_schip(Vector3(b->vormen.back().a.x, 0.0, b->vormen.back().a.y)).x < 0.0; });
	kijk(lang && vast() == 0 && !kan.empty(), "met gas erop vaart hij erlangs, met het aanbod: " + kan, w().vaart());
	langs(2.2, 20.0, 1.0);
	tot(9.0, gas, [&] { return !s.meters().ole.empty(); });
	const double v = w().vaart();
	const std::string zou = s.meters().ole;
	Invoer in = gas;
	in.vastmaken = true;
	tik(in);
	kijk(vast() == 1 && v > 1.0, "met gas erop gooit hij op de knop (m/s): " + zou + ", " + s.meters().bericht, v);
}

/// Jij loopt van het stuur naar het voordek, en weer weg.
void plaats_maken() {
	langs(0.0, 60.0, 1.0);
	loop(3.0);
	kijk(!ole().achter && ole().plek.x > 7.0 && zie_ole(), "je stuurt alleen: Ole staat op het voordek (m voor het midden)", ole().plek.x);
	const auto zet = [&](double x, double z) {
		b->aan_stuur = -1;
		b->te_voet = true;
		m().dek->zet(w().houding(), w().plek());
		m().dek->lok = Vector3(x, m().hut->top(x, z), z);
		m().dek->aan_boord = m().boot->iemand = true;
		m().dek_koers = m().boot->koers();
		b->draag(1.0, 0.0);
	};
	zet(8.0, 0.8);
	loop(20.0);
	kijk(ole().achter && ole().plek.x < -7.0 && ole().plek.z < 0.0 && zie_ole(), "jij staat op het voordek: hij liep langs de andere kant naar achteren (m)", ole().plek.x, ole().plek.z);
	kijk(s.meters().tros == "tros pakken", "en jij kunt een tros pakken: " + s.meters().tros);
	zet(-6.94, 0.0);
	loop(22.0);
	kijk(!ole().achter && ole().plek.x > 7.0, "jij gaat weg: hij staat weer voorop (m)", ole().plek.x);
}

/// Thuiskomen: een lijn van Ole, en dan de rest.
void thuis() {
	langs(0.0, 60.0, 1.0);
	b->leg_neer(m(), m().lig.x, m().lig.y, m().koers);
	w().trossen.zet_alle(false);
	w().vast = false;
	const bool een = tot(10.0, {}, [] { return vast() > 0; });
	const bool kan = tot(10.0, {}, [] { return s.meters().ole == "Alles vastmaken"; });
	druk();
	kijk(een && kan && (w().vast || w().trossen.alles_vast()), "op zijn ligplaats: eerst zijn lijn, en met de knop de rest: " + s.meters().bericht, vast());
	loop(20.0);
	kijk(w().vaart() < 0.1 && ole().lijn < 0, "hij ligt vast en Ole heeft zijn handen vrij");
}
}  // namespace

int main(int argc, char** argv) {
	if (argc < 2) return 1;
	const std::string map = argv[1], fout = s.laad([&](const char* n) { return lees_los(map, n); }, 0);
	if (!fout.empty()) return std::printf("[FOUT] laden: %s\n", fout.c_str()), 1;
	b = s.b.get();
	for (size_t i = 0; i < b->motorboten.size(); i++) if (b->motorboten[i].hut) nr = static_cast<int>(i);
	double beste = 0.0;
	for (double x = -600.0; x < 600.0; x += 20.0) for (double z = -600.0; z < 600.0; z += 20.0) if (const double vrij = -b->plas.land_sdf(x, z); vrij > beste) beste = vrij, open = Vector2(x, z);
	b->windkracht = 0.0;
	b->zet_wind();
	b->vaste_vormen = b->vormen.size();
	uit_zichzelf(0.9, 1.0);
	uit_zichzelf(2.0, -1.0);
	met_gas();
	plaats_maken();
	thuis();
	kijk(sprong < 0.05 && muur < 0.35, "hij loopt nergens doorheen en verspringt nooit (m per beeld, m van het dek)", sprong, muur);
	return mis;
}
