// Wat de knoppen van Mijn Vlet doen, en het intypen van naam en nummer.
#include "vlet_scherm.h"

namespace vletspel {

namespace {
constexpr double WACHT = 0.35;      // s na de laatste toets
}

void VletScherm::open() {
	melding.clear();
	const eigen::EigenVlet& v = spel.p.vlet;
	naar(!v.er ? ONTVANGST : eigen::naam_goed(v, spel.filter()) ? PASPOORT : WIJZIGEN);
}

void VletScherm::naar(Wat w) {
	wat = w;
	veld = GEEN;
	t = 0.0;
	wacht = -1.0;
	kijk = EigenBeeld::BOOT;
	knoppen.nieuw(w == PASPOORT ? VERANDER : NAAMVELD);
	if (w == ONTVANGST) formulier(spel.voorstel());
	if (w == WIJZIGEN) formulier(spel.p.vlet);
}

void VletScherm::formulier(const eigen::EigenVlet& v) {
	const bool mag = eigen::naam_goed(v, spel.filter());
	naam = Tikveld();
	naam.lang = eigen::NAAM_LANG;
	naam.tekst = goede_naam = mag ? v.naam : "";
	nummer = Tikveld();
	nummer.lang = 4;
	nummer.alleen_cijfers = true;
	nummer.tekst = v.nummer;
	beslag = v.beslag;
	fout_nummer.clear();
	fout_naam = wat == WIJZIGEN && !mag ? eigen::bootnaam_oordeel(spel.filter(), v.naam) : "";
}

EigenBeeld VletScherm::uiterlijk() const {
	const eigen::EigenVlet& v = spel.p.vlet;
	EigenBeeld b;
	b.kijk = kijk;
	if (wat == ONTVANGST || wat == WIJZIGEN) {
		b.er = true;
		b.plek = wat == WIJZIGEN ? v.plek : spel.voorstel().plek;
		b.naam = goede_naam;
		b.nummer = nummer.tekst;
		b.beslag = eigen::KLEUREN[beslag].rgb;
	} else if (v.er) {
		b.er = true;
		b.plek = v.plek;
		b.naam = eigen::toon_naam(v, spel.filter());
		b.nummer = v.nummer;
		b.beslag = eigen::KLEUREN[v.beslag].rgb;
	}
	return b;
}

const std::vector<MeterDing>& VletScherm::beeld(double, double dt, const SchermInvoer& in) {
	t += dt;
	if (wacht >= 0.0 && (wacht -= dt) < 0.0) keur_naam();
	const auto alles = [&] {
		doek.uit.clear();
		knoppen.begin();
		if (wat != DICHT) teken();
	};
	alles();
	if (veld != GEEN && !in.klik) typ(in);
	else {
		if (veld != GEEN) klaar_met_typen();
		const int id = knoppen.verwerk(in);
		if (id >= 0) doe(id);
		else if (in.terug) doe(TERUG);
	}
	alles();
	return doek.uit;
}

void VletScherm::typ(const SchermInvoer& in) {
	if (veld == NAAM) {
		if (naam.typ(in)) {
			fout_naam.clear();
			wacht = WACHT;
		}
	} else if (nummer.typ(in) || nummer.geweigerd) fout_nummer = nummer.geweigerd ? "Alleen cijfers, hoogstens vier." : "";
	if (!in.ok && !in.terug) return;
	const bool door = in.ok && veld == NAAM;
	klaar_met_typen();
	if (door && fout_naam.empty()) begin_typen(NUMMER);      // Enter gaat naar het volgende vak
}

void VletScherm::begin_typen(Veld v) {
	veld = v;
	t = 0.0;
	kijk = v == NAAM ? EigenBeeld::NAAM : EigenBeeld::NUMMER;
	knoppen.gekozen = v == NAAM ? NAAMVELD : NUMMERVELD;
}

void VletScherm::klaar_met_typen() {
	if (veld == NAAM) {
		naam.tekst = eigen::nette_bootnaam(naam.tekst);
		if (!naam.tekst.empty()) keur_naam();
	}
	nummer.geweigerd = false;
	veld = GEEN;
}

bool VletScherm::keur_naam() {
	wacht = -1.0;
	fout_naam = eigen::bootnaam_oordeel(spel.filter(), naam.tekst);
	goede_naam = fout_naam.empty() ? eigen::nette_bootnaam(naam.tekst) : "";
	return fout_naam.empty();
}

/// Zo niet, dan staat erbij wat er mist.
bool VletScherm::klopt() {
	const bool a = keur_naam(), b = eigen::nummer_mag(nummer.tekst);
	fout_nummer = b ? "" : "Kies een zeilnummer van 1 tot 4 cijfers.";
	if (!a) knoppen.gekozen = NAAMVELD;
	else if (!b) knoppen.gekozen = NUMMERVELD;
	return a && b;
}

void VletScherm::doe(int id) {
	if (id >= KLEUR) {
		beslag = id - KLEUR;
		kijk = EigenBeeld::BESLAG;
		return;
	}
	melding.clear();
	switch (id) {
		case NAAMVELD: begin_typen(NAAM); break;
		case NUMMERVELD: begin_typen(NUMMER); break;
		case VERANDER: naar(WIJZIGEN); break;
		case KLAAR: {
			if (!klopt()) break;
			const bool nieuw = wat == ONTVANGST;
			const bool goed = nieuw ? eigen::ontvang(spel.p, spel.filter(), naam.tekst, nummer.tekst, beslag, spel.voorstel().plek) : eigen::wijzig(spel.p, spel.filter(), naam.tekst, nummer.tekst, beslag);
			if (!goed) break;
			spel.veranderd();
			melding = nieuw ? "Gefeliciteerd! " + spel.p.vlet.naam + " is van jou." : spel.p.vlet.naam + " staat erop.";
			naar(PASPOORT);
			break;
		}
		case BEURT: {
			eigen::EigenVlet& v = spel.p.vlet;
			if (spel.beurt) spel.beurt();
			else {
				v.reparaties += static_cast<int>(v.plekken.size() + v.deuken.size());
				v.plekken.clear();
				v.deuken.clear();
				v.vuil = 0.0;
				v.versie++;
			}
			spel.veranderd();
			melding = "Gewassen, uitgedeukt, geschuurd, gegrond en geverfd. " + eigen::toon_naam(v, spel.filter()) + " is weer als nieuw!";
			knoppen.gekozen = VERANDER;
			break;
		}
		default: naar(wat == WIJZIGEN && eigen::naam_goed(spel.p.vlet, spel.filter()) ? PASPOORT : DICHT);
	}
}

}  // namespace vletspel
