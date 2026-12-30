// Welke knop van de controller wat doet: zeilen, lopen en motorboten (scripts/input/pad_controller.gd en pad.gd).
#include "pad.h"
#include "voorkeuren.h"

#include <algorithm>
#include <cmath>

namespace vletspel {

namespace {
constexpr double WIEL_NA = 0.2;            // s: L3 korter indrukken is een tik (vanzelf uitzitten), langer is het actiewiel
constexpr double SCHIP_EXPO = 1.5;         // op de Avontuur zegt de stick hoe snel het roer draait: halverwege ruim een kwart
constexpr double WIJS_RAND = 0.45;         // zo ver moet de stick uit het midden om iets aan te wijzen
constexpr double STUUR_EXPO = 4.5;        // hoe krom het sturen is; in Godot 3, maar Victor vond dat het roer dan te snel omsloeg
constexpr double TAU = 6.283185307179586;

/// Sturen: rond het midden fijn (halverwege 8% roer, op driekwart 33%), vol roer pas helemaal opzij.
double stuurkromme(double x, double krom = STUUR_EXPO) {
	const double a = std::fabs(x);
	if (a <= 0.12) return 0.0;
	const double r = std::fmin((a - 0.12) / 0.83, 1.0);
	return std::copysign((std::exp(krom * r) - 1.0) / (std::exp(krom) - 1.0), x);
}

double trigger(double v) { return v < 0.06 ? 0.0 : std::fmin((v - 0.06) / 0.90, 1.0); }

/// Stick met het dode midden eraf en een zachte kromme.
void stick(double& x, double& y) {
	const double l = std::hypot(x, y);
	if (l <= 0.18) {
		x = y = 0.0;
		return;
	}
	const double maal = std::pow(std::fmin((l - 0.18) / 0.77, 1.0), 1.35) / l;
	x *= maal;
	y *= maal;
}
}  // namespace

double pad_zoom(double afstand) {
	for (const double z : {7.0, 12.0, 20.0, 32.0}) if (z > afstand + 0.5) return z;
	return 7.0;
}

void Pad::los(const PadStand& nu) {
	std::copy(std::begin(nu.knop), std::end(nu.knop), std::begin(was));      // wat nog ingedrukt is, telt straks niet als een tik
	open = kaart = l3 = rennen = muis = toets = false;
	toets_was = true;
	l3_t = hoorn_t = 0.0;
}

void Pad::volg(double dt, const PadStand& nu, const Meters& m, const std::string& camera, Invoer& in, PadUit& uit) {
	tril(m, uit);
	if (kaart) {      // de knoppenkaart ligt over het spel: elke knop doet hem weg
		for (int k = 0; k < PAD_KNOPPEN; k++) if (tik(nu, static_cast<PadKnop>(k))) kaart = false;
		std::copy(std::begin(nu.knop), std::end(nu.knop), std::begin(was));
		return;
	}
	if (m.klus) {
		open = l3 = rennen = false;
		klussen(dt, nu, in, uit);
		std::copy(std::begin(nu.knop), std::end(nu.knop), std::begin(was));
		return;
	}
	const bool motor = !m.motorboot.empty(), loopt = m.te_voet;
	const bool dicht = open && (tik(nu, PAD_MENU) || tik(nu, PAD_VIEW) || tik(nu, PAD_B));
	wiel(dt, nu, m, camera, in, uit, dicht);
	if (dicht) was[PAD_B] = nu.knop[PAD_B];      // die B deed net het wiel dicht en is niet ook voor de boot
	if (loopt) lopen(nu, m, in);
	else if (motor) motorboot(nu, m, in, uit);
	else varen(nu, m, in, uit);
	if (!open) {
		uit.kijk_x = nu.rx;
		uit.kijk_y = nu.ry;
		stick(uit.kijk_x, uit.kijk_y);
		if (tik(nu, PAD_Y)) uit.camera = true;
		if (tik(nu, PAD_R3)) uit.zoom = true;
		if (tik(nu, PAD_MENU)) uit.menu = true;
		if (tik(nu, PAD_VIEW)) {
			kaart = true;
			rennen = false;
		}
	}
	hoorn_t = std::fmax(0.0, hoorn_t - dt);
	if (hoorn_t > 0.0) uit.hoorn = true;
	std::copy(std::begin(nu.knop), std::end(nu.knop), std::begin(was));
}

/// L3: een tik is vanzelf uitzitten of te voet rennen, vasthouden opent het wiel en loslaten doet wat je aanwijst.
void Pad::wiel(double dt, const PadStand& nu, const Meters& m, const std::string& camera, Invoer& in, PadUit& uit, bool tik_dicht) {
	if (tik_dicht) open = l3 = muis = toets = false;
	if (tik(nu, PAD_L3)) {
		l3 = true;
		l3_t = 0.0;
	}
	if (l3) l3_t += dt;
	if (open || (l3 && l3_t > WIEL_NA)) {
		if (!open) {
			blad_nr = 0;
			keuze = -1;
			wiel_x = -1.0;
		}
		open = true;
		lijst = wiel_bladen(m, camera);
		const int bladen = static_cast<int>(lijst.size()), was_blad = blad_nr;
		if (tik(nu, PAD_RECHTS) || tik(nu, PAD_RB)) blad_nr++;
		if (tik(nu, PAD_LINKS) || tik(nu, PAD_LB)) blad_nr--;
		if (blad_nr != was_blad) keuze = -1;
		blad_nr = ((blad_nr % bladen) + bladen) % bladen;
		const int n = static_cast<int>(lijst[static_cast<size_t>(blad_nr)].knoppen.size());
		if (keuze >= n) keuze = -1;
		// terug in het midden blijft je laatste keuze staan
		if (std::hypot(nu.rx, nu.ry) >= WIJS_RAND) keuze = (static_cast<int>(std::lround(std::atan2(nu.rx, nu.ry) / (TAU / n))) % n + n) % n;
		if (tik(nu, PAD_A)) {
			doe(in, uit);
			if (keuze >= 0 && !lijst[static_cast<size_t>(blad_nr)].knoppen[static_cast<size_t>(keuze)].trek) keuze = -1;      // anders doet loslaten het nog een keer
		}
	}
	if (!l3 || nu.knop[PAD_L3]) return;
	l3 = false;
	if (open) doe(in, uit);
	else if (m.te_voet) rennen = !rennen;
	else if (m.motorboot.empty()) in.vanzelf_uitzitten = true;
	open = false;
}

void Pad::doe(Invoer& in, PadUit& uit) {
	if (keuze < 0) return;
	const WielKnop& k = lijst[static_cast<size_t>(blad_nr)].knoppen[static_cast<size_t>(keuze)];
	if (k.icoon == "hoorn") hoorn_t = 1.2;
	else if (k.doe) k.doe(in, uit);
}

/// Staat het wiel op een trimknop, dan zijn de triggers daarvoor; anders blijven ze voor de schoten of het gas.
static bool trimt(const std::vector<WielBlad>& lijst, bool open, int blad, int keuze, double hoeveel, Invoer& in) {
	if (!open || keuze < 0) return false;
	const WielKnop& k = lijst[static_cast<size_t>(blad)].knoppen[static_cast<size_t>(keuze)];
	if (!k.trek) return false;
	if (hoeveel != 0.0) k.trek(in, hoeveel);
	return true;
}

void Pad::varen(const PadStand& nu, const Meters& m, Invoer& in, PadUit& uit) {
	in.stick = stuurkromme(nu.lx);
	const double gas = trigger(nu.rt), rem = trigger(nu.lt);
	if (!trimt(lijst, open, blad_nr, keuze, gas - rem, in)) {
		in.groot_trigger = gas;
		in.fok_trigger = rem;
	}
	if (open) return;      // de andere knoppen zijn nu voor het wiel
	if (nu.knop[PAD_RB]) in.grootschoot += 1.0;
	if (nu.knop[PAD_LB]) in.fokkenschoot += 1.0;
	in.bemanning_voor += (nu.knop[PAD_OP] ? 1.0 : 0.0) - (nu.knop[PAD_NEER] ? 1.0 : 0.0);
	in.uitzitten += (nu.knop[PAD_RECHTS] ? 1.0 : 0.0) - (nu.knop[PAD_LINKS] ? 1.0 : 0.0);
	if (tik(nu, PAD_A)) in.fok_over = true;
	if (tik(nu, PAD_B)) in.zwaard = true;
	if (!tik(nu, PAD_X)) return;
	// één knop voor de kant: eerst vast, dan uitstappen; aan een paal kun je niet uitstappen en gooit hij weer los
	if (m.in_race) return;      // in een wedstrijd kun je niet terug naar het begin
	if (m.vol || m.in_les) in.opnieuw = true;
	else if (m.vast != 0 ? !m.kan_uit : (m.kan_vast != 0 || !m.kan_langs.empty())) in.vastmaken = true;
	else in.in_uit = true;
}

void Pad::motorboot(const PadStand& nu, const Meters& m, Invoer& in, PadUit& uit) {
	in.stick = stuurkromme(nu.lx, m.op_schip ? SCHIP_EXPO : STUUR_EXPO);
	in.gas += trigger(nu.rt) - trigger(nu.lt);
	if (open) return;
	const bool hendel = m.motor_soort != "rib";      // daar blijft het gas staan, en is LB neutraal
	in.motortrim += (nu.knop[PAD_RB] && !hendel ? 1.0 : 0.0) - (nu.knop[PAD_LB] ? 1.0 : 0.0);
	in.afduwen = in.afduwen || nu.knop[PAD_NEER];
	if (tik(nu, PAD_B)) in.vastmaken = true;      // de sleeplijn
	in.vast_houd = in.vast_houd || nu.knop[PAD_B];
	if (nu.knop[PAD_A]) uit.hoorn = true;
	if (tik(nu, PAD_X)) in.in_uit = true;
}

void Pad::lopen(const PadStand& nu, const Meters& m, Invoer& in) {
	double x = nu.lx, y = nu.ly;
	stick(x, y);
	in.lopen.vooruit += y;
	in.lopen.opzij += x;
	if (std::hypot(x, y) < 0.1) rennen = false;
	in.lopen.rennen = in.lopen.rennen || rennen || (nu.knop[PAD_B] && !open);
	in.lopen.bukken = in.lopen.bukken || nu.lt > 0.35;
	if (open) return;      // de andere knoppen zijn nu voor het wiel; doorlopen kan gewoon
	in.lopen.springen = in.lopen.springen || tik(nu, PAD_A);
	if (tik(nu, PAD_LB)) in.vastmaken = true;      // een landvast bij een bolder
	in.vast_houd = in.vast_houd || nu.knop[PAD_LB];
	if (tik(nu, PAD_RB)) in.gebruiken = true;      // een deur, het touw, de botenkar of de frituurpan
	in.gebruiken_houd = in.gebruiken_houd || nu.knop[PAD_RB];
	if (tik(nu, PAD_X)) in.in_uit = true;
	if (m.lijn_m > 0.0) in.strak += (nu.knop[PAD_OP] ? 1.0 : 0.0) - (nu.knop[PAD_NEER] ? 1.0 : 0.0);      // je staat op het dek bij een lijn
	else if (tik(nu, PAD_OP)) in.roepen = true;
	if (tik(nu, PAD_RECHTS)) in.kies = 1;
	if (tik(nu, PAD_LINKS)) in.kies = -1;
}

/// Een klap tegen de kant, of een motorboot die weer op het water neerkomt.
/// In de botenloods, in first person; de knoppen staan onder in beeld (klus_hud.cpp).
void Pad::klussen(double dt, const PadStand& nu, Invoer& in, PadUit& uit) {
	double x = nu.lx, y = nu.ly, rx = nu.rx, ry = nu.ry;
	stick(x, y);
	stick(rx, ry);
	in.lopen.vooruit += y;
	in.lopen.opzij += x;
	in.lopen.bukken = in.lopen.bukken || nu.lt > 0.35;
	in.kijk_x += rx * 2.4 * dt;
	in.kijk_y -= ry * 1.8 * dt;
	in.klus_werk = in.klus_werk || nu.rt > 0.35;
	if (tik(nu, PAD_RB)) in.gebruiken = true;
	if (tik(nu, PAD_OP)) in.klus_volgende = -1;
	if (tik(nu, PAD_NEER)) in.klus_volgende = 1;
	if (tik(nu, PAD_Y)) in.klus_draai = true;
	if (tik(nu, PAD_X)) in.klus_hulp = true;
	if (tik(nu, PAD_LINKS)) in.klus_radio = 1;
	if (tik(nu, PAD_RECHTS)) in.klus_radio = 2;
	if (tik(nu, PAD_B)) in.in_uit = true;
	if (tik(nu, PAD_MENU)) uit.menu = true;
}

void Pad::tril(const Meters& m, PadUit& uit) {
	const bool motor = !m.motorboot.empty();
	if (wil_aan(TRILLEN) && motor && vloog > 0.15 && m.vliegt_s == 0.0) {
		uit.tril_zwak = 0.5;
		uit.tril_sterk = 0.9;
		uit.tril_s = 0.22;
	} else if (wil_aan(TRILLEN) && m.klap_ms > 0.0) {
		uit.tril_zwak = motor ? 0.5 : std::fmin(1.0, m.klap_ms * 0.4);
		uit.tril_sterk = motor ? 0.8 : std::fmin(1.0, m.klap_ms * 0.7);
		uit.tril_s = motor ? 0.3 : 0.25;
	}
	vloog = motor ? m.vliegt_s : 0.0;
}

}  // namespace vletspel
