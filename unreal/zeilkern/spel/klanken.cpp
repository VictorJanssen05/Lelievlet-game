// Hoe hard alles om je heen en aan boord klinkt.
#include "klanken.h"

#include <algorithm>
#include <cmath>

namespace vletspel {

const char* const LUS_OPNAME[LUSSEN] = {"riet", "blad", "oever", "stad", "krekels", "vallen", "kabbel", "vaart", "zeil_ritsel", "zeil_klapper", "schoot", "zwem", "tuig", "hijs", "wrik", "sluis_water", "sluis_deur", "sluis_lek", "brug", "kinderen", "weg", "anker_uit", "anker_op", "frituur", "vaart", "zeil_klapper",
	"rib_laag", "rib_hoog", "diesel_klein", "diesel_groot_laag", "diesel_groot_hoog", "viertakt_laag", "viertakt_hoog"};
const std::vector<LosseKlank> LOSSE_KLANKEN = {{"plons", 3}, {"golfklap", 4}, {"touw", 3}, {"gijp_doek", 1}, {"giek", 1}, {"stootwil", 4}, {"hoos", 2}, {"anker", 1}, {"sluis_klap", 1}, {"bami_klets", 3},
	{"start_buitenboord", 1}, {"start_diesel", 1}, {"start_schip", 1}, {"uit_buitenboord", 1}, {"uit_diesel", 1}, {"uit_schip", 1}};

namespace {
double glad_deel(double van, double tot, double x) {
	const double t = std::clamp((x - van) / (tot - van), 0.0, 1.0);
	return t * t * (3.0 - 2.0 * t);
}
double meter(const Punt& a, const Punt& b) { return std::hypot(a.x - b.x, a.y - b.y, a.z - b.z); }
/// Van heel veel wordt het niet meer dan 1.
double vol_van(double veel, double half) { return veel / (veel + half); }

// per soort motor (geluid.h): zijn twee lussen, hoe ver hij draagt, en de opnames van starten en afslaan
constexpr int MOTOR_LUS[KLANKEN][2] = {{L_BUITENBOORD, L_BUITENBOORD_HOOG}, {L_DIESEL, -1}, {L_SCHIP, L_SCHIP_HOOG}, {L_VIERTAKT, L_VIERTAKT_HOOG}};
constexpr double MOTOR_OOR[KLANKEN] = {15.0, 15.0, 25.0, 13.0};      // m: zo ver weg klinkt hij half zo hard
const char* const START[KLANKEN] = {"start_buitenboord", "start_diesel", "start_schip", "start_buitenboord"};
const char* const UIT[KLANKEN] = {"uit_buitenboord", "uit_diesel", "uit_schip", "uit_buitenboord"};
constexpr double START_VAN[KLANKEN] = {0.9, 0.7, 1.7, 0.9}, START_TOT[KLANKEN] = {2.0, 1.9, 3.8, 2.0};      // s: dan slaat hij aan, en dan is de opname uit
constexpr double VOGEL_MAX = 0.55;                        // een vogel vlak naast je overstemt geen motor
constexpr double BOOT_OOR = 10.0;                         // m: zo ver van de boot klinkt hij half zo hard
}  // namespace

KlankGroep lus_groep(int lus) {
	return lus >= L_BUITENBOORD ? K_MOTOR : lus == L_SCHOOT || lus == L_ZWEM || lus == L_HIJS || lus == L_WRIK || lus == L_ANKER_UIT || lus == L_ANKER_OP || lus == L_FRITUUR || lus == L_SLUIS_DEUR ? K_EFFECT : K_NATUUR;
}

double Klanken::r() {
	zaad = zaad * 1664525U + 1013904223U;
	return static_cast<double>(zaad >> 8) / 16777216.0;
}

void Klanken::vergeet() {
	eerste = true;
	rust_golf = rust_giek = 1.0;
}

void Klanken::roep(const char* naam, int aantal, KlankGroep groep, double sterkte, const Punt& plek) {
	if (sterkte > 0.01) eens.push_back({naam, 1 + std::min(static_cast<int>(r() * aantal), aantal - 1), groep, std::min(sterkte, 1.0), 0.93 + 0.14 * r(), plek});
}

void Klanken::verder(const KlankStand& s, const Vogels::Waar& waar, double dt) {
	eens.clear();
	if (dt <= 0.0) return;
	const double buiten = s.binnen ? 0.3 : 1.0, bij_boot = 2.0 * afstand_deel(meter(s.oor, s.boot), BOOT_OOR);
	const auto zet = [&](Lus nr, double doel, double toon, double per_s) {
		LusKlank& l = lussen[nr];
		l.sterkte += (std::clamp(doel, 0.0, 1.0) - l.sterkte) * (eerste ? 1.0 : std::min(1.0, dt * per_s));
		if (doel <= 0.0 && l.sterkte < 0.001) l.sterkte = 0.0;
		l.toon = toon;
	};
	/// Wat verspreid ligt, komt meer van een kant als het aan een kant ligt; de plek ligt 20 m die kant op.
	const auto rond = [&](Lus nr, const Rondom& w) {
		const double l = std::hypot(w.x, w.z);
		LusKlank& k = lussen[nr];
		if (l > 1e-6) k.plek = {s.oor.x + w.x / l * 20.0, s.oor.y, s.oor.z + w.z / l * 20.0};
		k.kant = std::min(l, 1.0) * 0.7;      // nooit helemaal in een oor
	};
	const double ruist = glad_deel(1.0, 10.0, s.wind);
	// de natuur
	rond(L_RIET, s.riet);
	zet(L_RIET, buiten * 0.95 * vol_van(s.riet.veel, 2.0) * (0.12 + 0.88 * ruist), 0.93 + 0.12 * ruist, 1.0);
	rond(L_BLAD, s.bomen);
	zet(L_BLAD, buiten * 0.75 * vol_van(s.bomen.veel, 0.15) * (0.08 + 0.92 * ruist), 0.93 + 0.12 * ruist, 1.0);
	rond(L_OEVER, s.kant);
	zet(L_OEVER, buiten * 0.6 * std::exp(-std::fabs(s.oever) / 14.0) * (0.10 + 0.90 * glad_deel(0.0, 0.18, s.golf)), 1.0, 1.0);
	zet(L_STAD, buiten * (s.stad ? 0.20 : 0.07) * (s.dag == 3 ? 0.6 : 1.0) * (1.0 - 0.6 * ruist), 1.0, 0.5);
	const double avond = s.dag == 3 ? 1.0 : s.dag == 2 ? 0.45 : 0.0;
	rond(L_KREKELS, s.kant);
	zet(L_KREKELS, buiten * 0.5 * avond * std::exp(-std::max(s.oever, 0.0) / 35.0) * (1.0 - glad_deel(4.0, 9.0, s.wind)), 1.0, 0.5);
	// de vallen van de jachten tikken tegen de masten
	rond(L_VALLEN, s.masten);
	zet(L_VALLEN, buiten * vol_van(s.masten.veel, 0.01) * glad_deel(3.0, 11.0, s.wind), 0.95 + 0.10 * ruist, 1.0);
	zet(L_TUIG, buiten * 0.35 * std::max(s.droog ? 0.0 : bij_boot * glad_deel(9.0, 17.0, s.schijn), vol_van(s.masten.veel, 0.02) * glad_deel(9.0, 16.0, s.wind)), 0.9 + 0.2 * glad_deel(9.0, 20.0, s.schijn), 0.8);

	// het water langs je eigen boot: stil klotst het, met vaart ruist het
	const double v = std::fabs(s.vaart), nat = s.droog ? 0.0 : bij_boot;
	for (const Lus nr : {L_KABBEL, L_VAART, L_RITSEL, L_KLAPPER, L_SCHOOT}) {
		lussen[nr].plek = s.boot;
		lussen[nr].kant = std::clamp((meter(s.oor, s.boot) - 2.0) / 10.0, 0.0, 0.8);
	}
	for (const Lus nr : {L_RITSEL, L_KLAPPER}) lussen[nr].plek.y += 3.0;
	zet(L_KABBEL, nat * 0.9 * (1.0 - glad_deel(0.4, 1.8, v)) * (0.20 + 0.80 * glad_deel(0.0, 0.2, s.golf)), 1.0, 1.5);
	zet(L_VAART, nat * 0.55 * glad_deel(0.6, 4.5, v), std::clamp(0.88 + 0.05 * v, 0.88, 1.3), 2.0);
	// de zeilen: eerst rimpelt het voorlijk, dan staat alles te klapperen
	const double kil = std::max(s.killen_groot, 0.75 * s.killen_fok), waait = glad_deel(1.0, 11.0, s.schijn);
	zet(L_RITSEL, bij_boot * 0.7 * glad_deel(0.10, 0.45, kil) * (0.25 + 0.75 * waait), 0.92 + 0.16 * waait, 4.0);
	zet(L_KLAPPER, bij_boot * 0.95 * glad_deel(0.40, 0.90, kil) * waait, 0.85 + 0.3 * waait, 5.0);
	const double snel = eerste ? 0.0 : std::fabs(s.schoot - schoot_was) / dt;
	schoot_snel += (snel - schoot_snel) * std::min(1.0, dt * 8.0);
	schoot_was = s.schoot;
	zet(L_SCHOOT, s.zeilt ? bij_boot * 0.35 * glad_deel(0.08, 0.5, schoot_snel) : 0.0, 1.0, 10.0);
	zet(L_ZWEM, s.zwemt ? 0.5 * glad_deel(0.1, 1.0, s.loop) + 0.08 : 0.0, 1.0, 3.0);
	// een zeil of het zwaard gaat op of neer; wrikken en roeien
	for (const Lus nr : {L_HIJS, L_WRIK}) {
		lussen[nr].plek = s.boot;
		lussen[nr].kant = lussen[L_SCHOOT].kant;
	}
	zet(L_HIJS, eerste ? 0.0 : bij_boot * 0.5 * glad_deel(0.02, 0.25, s.hijst), 1.0, 8.0);
	zet(L_WRIK, nat * 0.8 * std::max(glad_deel(0.05, 0.6, s.wrikt), s.roeit), 0.95 + 0.1 * s.wrikt, s.roeit > 0.0 ? 6.0 : 2.5);      // bij roeien hoor je elke haal
	// de sluis; het water klinkt lager als het minder hard stroomt
	const auto deuren = [&](Lus nr, double hard, const Punt& plek, double toon, double per_s) {
		if (hard > 0.0) lussen[nr].plek = plek;
		lussen[nr].kant = std::clamp((meter(s.oor, lussen[nr].plek) - 3.0) / 10.0, 0.0, 0.8);
		zet(nr, buiten * hard, toon, per_s);
	};
	deuren(L_SLUIS_WATER, 0.7 * s.sluis.water, s.sluis.water_plek, 0.9 + 0.15 * s.sluis.water, 3.0);
	deuren(L_SLUIS_DEUR, s.sluis.deur, s.sluis.deur_plek, 1.0, 2.0);
	deuren(L_SLUIS_LEK, 0.35 * s.sluis.lek, s.sluis.lek_plek, 1.0, 1.5);
	// onder een brug: auto's boven je hoofd, en alles galmt
	lussen[L_BRUG].plek = s.brug_plek;
	lussen[L_BRUG].kant = 0.7 * (1.0 - s.brug);
	zet(L_BRUG, buiten * 0.5 * s.brug * (s.dag == 3 ? 0.5 : 1.0), 1.0, 1.5);
	// wat er om je heen vaart en speelt
	const auto daar = [&](Lus nr, double hard, const Punt& plek, double kant, double toon) {
		if (hard > 0.0) lussen[nr].plek = plek;
		lussen[nr].kant = kant;
		zet(nr, buiten * hard, toon, 2.0);
	};
	const double buitenspelen = s.dag >= 2 ? 0.0 : s.dag == 1 ? 0.5 : 1.0;      // 's avonds zijn ze naar huis
	daar(L_KINDEREN, 0.45 * buitenspelen * s.kinderen * (1.0 - 0.5 * ruist), s.kinderen_plek, 0.8, 1.0);
	daar(L_WEG, 0.6 * (s.dag == 3 ? 0.5 : 1.0) * s.weg * (1.0 - 0.4 * ruist), s.weg_plek, 0.8, 1.0);
	daar(L_ANDER_VAART, 0.7 * s.ander_vaart.hard, s.ander_vaart.plek, 1.0, 1.05);
	daar(L_ANDER_KLAPPER, 0.8 * s.ander_klapper.hard, s.ander_klapper.plek, 1.0, 0.95);
	const double bij_pan = s.frituur > 0.0 ? meter(s.oor, s.frituur_plek) : 1e9;
	daar(L_FRITUUR, 0.7 * s.frituur * (1.0 - glad_deel(12.0, 30.0, bij_pan)) * std::min(1.0, 2.0 * afstand_deel(bij_pan, 3.0)), s.frituur_plek, std::clamp((bij_pan - 0.5) / 4.0, 0.0, 0.9), 1.0);
	for (const KlankStand::Bami& k : s.bami) {
		const double hoor = std::min(1.0, 2.0 * afstand_deel(meter(s.oor, k.plek), 12.0));
		if (k.water) roep("plons", 3, K_EFFECT, 0.45 * hoor, k.plek);
		else roep("bami_klets", 3, K_EFFECT, 0.6 * hoor, k.plek);
	}
	hol += (s.hol - hol) * (eerste ? 1.0 : std::min(1.0, dt * 3.0));
	binnen = s.binnen;
	// boten van anderen, of je eigen motorboot terwijl jij op het dek loopt
	for (int k = 0; k < KLANKEN; k++) {
		const KlankStand::Motor& m = s.motor[k];
		const bool aan = m.toeren > 1.0;
		const MotorMix mix = motormix(m.toeren, m.gas, static_cast<Klank>(k));
		const double hoor = aan ? std::max(0.0, std::min(1.0, 2.0 * afstand_deel(m.ver, MOTOR_OOR[k]) - 0.08)) : 0.0;
		for (int h = 0; h < 2; h++) {
			const int nr = MOTOR_LUS[k][h];
			if (nr < 0) continue;
			LusKlank& l = lussen[nr];
			if (aan) l.plek = m.plek;
			l.kant = m.ver > 3.0 ? 1.0 : 0.0;      // half om half zou twee keer dezelfde motor zijn
			zet(static_cast<Lus>(nr), hoor * (h == 0 ? mix.laag : mix.hoog), aan ? (h == 0 ? mix.toon_laag : mix.toon_hoog) : l.toon, 4.0);
		}
	}
	motoren(s, dt);
	aan_boord(s, dt);
	eenmalig(s, dt);
	std::vector<VogelRoep> roepen;
	vogels.verder(s.oor, s.dag, s.stad, s.wind, waar, s.dieren, dt, roepen);
	for (const VogelRoep& v2 : roepen) eens.push_back({v2.soort->naam, v2.nr, K_NATUUR, std::min(v2.sterkte, VOGEL_MAX) * buiten, v2.toon, v2.plek});
	eerste = false;
}

/// Starten en afslaan: eerst de opname van de startmotor, en als de motor aanslaat komen de lussen erin.
void Klanken::motoren(const KlankStand& s, double dt) {
	start_t += dt;
	for (const KlankStand::Startsein& m : s.gestart) {
		const int k = static_cast<int>(m.klank);
		const double hoor = m.eigen ? 1.0 : std::min(1.0, 2.0 * afstand_deel(meter(s.oor, m.plek), MOTOR_OOR[k]));
		roep(m.aan ? START[k] : UIT[k], 1, K_MOTOR, 0.45 * hoor, m.plek);
		if (!m.eigen || !m.aan) continue;
		start_t = 0.0;
		start_van = START_VAN[k];
		start_tot = START_TOT[k];
	}
	start = glad_deel(start_van, std::max(start_tot, start_van + 0.1), start_t);
}

/// Vastmaken en losgooien, het anker, stootwillen, hozen en de sluisdeur die dichtslaat.
void Klanken::aan_boord(const KlankStand& s, double dt) {
	const double bij_boot = 2.0 * afstand_deel(meter(s.oor, s.boot), BOOT_OOR);
	rust_wil = std::max(0.0, rust_wil - dt);
	if (!eerste && !s.droog) {
		if (s.vast != was_vast) {
			if (s.vast == 3) {
				roep("plons", 3, K_EFFECT, 0.4 * bij_boot, s.boot);
				roep("anker", 1, K_EFFECT, 0.5 * bij_boot, s.boot);
			} else roep("touw", 3, K_EFFECT, 0.35 * bij_boot, s.boot);
		}
		// rubber tegen de kant: bij een klap, en zolang de boot vastligt op elke deining
		const double wrijft = s.klap > 0.05 ? 0.25 + 0.5 * glad_deel(0.1, 1.0, s.klap) : s.vast == 1 ? 0.10 + 0.25 * glad_deel(0.02, 0.15, s.golf) + 0.15 * glad_deel(4.0, 12.0, s.wind) : 0.0;
		if (s.stootwillen && wrijft > 0.0 && rust_wil <= 0.0) {
			roep("stootwil", 4, K_EFFECT, wrijft * bij_boot, s.boot);
			rust_wil = s.vast == 1 ? 2.5 + 6.0 * r() : 0.8;
		}
	}
	// de ankerketting ratelt zolang hij loopt; hoe sneller, hoe hoger
	const double bij_anker = std::min(1.0, 2.0 * afstand_deel(meter(s.oor, s.anker.plek), 16.0));
	const auto ratel = [&](Lus nr, double snel, double gewoon, double hard) {
		LusKlank& l = lussen[nr];
		if (snel > 0.0) l.plek = s.anker.plek;
		l.kant = std::clamp((meter(s.oor, l.plek) - 2.0) / 10.0, 0.0, 0.9);
		l.sterkte += ((snel > 0.02 ? hard * bij_anker : 0.0) - l.sterkte) * std::min(1.0, dt * 9.0);
		if (snel <= 0.0 && l.sterkte < 0.001) l.sterkte = 0.0;
		if (snel > 0.02) l.toon = std::clamp(0.92 + 0.12 * snel / gewoon, 0.9, 1.16);
	};
	ratel(L_ANKER_UIT, s.anker.uit, 0.8, 0.85);
	ratel(L_ANKER_OP, s.anker.op, 0.2, 0.75);
	if (s.anker.plons) roep("plons", 3, K_EFFECT, 0.8 * bij_anker, s.anker.plek);
	hoos = s.hoost && !s.droog ? hoos - dt : 0.6;
	if (hoos <= 0.0) {      // scheppen en over het boord gooien
		roep("hoos", 2, K_EFFECT, 0.6 * bij_boot, s.boot);
		hoos = 2.4 + 0.6 * r();
	}
	if (!eerste && s.sluis.deur <= 0.0 && deur > 0.05) roep("sluis_klap", 1, K_EFFECT, deur, lussen[L_SLUIS_DEUR].plek);
	deur = s.sluis.deur <= 0.0 ? 0.0 : std::max(s.sluis.deur, deur);      // hij draait steeds stiller uit, de klap niet
	was_vast = s.vast;
}

/// Plons, golfklap, gijp en krakende landvasten.
void Klanken::eenmalig(const KlankStand& s, double dt) {
	const double bij_boot = 2.0 * afstand_deel(meter(s.oor, s.boot), BOOT_OOR);
	rust_golf = std::max(0.0, rust_golf - dt);
	rust_giek = std::max(0.0, rust_giek - dt);
	if (!eerste) {
		if (s.zwemt && !zwom) roep("plons", 3, K_EFFECT, 0.8, {s.oor.x, 0.0, s.oor.z});
		if (s.vol && !was_vol) roep("plons", 3, K_EFFECT, 0.9 * bij_boot, s.boot);
		// de boeg slaat in een golf: de boot remt af naar beneden
		const double klap = (s.op - op_was) / std::max(dt, 1.0 / 120.0), v = std::fabs(s.vaart);
		if (rust_golf <= 0.0 && !s.droog && v > 1.2) {
			double hard = 0.7 * glad_deel(0.6, 2.0, klap) * glad_deel(1.0, 3.5, v);
			if (vliegt_was > 0.15 && s.vliegt <= 0.0) hard = std::max(hard, 0.4 + vliegt_was);      // de RIB landt
			if (hard > 0.04) {
				roep("golfklap", 4, K_NATUUR, hard * bij_boot, s.boot);
				rust_golf = 0.7 + 1.2 * r();
			}
		}
		// de giek komt over: zodra hij hard afremt, slaat het doek vol en trekt de schoot strak
		const double w = (s.giek - giek_was) / dt;
		if (s.zeilt && std::fabs(w) < 20.0) {
			if (std::fabs(w) > std::fabs(giek_top)) giek_top = w;
			else if (std::fabs(giek_top) > 0.7 && w * giek_top < 0.35 * giek_top * giek_top) {
				if (rust_giek <= 0.0) {
					const double hard = bij_boot * glad_deel(0.5, 3.0, std::fabs(giek_top)) * (0.3 + 0.7 * glad_deel(2.0, 9.0, s.schijn));
					roep("gijp_doek", 1, K_NATUUR, 0.8 * hard, {s.boot.x, s.boot.y + 3.0, s.boot.z});
					roep("giek", 1, K_EFFECT, 0.7 * hard, {s.boot.x, s.boot.y + 1.0, s.boot.z});
					rust_giek = 1.0;
				}
				giek_top = 0.0;
			} else giek_top *= std::exp(-dt * 1.5);
		} else giek_top = 0.0;
	}
	if (s.vast > 0 && !s.droog) {      // de landvasten rekken op de golven
		const double trekt = 0.3 * glad_deel(0.0, 0.15, s.golf) + 0.7 * glad_deel(3.0, 12.0, s.wind);
		kraak -= dt * (0.3 + trekt);
		if (kraak <= 0.0) {
			roep("touw", 3, K_EFFECT, bij_boot * (0.08 + 0.30 * trekt), s.boot);
			kraak = 5.0 + 9.0 * r();
		}
	}
	zwom = s.zwemt;
	was_vol = s.vol;
	giek_was = s.giek;
	op_was = s.op;
	vliegt_was = s.vliegt;
}

}  // namespace vletspel
