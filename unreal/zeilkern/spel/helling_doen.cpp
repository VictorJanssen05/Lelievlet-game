// Wat de speler bij de helling en in de loods doet: het touw pakken, trekken, roepen, de kar duwen, parkeren en ophalen, en de regels die erbij in beeld staan.
#include "helling.h"
#include "loods.h"
#include "samen.h"
#include "toetsen.h"

namespace vletspel {

using namespace helling;

namespace {
constexpr double TOUW_R = 1.6, KAR_R = 2.6, BOOT_R = 1.9, DEUR_R = 1.6;      // m, zo dichtbij moet je staan
constexpr double ROEP_WACHT = 3.0;                                           // s
const helling::Lijn DEUR = {LOODS_A1, DEUR_D0, LOODS_A1, DEUR_D1, 0.0};
}

/// Waar je nu het dichtst bij staat.
VletSpel::Binnen::Helling::Doen VletSpel::Binnen::Helling::wat_kan() const {
	if (!er || !b.te_voet || bezig() || b.loper.zwemt || b.bezig()) return NIETS;
	const Plek p = mijn_plek();
	if (erf.schuift() || afstand(p, {SLIP_A, D_BOVEN}) > 40.0) return NIETS;
	Doen beste = NIETS;
	double ver = 1e9;
	const auto kies = [&](Doen wat, double af) {
		if (af >= ver) return;
		ver = af;
		beste = wat;
	};
	if (!erf.vrij && !ander.vrij) {
		const double af = afstand(p, {SLIP_A + NAAST * 0.5, std::fmax(kar.d - TOUW_LANG - 1.5, std::fmin(p.d, std::fmin(kar.d - 3.2, GEUL_D0)))});
		if (af < TOUW_R) kies(PAK_TOUW, af);
	}
	// een van deze drie: eerst de kar, dan de boot op zijn plek, dan de deuren
	if (kar.vast && (erf.vrij || kar.d == D_BOVEN)) {
		const double af = tot_lijn(p, kiellijn(erf.vrij ? erf.kar : Stand{SLIP_A, kar.d, 0.0}, boot()));
		if (af < KAR_R) return af - 1.0 < ver ? PAK_KAR : beste;
	}
	if (haal_plek() >= 0) return HAAL;
	const double af = tot_lijn(p, DEUR);
	if (af < DEUR_R) kies(DEUREN, af);
	return beste;
}

int VletSpel::Binnen::Helling::haal_plek() const {
	const Plek p = mijn_plek();
	if (p.a < LOODS_A0 || p.a > LOODS_A1 || p.d < LOODS_D0 || p.d > LOODS_D1) return -1;
	const int tweede = b.samen->doet_mee() ? -1 : b.loods->tweede.plek;
	const double mijn = erf.plek < 0 ? 1e9 : tot_lijn(p, kiellijn(LOODS_PLEK[erf.plek], boot()));
	const double andere = tweede < 0 ? 1e9 : tot_lijn(p, kiellijn(LOODS_PLEK[tweede], b.loods->maat()));
	return std::fmin(mijn, andere) > BOOT_R ? -1 : mijn < andere ? erf.plek : tweede;
}

bool VletSpel::Binnen::Helling::gebruik() {
	switch (wat_kan()) {
	case PAK_TOUW: pak_touw(); return true;
	case PAK_KAR: pak_kar(); return true;
	case HAAL: haal(); return true;
	case DEUREN:
		t.deur_open = !t.deur_open;
		return true;
	default: return false;
	}
}

void VletSpel::Binnen::Helling::kijk(double richting, double hoogte, double ver) {
	beeld.kijk++;
	beeld.kijk_richting = richting;
	beeld.kijk_hoogte = hoogte;
	beeld.kijk_afstand = ver;
}

void VletSpel::Binnen::Helling::pak_touw() {
	if (ander.er) return zeg(ander.naam + " is bezig met de botenkar");
	kar.trekt = true;
	if (kar.vast) b.invoer["main_hoist"] = b.invoer["jib_hoist"] = 0.0;
	kijk(std::atan2(-t.uit[1], t.uit[0]) - GD_PI * 0.6, 0.3, 8.0);      // van opzij, aan de kant van de haag: daar staan geen bomen voor
	zeg(kar.vast ? "Houd de helling vrij" : "De kar is leeg");
}

void VletSpel::Binnen::Helling::pak_kar() {
	if (!erf.vrij) {
		erf.vrij = true;
		erf.kar = {SLIP_A, kar.d, 0.0};
		erf.v = 0.0;
		nu.los = vorig.los = erf.kar;
		zeg("Mast en roer eraf, dan past hij door de deur");
	}
	erf.duwt = true;
	const Plek f = voorkant(erf.kar.hoek);
	kijk(GD_PI * 1.5 - t.koers(f.a, f.d), 0.45, 9.0);
}

/// Een boot uit de loods op de kar zetten; die halen ze van de helling. Is het niet de jouwe, dan ruil je van boot.
void VletSpel::Binnen::Helling::haal() {
	const int plek = haal_plek();
	if (ander.er) return zeg(ander.naam + " is bezig met de botenkar");
	if (const Buur* q = buur(PLEKKEN - 1); q && plek < PLEKKEN - 1) return zeg("De boot van " + q->naam + " staat ervoor");
	if (erf.vrij || (kar.vast && erf.plek < 0)) {
		zeg("De kar is bezet: er staat al een boot op");
		return;
	}
	if (plek != erf.plek && erf.plek < 0 && b.vast != 1 && b.vast != 2) {
		zeg("Maak eerst je eigen boot vast");
		return;
	}
	if (kar.trekt || kar.d < D_ONDER) {
		zeg("Laat de kar eerst zakken");
		return;
	}
	const bool achter = plek == erf.plek ? kar.boeg_land : b.loods->tweede.boeg_achter;
	if (plek != erf.plek) {
		b.loods->wissel();
		zeg("Je gaat nu varen met de " + b.loods->naam(b.boot_nr));
	}
	op_de_kar(plek, achter);
	t.deur_open = true;
	double hoek = 0.0;
	erf.eindplek(hoek);
	const Plek f = voorkant(hoek);
	kijk(GD_PI * 1.5 - t.koers(f.a, f.d), 0.45, 9.0);
}

void VletSpel::Binnen::Helling::op_de_kar(int plek, bool boeg_achter) {
	kar.vast = true;
	kar.boeg_land = boeg_achter;
	uit_loods = plek;
	erf.haal(plek);
	nu.los = vorig.los = erf.kar;
	zet_droog(true);
	zet_boot(1.0);
	b.op_nieuwe_plek();
	b.vast = 1;
}

void VletSpel::Binnen::Helling::roep() {
	if (roep_t > 0.0) return;
	roep_t = ROEP_WACHT;
	const int waren = hulp.bezig() + hulp.onderweg();
	const int n = hulp.roep(plaats(0), [this](int i) { return plaats(i); }, erf.duwt ? DUWERS : 99);
	if (n == 0) zeg(waren > 0 ? "Er is niemand meer in de buurt die je hoort" : "Niemand hoort je");
	else zeg(std::to_string(n) + (n == 1 ? " scout komt je helpen!" : " scouts komen je helpen!"));
}

void VletSpel::Binnen::Helling::laat_los(bool juich) {
	const bool duwde = erf.duwt;
	if (!bezig()) return;
	kar.trekt = erf.duwt = false;
	kar.v = erf.v = 0.0;
	werk_los();
	hulp.naar_huis(juich);
	if (!duwde) return;
	const Plek p = mijn_plek();      // niet in een muur of hek blijven staan
	for (const double r : {0.0, 0.6, 1.2, 1.8, 2.4, 3.0}) {
		for (int k = 0; k < 12; k++) {
			const Plek q{p.a + std::cos(GD_TAU * k / 12.0) * r, p.d + std::sin(GD_TAU * k / 12.0) * r};
			if (t.geblokt(q, 0.35) || !t.vloer(q) || (erf.plek >= 0 && q.a > LOODS_A1)) continue;      // en niet door de muur van de loods
			t.naar_kaart(q, b.loper.x, b.loper.z);
			return;
		}
	}
}

bool VletSpel::Binnen::Helling::enter() {
	if (!bezig()) return false;
	if (!erf.schuift()) laat_los();
	return true;
}

/// Een beeld met het touw of de kar vast.
void VletSpel::Binnen::Helling::bedien(const Invoer& in) {
	wil_rij = clampf(in.lopen.vooruit, -1.0, 1.0);
	wil_stuur = clampf(-in.lopen.opzij, -1.0, 1.0);
	if (erf.schuift()) return;
	if (in.lopen.springen) roep();
	if (!in.gebruiken) return;
	if (erf.duwt && erf.in_loods()) {
		const int plek = b.loods->vrije_plek();
		if (plek < 0) return zeg("De loods is vol");
		erf.parkeer(plek);
		Erf daar;      // wie straks tussen de boot en de muur zou staan, laat vast los
		daar.kar = LOODS_PLEK[plek];
		hulp.naar_huis(false, [&](int i) { return t.geblokt(daar.duwplek(i), 0.3); });
	} else if (erf.duwt && erf.bij_rails()) erf.op_rails();
	else laat_los();
}

/// De regels boven in beeld.
void VletSpel::Binnen::Helling::tips() {
	std::string& tip = b.meters.tip;
	std::vector<KnopTip>& k = b.meters.knoppen;
	if (kar.trekt) {
		const int n = 1 + hulp.bezig(), komt = hulp.onderweg();
		tip = (n == 1 ? std::string("Je trekt alleen") : "Jullie trekken met z'n " + std::to_string(n)) + (komt > 0 ? " (" + std::to_string(komt) + " onderweg)" : "");
		k = {{"trekken", LOOP_VOOR, "stick omhoog"}, {"laten zakken", LOOP_ACHTER, "omlaag"}, {"om hulp roepen", SPRINGEN, "A"}, {"loslaten", GEBRUIKEN, "RB"}};
		return;
	}
	if (erf.duwt) {
		if (erf.schuift()) {
			tip = "Even schuiven...";
			return;
		}
		k = {{"rijden", LOOP_VOOR, "stick"}, {"draaien", LOOP_LINKS, "stick opzij"}};
		if (erf.in_loods() && b.loods->vrije_plek() >= 0) k.push_back({"parkeren op plek " + std::to_string(b.loods->vrije_plek() + 1), GEBRUIKEN, "RB"});
		else if (erf.bij_rails()) k.push_back({"op de rails zetten", GEBRUIKEN, "RB"});
		else k.push_back({"loslaten", GEBRUIKEN, "RB"});
		k.push_back({"om hulp roepen", SPRINGEN, "A"});
		if (const Buur* q = buur(PLEKKEN - 1)) tip = "De boot van " + q->naam + " staat vooraan in de loods";
		return;
	}
	switch (wat_kan()) {
	case PAK_TOUW: k = {{"Touw van de kar pakken", GEBRUIKEN, "RB"}}; break;
	case PAK_KAR: k = {{"De kar duwen", GEBRUIKEN, "RB"}}; break;
	case HAAL: k = {{"De " + b.loods->naam(haal_plek() == erf.plek ? b.boot_nr : b.loods->tweede.nr) + " op de kar zetten", GEBRUIKEN, "RB"}}; break;
	case DEUREN: k = {{t.deur_open ? "Schuifdeuren sluiten" : "Schuifdeuren openen", GEBRUIKEN, "RB"}}; break;
	default: break;
	}
	// aan boord, voor de helling
	const Plek p = boot_plek();
	if (b.te_voet || b.aan_stuur >= 0 || b.bezig()) return;
	if (kar.vast) tip = "Je ligt boven de kar. Stap uit en pak op de kant het touw";
	else if (!mag_vast || std::fabs(p.a - SLIP_A) > 4.5 || p.d > 16.0 || p.d < -8.5) return;
	else if (ander.er) tip = "Helling: " + ander.naam + " is bezig met de botenkar";
	else if (kar.d < D_ONDER - 0.01) tip = "Helling: de kar staat nog op de kant. Laat hem eerst zakken";
	else if (b.vlet.board > 0.3 || getal(b.invoer["board"]) > 0.5) tip = "Helling: haal eerst je zwaard op";
	else tip = "Helling: vaar rustig en recht tussen de gele paaltjes van de kar";
}

}  // namespace vletspel
