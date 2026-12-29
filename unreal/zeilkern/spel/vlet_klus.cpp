// Klussen in de botenloods: beginnen en stoppen, de invoer, en alles wat Unreal ervan tekent en laat horen.
#include "helling.h"
#include "klus.h"
#include "loods.h"
#include "toetsen.h"

#include <array>

namespace vletspel {

using namespace eigen;
using namespace helling;

namespace {
constexpr double OOG = 1.62;                                          // m boven je voeten
constexpr double HOEK_A = 3.65, HOEK_D = -11.12, VLOER = KADE + LOODS_VLOER; // de wand van de verfhoek
constexpr double DIEP = 0.78, BREED = 2.4, HOEK_R = 1.7;              // m; zo dicht bij de spullen kun je beginnen
constexpr double LOOP = 0.5;                                          // rustiger lopen dan buiten
/// Waar de spullen liggen, in de assen van de verfhoek (scripts/world/terrein/verfhoek.gd).
const Vector3 LIGT[SPULLEN] = {{-0.44, 0.80, -1.02}, {-0.44, 0.80, -0.80}, {-0.44, 0.80, -0.58}, {-0.44, 0.80, -0.36}, {-0.40, 0.80, -0.12}, {-0.64, 0.0, 0.06},
		{-0.34, 1.10, 0.50}, {-0.34, 1.10, 0.76}, {-0.34, 1.10, 1.02}, {-0.38, 0.63, 0.76}, {-0.30, 0.80, 0.13}, {-0.28, 0.0, -0.80}, {-0.66, 0.80, -0.47}};
constexpr double MIDDEN[] = {0.0, 0.01, 0.13, 0.2, 0.09, 0.30, 0.02};  // m, hoogte van het midden per SpulSoort

struct Klank { const char* lus; double toon, sterkte; };
Klank klank(int s) {
	switch (spul_soort(s)) {
	case SCHUURPAPIER: return {"klus_schuren", s == K80 ? 0.80 : s == K120 ? 0.92 : s == K150 ? 1.04 : 1.20, 0.50 - 0.05 * s};      // grover papier klinkt lager
	case SOP: return {"klus_spons", 0.92, 0.80};
	case SPONS: return {"klus_spons", 1.0, 0.80};
	case VERF: return {"klus_kwast", 1.0, 1.0};
	case VLAM: return {"klus_brander", 1.0, 0.30};
	default: return {"", 1.0, 0.0};
	}
}
}

void VletSpel::Binnen::Klus::begin(const std::string& vlet_huid) {
	beeld.er = b.helling->er;
	if (!beeld.er) return;
	huid.lees(vlet_huid);
	hoek = op_terrein(HOEK_A, HOEK_D, VLOER);
	for (int i = 0; i < HOUTSTUKKEN; i++) {
		const HoutInfo& h = HOUT_INFO[i];
		Hout& w = hout[i];
		w.vorm.zet(LAK, hout_vorm(static_cast<HoutStuk>(i)));
		w.schade = std::make_unique<BootSchade>(w.vorm, huid);
		w.schade->lak = h.kleur;
		w.staat = oud_hout(static_cast<HoutStuk>(i), 18 + i);
		w.schade->neem_over(w.staat);
		w.plek = op_terrein(h.a, h.d, KADE + h.hoog) * Stand3{Basis(Vector3(0.0, 0.0, -1.0), Vector3(0.0, 1.0, 0.0), Vector3(1.0, 0.0, 0.0)), Vector3()};
		beeld.hout[i] = houding(w.plek);
	}
	radio_begin();
	beeld.verfhoek = houding(hoek);
	for (int i = 0; i < SPULLEN; i++) beeld.spul[i] = houding(hoek * Stand3{draai_y(spul_soort(i) == SCHUURPAPIER ? 0.12 * (i - 1.5) : 0.0), LIGT[i]});
}

Stand3 VletSpel::Binnen::Klus::op_terrein(double a, double d, double hoog) const {
	const Terrein& t = b.helling->t;
	double x = 0.0, z = 0.0;
	t.naar_kaart({a, d}, x, z);
	return {Basis(Vector3(t.uit[0], 0.0, t.uit[1]), Vector3(0.0, 1.0, 0.0), Vector3(t.langs[0], 0.0, t.langs[1])), Vector3(x, hoog, z)};
}

helling::Plek VletSpel::Binnen::Klus::mijn_plek() const { return b.helling->t.naar_terrein(b.loper.x, b.loper.z); }

Vector3 VletSpel::Binnen::Klus::plek_van(int s) const { return hoek * (LIGT[s] + Vector3(0.0, MIDDEN[spul_soort(s)], 0.0)); }

bool VletSpel::Binnen::Klus::in_loods() const {
	const helling::Plek p = mijn_plek();
	return beeld.er && b.te_voet && !b.loper.zwemt && p.a > LOODS_A0 && p.a < LOODS_A1 && p.d > LOODS_D0 && p.d < LOODS_D1;
}

bool VletSpel::Binnen::Klus::bij_hoek() const {
	if (!in_loods() || b.bezig() || b.helling->bezig()) return false;
	const helling::Plek p = mijn_plek();
	return std::hypot(p.d - HOEK_D + DIEP, maxf(0.0, std::fabs(p.a - HOEK_A) - BREED * 0.5)) < HOEK_R;
}

bool VletSpel::Binnen::Klus::pak_op() {
	if (bezig() || !bij_hoek()) return false;
	beeld.bezig = true;
	kijk_p = -0.30;
	const Vector3 r = hoek * Vector3(0.0, 0.0, clampf(mijn_plek().a - HOEK_A, -0.9, 0.9)) - Vector3(b.loper.x, b.loper.y, b.loper.z);
	kijk_y = std::atan2(r.z, -r.x);      // met je gezicht naar de spullen
	werkte = false;
	donker = 0.0;
	bool iets = false;
	for (const bool h : heb) iets = iets || h;
	tip(iets ? "Verder klussen!" : "Kijk naar een ding en pak het met " + toets_naam(GEBRUIKEN) + ". Handschoenen heb je al aan.", 5.0);
	return true;
}

void VletSpel::Binnen::Klus::stop() {
	if (!bezig()) return;
	leiding_doet();
	hulp.t = 0.0;
	bewaar();
	if (BootSchade* s = schade()) s->wijs_aan(nullptr);
	b.eigen->schade.ruim_op();
	b.loods->schade.ruim_op();
	for (Hout& h : hout) h.schade->ruim_op();
	beeld.bezig = false;
	beeld.kijkt = NIETS_VAST;
	beeld.stof.clear();
	beeld.geluid.lus = "";
	beeld.geluid.sterkte = beeld.tril = 0.0;
	waar = GEEN;
	raak = {};
	gaaf = {};
}

void VletSpel::Binnen::Klus::neem_invoer(Invoer& i) {
	in = {};
	if (!bezig()) return;
	in = {i.gebruiken, i.in_uit, i.klus_draai, i.klus_hulp, i.klus_werk, i.klus_kies, i.klus_volgende, i.klus_radio};
	kijk_y -= i.kijk_x;
	kijk_p = clampf(kijk_p - i.kijk_y, -1.35, 1.2);
	if (hulp.t > 0.0) {      // de leiding is bezig: even wachten
		in = {};
		i.lopen = {};
	}
	Invoer uit;      // alle andere toetsen doen nu niets
	uit.lopen = i.lopen;
	const double l = maxf(1.0, std::hypot(i.lopen.vooruit, i.lopen.opzij));
	uit.lopen.vooruit *= LOOP / l;
	uit.lopen.opzij *= LOOP / l;
	uit.lopen.rennen = false;
	uit.lopen.kijk = kijk_y;
	i = uit;
}

void VletSpel::Binnen::Klus::bewaar() {
	b.eigen->bewaar_schade();
	bool anders = b.loods->schade.bewaar(b.loods->staat);
	for (Hout& h : hout) anders |= h.schade->bewaar(h.staat);
	if (anders) b.eigen->veranderd();      // dan wordt het profiel bewaard
}

void VletSpel::Binnen::Klus::verder(double dt) {
	if (!beeld.er) return;
	radio_verder(dt);
	for (Hout& h : hout) if (h.schade->verder(dt) > 0 && h.schade->bewaar(h.staat)) b.eigen->veranderd();
	b.meters.klus = nullptr;
	if (bezig() && (!in_loods() || b.bezig() || in.stop)) stop();
	if (!bezig()) {
		if (!in_loods()) {      // wie naar buiten loopt, zet alles eerst terug
			for (bool& h : heb) h = false;
			nu = NIETS_VAST;
		} else if (bij_hoek()) {
			b.meters.tip.clear();
			b.meters.knoppen = {{"Klussen: spullen pakken", GEBRUIKEN, "RB"}};
		} else if (bij_radio()) {
			b.meters.tip.clear();
			b.meters.knoppen = {{beeld.radio.aan ? "Radio uit" : "Radio aan", GEBRUIKEN, "RB"}};
		}
		for (int i = 0; i < SPULLEN; i++) beeld.spul[i].zichtbaar = !heb[i];
		return;
	}
	oog = Vector3(b.loper.x, b.loper.y + OOG - b.loper.zak(), b.loper.z);
	kijk = Vector3(-std::cos(kijk_y) * std::cos(kijk_p), std::sin(kijk_p), std::sin(kijk_y) * std::cos(kijk_p));
	if (hulp.t <= 0.0) kies_waar();
	zoek();
	toetsen();
	const bool druk = in.werk;
	if (druk && !werkte) waarom_niet();
	const bool werkt = druk && werk(dt);
	const double emmer = spul_soort(nu) == VERF ? 2.6 : 3.2;
	if (!druk && werkte && vol < 0.6 * emmer) doop();      // alvast een volle kwast voor de volgende streek
	werkte = druk;

	const Vector3 z = -kijk, x = Vector3(0.0, 1.0, 0.0).cross(z).normalized();
	handen.neem(nu);
	handen.verder(dt, {Basis(x, z.cross(x), z), oog}, hand_doel(), werkt, clampf(b.loper.vaart / 1.5, 0.0, 1.0));
	if (BootSchade* s = schade()) s->wijs_aan(raak.plek && !druk ? raak.plek : nullptr);
	beeld.oog = punt(oog);
	beeld.kijk = punt(kijk);
	maak_beeld(dt, werkt);
}

void VletSpel::Binnen::Klus::maak_beeld(double dt, bool werkt) {
	tip_t -= dt;
	donker = maxf(0.0, donker - dt * 2.5);
	week_verder(dt);
	handen.maak(beeld);
	for (int i = 0; i < SPULLEN; i++) beeld.spul[i].zichtbaar = !heb[i];
	beeld.kijkt = spul;
	beeld.tril = werkt && spul_soort(nu) == SCHUURPAPIER ? 0.12 : 0.0;
	maak_geluid(werkt);
	zet_stand();
	b.meters.tip.clear();
	b.meters.knoppen.clear();
	b.meters.klus = &beeld.stand;
}

void VletSpel::Binnen::Klus::maak_geluid(bool werkt) {
	KlusGeluid& g = beeld.geluid;
	const auto k = klank(werkt ? nu : NIETS_VAST);
	g.lus = k.lus;
	g.toon = k.toon;
	g.sterkte = k.sterkte;
	const int nr = static_cast<int>(std::floor((handen.fase - GD_PI) / GD_TAU));      // de hamer raakt het staal als de slag weer nul is
	if (werkt && nu == HAMER && nr != slag) g.hamer++;
	slag = nr;
}

/// Waar de hand heen gaat, op de kaart.
KlusHand::Doel VletSpel::Binnen::Klus::hand_doel() {
	if (waar == GEEN || nu == NIETS_VAST) return {};
	const Stand3 st = stand_van();
	const auto naar = [&](const Plaats& p) { return Vector3(p.x, p.y, p.z); };
	const auto stof = [&](Zone zone) {
		const float* k = &SPUL[int{VERF_ROOD} + zone].r;
		uint32_t uit = 0;
		for (int i = 0; i < 3; i++) uit = uit << 8 | static_cast<uint32_t>(std::lround(lerpf(k[i], std::array<double, 3>{0.85, 0.8, 0.76}[static_cast<size_t>(i)], 0.55) * 255.0));
		return uit;
	};
	if (gaaf.er) {
		const Vector3 n = (st.basis * naar(gaaf.normaal)).normalized();
		const Vector3 langs = std::fabs(n.dot(st.basis.kolom(0))) < 0.8 ? st.basis.kolom(0) : st.basis.kolom(2);
		return {true, st * naar(gaaf.punt), n, (langs - n * n.dot(langs)).normalized(), stof(gaaf.zone)};
	}
	if (!raak.plek || (nu != BRANDER && nu != HAMER && !kan_werken())) return {};
	return {true, st * naar(raak.punt), (st.basis * naar(raak.plek->d.n)).normalized(), (st.basis * naar(raak.plek->t)).normalized(), stof(raak.plek->d.zone)};
}

LijfStand VletSpel::Binnen::Klus::mijn_stand(int& vast) const {
	LijfStand s = b.loper.stand();
	if (!bezig()) return s;
	vast = nu;
	if (nu == NIETS_VAST || !in.werk || waar == GEEN) return s;
	return {spul_soort(nu) == SCHUURPAPIER ? LijfStand::SCHUUR : LijfStand::KWAST, s.vaart, is_hout() ? 1.0 : 0.0};
}

const KlusBeeld& VletSpel::klus() const { return b->klus->beeld; }
const eigen::SchadeBeeld& VletSpel::hout_schade(int stuk) { return b->klus->hout[stuk].schade->beeld(); }

}  // namespace vletspel
