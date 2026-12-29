// De leiding helpt met klussen: heb je zelf één lakplek of één deuk gerepareerd, dan doen zij door de week de rest van die soort. Voor jou duurt
// dat een paar tellen: het beeld gaat op zwart, de dagen gaan voorbij, en het is af.
#include <cmath>

#include "helling.h"
#include "klus.h"
#include "loods.h"

namespace vletspel {

using namespace eigen;

namespace {
constexpr double WEEK_T = 4.2, DICHT_T = 0.5, OPEN_T = 0.6;      // s: samen, donker worden, en weer licht worden
constexpr const char* DAG[] = {"Maandag", "Dinsdag", "Woensdag", "Donderdag", "Vrijdag"};

std::string zoveel(int soort, int n) { return std::to_string(n) + (soort == KlusHulp::DEUKEN ? n == 1 ? " deuk" : " deuken" : n == 1 ? " lakplek" : " lakplekken"); }
}

int VletSpel::Binnen::Klus::te_doen(int soort) {
	const BootSchade* s = schade();
	return !s ? 0 : soort == KlusHulp::DEUKEN ? static_cast<int>(staat().deuken.size()) : s->open_plekken();
}

/// Je eigen vlet, de reservevlet, de giek en de riem houden elk bij wat je er zelf aan deed.
bool* VletSpel::Binnen::Klus::zelf_gedaan() { return hulp.zelf[is_hout() ? 2 + waar - EERSTE_HOUT : aan_eigen() ? 0 : 1]; }

/// Je hebt er zelf een af. Was dat de laatste, dan begin je bij nieuwe schade weer met één.
void VletSpel::Binnen::Klus::zelf_klaar(int soort) {
	zelf_gedaan()[soort] = te_doen(soort) > 0;
	hulp.laatst = soort;
}

/// Welke soort de leiding nu van je kan overnemen, of -1. Waar je net aan werkte gaat voor.
int VletSpel::Binnen::Klus::aanbod() {
	if (hulp.t > 0.0 || waar == GEEN || !mag().empty()) return -1;
	for (const int soort : {hulp.laatst, 1 - hulp.laatst}) if (zelf_gedaan()[soort] && te_doen(soort) > 0) return soort;
	return -1;
}

std::string VletSpel::Binnen::Klus::aanbod_tekst() {
	const int soort = aanbod();
	return soort < 0 ? "" : "Leiding inschakelen voor " + zoveel(soort, te_doen(soort));
}

std::string VletSpel::Binnen::Klus::over_tekst() {
	const int plekken = te_doen(KlusHulp::LAKWERK), deuken = te_doen(KlusHulp::DEUKEN);
	if (plekken + deuken == 0) return "";
	std::string uit = wie() + ": nog " + (plekken > 0 ? zoveel(KlusHulp::LAKWERK, plekken) : "") + (plekken > 0 && deuken > 0 ? " en " : "") + (deuken > 0 ? zoveel(KlusHulp::DEUKEN, deuken) : "") + " te repareren";
	const bool *zelf = zelf_gedaan(), lak = plekken > 1 && !zelf[KlusHulp::LAKWERK], deuk = deuken > 1 && !zelf[KlusHulp::DEUKEN];
	if (lak || deuk) uit += std::string(". Doe zelf één ") + (lak && deuk ? "lakplek of deuk" : lak ? "lakplek" : "deuk") + ", dan kan de leiding de rest doen";
	return uit;
}

void VletSpel::Binnen::Klus::roep_leiding() {
	const int soort = aanbod();
	if (soort < 0) return;
	hulp.soort = soort;
	hulp.t = WEEK_T;
	hulp.klaar = false;
}

/// Alles van die soort is gerepareerd, en de verf is droog.
void VletSpel::Binnen::Klus::leiding_doet() {
	if (hulp.t <= 0.0 || hulp.klaar) return;
	hulp.klaar = true;
	BootSchade* s = schade();
	if (!s) return;
	const int n = te_doen(hulp.soort), af = s->leiding(staat(), hulp.soort == KlusHulp::DEUKEN);
	raak = {};      // die plek is er niet meer
	gaaf = {};
	zelf_gedaan()[hulp.soort] = false;
	if (aan_eigen()) {
		b.eigen->p.vlet.reparaties += af;
		b.eigen->schade_veranderd();
		b.eigen->neem_over();
	} else b.eigen->veranderd();
	hulp.gedaan = "De leiding heeft " + zoveel(hulp.soort, n) + " gedaan. " + (te_doen(0) + te_doen(1) == 0 ? wie() + " is weer als nieuw!" : "De rest is nog voor jou.");
}

void VletSpel::Binnen::Klus::week_verder(double dt) {
	if (hulp.t <= 0.0) return;
	hulp.t -= dt;
	if (hulp.t < WEEK_T - DICHT_T - 0.1) leiding_doet();
	donker = maxf(donker, minf((WEEK_T - hulp.t) / DICHT_T, hulp.t / OPEN_T));
	if (hulp.t > 0.0) return;
	ting(true);
	tip(hulp.gedaan, 4.0);
}

void VletSpel::Binnen::Klus::week_stand(KlusStand& s) {
	if (hulp.t <= 0.0) return;
	s.week = "Door de week werkt de leiding verder aan " + (is_hout() ? "de " + naam() : naam());
	s.dag = DAG[static_cast<int>(clampf((WEEK_T - hulp.t) / WEEK_T * 5.0, 0.0, 4.0))];
}

}  // namespace vletspel
