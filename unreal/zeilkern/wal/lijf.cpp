// De opgenomen bewegingen mengen en de huid om de botten leggen (scripts/render/mens.gd en mens_beweging.gd).
#include "lijf.h"

#include <algorithm>
#include <cmath>
#include <cstring>

#include "../bron/gd.h"

namespace vletspel {

namespace {
constexpr double OVERGANG = 0.22, LEVEND = 0.35;      // s; iemand met eigen bewegingen komt soms van verder
constexpr double TOT_STAND = 0.3;      // s van lopen naar stilstaan en terug
constexpr double CRAWL_VANAF = 0.35;   // m/s, langzamer is watertrappelen
constexpr double SCHUUR_V = 11.0, KWAST_V = 4.0;      // rad/s: heen en weer met schuurpapier, en met een kwast
constexpr size_t PER_BOT = 12;
}

std::string Lijf::lees(const std::string& json, const std::string& bin) {
	bool goed = false;
	const zeil::Variant d = zeil::Variant::lees_json(json, &goed);
	if (!goed || !d.has("delen") || !d.has("klemmen") || !d.has("hand")) return "te_voet.json";
	size_t n = 0, nh = 0;
	delen.clear();
	for (const zeil::Variant& q : d["delen"]) {
		delen.push_back({q["materiaal"].tekst(), static_cast<int>(zeil::geheel(q["punten"])), static_cast<int>(zeil::geheel(q["hoeken"]))});
		n += static_cast<size_t>(delen.back().punten);
		nh += static_cast<size_t>(delen.back().hoeken);
	}
	botten = static_cast<int>(zeil::geheel(d["botten"]));
	palm_bot = static_cast<int>(zeil::geheel(d["hand"]["bot"]));
	for (int i = 0; i < 3; i++) palm[static_cast<size_t>(i)] = zeil::getal(d["hand"]["plek"][i]);
	if (palm_bot < 0 || palm_bot >= botten) return "te_voet.json";
	const char* const namen[KLEMMEN] = {"staan", "wandel", "stap", "jog", "ren", "crawl", "trappel", "sprong", "landen", "buk", "sluip", "hang", "trek", "steun", "duw", "schuur_bank", "schuur_boot", "kwast_bank", "kwast_boot", "zit", "zwaai"};
	int beelden = 0;
	for (const zeil::Variant& q : d["klemmen"]) {
		const std::string naam = q["naam"].tekst();
		const int b = static_cast<int>(zeil::geheel(q["beelden"]));
		for (int k = 0; k < KLEMMEN; k++) if (naam == namen[k]) klem[k] = {beelden, b, zeil::getal(q["duur"]), zeil::getal(q["meter"])};
		beelden += b;
	}
	for (const Klem& k : klem) if (k.beelden < 1) return "te_voet.json";
	const size_t ns = static_cast<size_t>(beelden) * static_cast<size_t>(botten) * PER_BOT;
	if (n == 0 || botten < 1 || bin.size() != n * (12 + 12 + 8 + 4 + 4) + nh * 4 + ns * 4) return "te_voet.bin";
	const char* p = bin.data();
	const auto haal = [&](auto& doel, size_t aantal) {
		doel.resize(aantal);
		const size_t bytes = aantal * sizeof(doel[0]);
		std::memcpy(doel.data(), p, bytes);
		p += bytes;
	};
	const auto w = std::make_shared<Vast>();
	haal(w->rust, n * 3);
	haal(w->rust_n, n * 3);
	haal(w->plaatje, n * 2);
	haal(w->bot, n * 4);
	haal(w->gewicht, n * 4);
	haal(w->hoeken, nh);
	haal(w->standen, ns);
	for (const uint8_t b : w->bot) if (b >= botten) return "te_voet.bin";
	size_t h = 0;
	for (const Deel& q : delen) for (int i = 0; i < q.hoeken; i++, h++) if (w->hoeken[h] < 0 || w->hoeken[h] >= q.punten) return "te_voet.bin";
	w->midden.assign(static_cast<size_t>(botten) * 3, 0.0f);
	std::vector<float> som(static_cast<size_t>(botten), 1e-6f);
	for (size_t i = 0; i < n * 4; i++) {
		const float g = static_cast<float>(w->gewicht[i]);
		som[w->bot[i]] += g;
		for (size_t k = 0; k < 3; k++) w->midden[w->bot[i] * 3u + k] += g * w->rust[i / 4 * 3 + k];
	}
	for (size_t i = 0; i < w->midden.size(); i++) w->midden[i] /= som[i / 3];
	maat = std::hypot(w->standen[0], w->standen[1], w->standen[2]);
	vast = w;
	plek.clear();
	normaal.clear();
	zoek_gewrichten();
	soort = -1;
	volg(0.0, {});
	return "";
}

std::string Lijf::lees_gebaren(const std::string& json, const std::string& bin) {
	const auto g = std::make_shared<Gebaren>();
	const std::string mis = botten == MENS_BOTTEN ? g->lees(json, bin) : "te_voet.json";
	if (!mis.empty()) return mis;
	if (g->scharnier.size() != MENS_BOTTEN) return "gebaren.json";
	gebaren = g;
	scharnier = g->scharnier;      // precies, in plaats van geschat uit de huid
	for (Arm& q : arm) {
		q.schouder = scharnier[static_cast<size_t>(q.hand - 2)];
		q.elleboog = scharnier[static_cast<size_t>(q.hand - 1)];
		q.pols = scharnier[static_cast<size_t>(q.hand)];
	}
	return "";
}

/// Een stand waarin zijn vingers los gekromd zijn.
std::vector<float> Lijf::vingers() const {
	const auto begin = vast->standen.begin() + static_cast<std::ptrdiff_t>(static_cast<size_t>(klem[STAAN].eerste * botten) * PER_BOT);
	return {begin, begin + static_cast<std::ptrdiff_t>(static_cast<size_t>(botten) * PER_BOT)};
}

/// De stand op fase f (0..1) van een lus.
void Lijf::pak(Botten& uit, Naam k, double f) const {
	const size_t maat = static_cast<size_t>(botten) * PER_BOT;
	const Klem& q = klem[k];
	f = (f - std::floor(f)) * q.beelden;
	const int a = std::min(static_cast<int>(f), q.beelden - 1), b = (a + 1) % q.beelden;
	const float w = static_cast<float>(f - a);
	const float* pa = &vast->standen[static_cast<size_t>(q.eerste + a) * maat];
	const float* pb = &vast->standen[static_cast<size_t>(q.eerste + b) * maat];
	uit.resize(maat);
	for (size_t i = 0; i < maat; i++) uit[i] = pa[i] + (pb[i] - pa[i]) * w;
}

void Lijf::meng(Botten& a, const Botten& b, double w) {
	const float f = static_cast<float>(w);
	for (size_t i = 0; i < a.size(); i++) a[i] += (b[i] - a[i]) * f;
}

/// Mengen maakt de assen van een bot korter en scheef. Zet ze weer haaks en op maat, om het midden van zijn huid, zodat armen en benen niet dunner
/// worden en een model met skelet (dat alleen draaien kan) precies hetzelfde laat zien.
void Lijf::recht() {
	for (size_t b = 0; b < static_cast<size_t>(botten); b++) {
		float* m = &nu[b * PER_BOT];
		const float* c = &vast->midden[b * 3];
		double a[9], was[3];
		for (size_t k = 0; k < 9; k++) a[k] = m[k] / maat;
		for (size_t k = 0; k < 3; k++) was[k] = m[k] * c[0] + m[3 + k] * c[1] + m[6 + k] * c[2] + m[9 + k];
		for (int keer = 0; keer < 8; keer++) {      // steeds het gemiddelde met zijn omgekeerde: dat loopt naar de dichtstbijzijnde zuivere draai
			double u[9];
			for (size_t r = 0; r < 3; r++) for (size_t k = 0; k < 3; k++) {
				const size_t r1 = (r + 1) % 3 * 3, r2 = (r + 2) % 3 * 3, k1 = (k + 1) % 3, k2 = (k + 2) % 3;
				u[r * 3 + k] = a[r1 + k1] * a[r2 + k2] - a[r1 + k2] * a[r2 + k1];
			}
			const double det = a[0] * u[0] + a[1] * u[1] + a[2] * u[2];
			if (det < 1e-3) break;      // precies tussen twee tegengestelde standen in
			double fout = 0.0;
			for (size_t k = 0; k < 9; k++) {
				const double beter = 0.5 * (a[k] + u[k] / det);
				fout = std::fmax(fout, std::fabs(beter - a[k]));
				a[k] = beter;
			}
			if (fout < 1e-6) break;
		}
		for (size_t k = 0; k < 9; k++) m[k] = static_cast<float>(a[k]) * maat;
		for (size_t k = 0; k < 3; k++) m[9 + k] = static_cast<float>(was[k] - m[k] * c[0] - m[3 + k] * c[1] - m[6 + k] * c[2]);
	}
}

/// Stilstaan, lopen of rennen: de twee opnames die bij deze vaart horen, zonder sprong ertussen.
double Lijf::gang(Botten& uit, double v, double dt, bool praat) {
	const auto snel = [&](int k) { return klem[k].meter / klem[k].duur; };
	int k = WANDEL;
	while (k < JOG && v >= snel(k + 1)) k++;
	const double w = std::clamp((v - snel(k)) / (snel(k + 1) - snel(k)), 0.0, 1.0), wil_stil = std::clamp((0.7 - v) / 0.65, 0.0, 1.0);
	staat = leeft() ? staat + std::clamp(wil_stil - staat, -dt / TOT_STAND, dt / TOT_STAND) : wil_stil;      // wie wegrent heeft even nodig om zijn armen mee te krijgen
	const double stil = zeil::smoothstep(0.0, 1.0, staat);
	Botten ander;
	pak(uit, static_cast<Naam>(k), fase);
	if (w > 0.001) {
		pak(ander, static_cast<Naam>(k + 1), fase);
		meng(uit, ander, w);
	}
	if (stil > 0.001) {
		if (leeft()) gebaren->botten(gewoonte.volg(dt, *gebaren, praat ? Gewoonte::PRATEN : Gewoonte::RUST), vingers(), ander);
		else pak(ander, STAAN, tijd / klem[STAAN].duur);
		if (stil > 0.999) uit = ander;
		else if (leeft()) uit = tussen(uit, ander, stil);      // een hand die net bij zijn gezicht was, zwaait omlaag en schiet niet dwars door hem heen
		else meng(uit, ander, stil);
	}
	return 1.0 / (klem[k].meter + (klem[k + 1].meter - klem[k].meter) * w);
}

void Lijf::volg(double dt, const LijfStand& wil) {
	tijd += dt;
	if (!zonder.empty()) {      // anders zou hij bij een nieuwe beweging twee keer zo ver kijken
		nu.swap(zonder);
		zonder.clear();
	}
	const double v = std::fabs(wil.vaart);
	const int nieuw = wil.soort == LijfStand::ZWEM && v > CRAWL_VANAF ? static_cast<int>(LijfStand::CRAWL_NR) : static_cast<int>(wil.soort);
	const bool begint = nieuw != soort;
	if (begint) {
		van = nu;
		over = soort < 0 ? 1.0 : 0.0;
		soort = nieuw;
	}
	if (wil.soort == LijfStand::GANG) {
		loopt = leeft() ? loopt + (v - loopt) * std::fmin(1.0, dt * 6.0) : v;      // wie ineens stilstaat, zet eerst zijn voet nog neer
		double per_m = gang(nu, loopt, dt, wil.praat);
		if (wil.buk > 0.001) {
			Botten laag, sluip;
			pak(laag, BUK, 0.0);
			pak(sluip, SLUIP, fase);
			meng(laag, sluip, std::fmin(1.0, v / 1.2));
			meng(nu, laag, wil.buk);
			per_m += (1.0 / klem[SLUIP].meter - per_m) * wil.buk;
		}
		fase += v * dt * per_m;
	} else if (nieuw == LijfStand::CRAWL_NR) {
		pak(nu, CRAWL, fase);
		fase += dt / klem[CRAWL].duur * std::clamp(v, 0.8, 2.0);
	} else if (wil.soort == LijfStand::TREK || wil.soort == LijfStand::DUW) {      // klaarstaan of vol aan het werk; de voeten gaan met de vaart mee
		const bool trek = wil.soort == LijfStand::TREK;
		Botten werk;
		pak(nu, trek ? HANG : STEUN, 0.0);
		pak(werk, trek ? TREKT : DUWT, fase);
		meng(nu, werk, std::clamp(trek ? std::fmax(wil.buk, v) : v, 0.0, 1.0));
		fase += dt * (2.0 + 6.0 * std::fmin(1.0, v)) / 6.283185307179586;
	} else if (wil.soort == LijfStand::SCHUUR || wil.soort == LijfStand::KWAST) {
		const bool schuur = wil.soort == LijfStand::SCHUUR;
		Botten bank;
		pak(nu, schuur ? SCHUUR_BOOT : KWAST_BOOT, fase);
		if (wil.buk > 0.001) {
			pak(bank, schuur ? SCHUUR_BANK : KWAST_BANK, fase);
			meng(nu, bank, std::fmin(1.0, wil.buk));
		}
		fase += dt * (schuur ? SCHUUR_V : KWAST_V) / 6.283185307179586;
	} else if (wil.soort == LijfStand::ZWEM || wil.soort == LijfStand::ZIT || wil.soort == LijfStand::ZWAAI) {
		const Naam k = wil.soort == LijfStand::ZWEM ? TRAPPEL : wil.soort == LijfStand::ZIT ? ZITTEN : ZWAAIEN;
		if (leeft() && k != TRAPPEL) gebaren->botten(gewoonte.volg(dt, *gebaren, k == ZITTEN ? Gewoonte::ZITTEN : Gewoonte::ZWAAIEN), vingers(), nu);
		else pak(nu, k, tijd / klem[k].duur);
	}
	else if (wil.soort == LijfStand::JUICH) {
		if (leeft()) gebaren->botten(gewoonte.volg(dt, *gebaren, Gewoonte::JUICHEN), vingers(), nu);
		else pak(nu, STAAN, tijd / klem[STAAN].duur);
	}
	else pak(nu, wil.soort == LijfStand::SPRONG ? IN_LUCHT : NEER, 0.0);
	fase -= std::floor(fase);
	if (over < 1.0) {
		over = std::fmin(1.0, over + dt / (leeft() ? LEVEND : OVERGANG));
		const double f = zeil::smoothstep(0.0, 1.0, over);
		if (leeft()) {
			if (begint) begin = nu;
			vloei(f);
		}
		else {
			Botten uit = van;
			meng(uit, nu, f);
			nu = uit;
		}
	}
	recht();
	oud = true;
}

std::array<double, 3> Lijf::hand() const {
	const float* b = &nu[static_cast<size_t>(palm_bot) * PER_BOT];
	std::array<double, 3> uit{};
	for (size_t k = 0; k < 3; k++) uit[k] = b[k] * palm[0] + b[3 + k] * palm[1] + b[6 + k] * palm[2] + b[9 + k];
	return uit;
}

void Lijf::vorm() const {
	oud = false;
	const std::vector<float>&rust = vast->rust, &rust_n = vast->rust_n;
	plek.resize(rust.size());
	normaal.resize(rust.size());
	for (size_t i = 0; i * 3 < rust.size(); i++) {
		float m[PER_BOT] = {};
		for (size_t q = i * 4; q < i * 4 + 4; q++) {
			if (vast->gewicht[q] == 0) continue;
			const float w = static_cast<float>(vast->gewicht[q]) / 255.0f;
			const float* b = &nu[vast->bot[q] * PER_BOT];
			for (size_t k = 0; k < PER_BOT; k++) m[k] += b[k] * w;
		}
		const float *p = &rust[i * 3], *r = &rust_n[i * 3];
		for (size_t k = 0; k < 3; k++) {
			plek[i * 3 + k] = m[k] * p[0] + m[3 + k] * p[1] + m[6 + k] * p[2] + m[9 + k];
			normaal[i * 3 + k] = m[k] * r[0] + m[3 + k] * r[1] + m[6 + k] * r[2];
		}
	}
}

}  // namespace vletspel
