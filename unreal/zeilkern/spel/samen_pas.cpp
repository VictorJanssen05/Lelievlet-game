// Je eigen vlet en je zeiler bij samen zeilen: wat de anderen van jou te zien krijgen, en jij van hen (net/pas.h). Je vaart je eigen vlet op
// elke plek die de server je geeft, want Mijn Vlet van een ander kan op dezelfde plek van de vloot staan.
#include "eigen.h"
#include "samen.h"
#include "uiterlijk.h"

namespace vletspel {

bool VletSpel::Binnen::Samen::in_eigen() const { return met_eigen && gebied == 0 && b.boot_nr < boten::VLETTEN; }

/// Waar je eigen vlet in de lijst met boten staat; -1 als een boot van de club daar nu vaart met jou erin.
int VletSpel::Binnen::Samen::eigen_plek() const {
	const int plek = b.eigen->p.vlet.plek;
	if (met_eigen) return b.boot_nr;
	return b.boot_nr == plek ? -1 : plek;
}

void VletSpel::Binnen::Samen::kies_boot(int nr) {
	const bool eigen = b.eigen->p.vlet.er && gebied == 0 && nr == eigen_plek();
	if (eigen && met_eigen) return;
	met_eigen = eigen;
	if (eigen && b.boot_nr < boten::VLETTEN) return;      // van de plek waar je al op zit wordt het jouw vlet
	klant.wens({net::Wens::BOOT, nr, 0.0, 0.0, 0});
}

/// De server zegt in welke boot je vaart: jouw keuze, of een vrije als iemand die al heeft.
void VletSpel::Binnen::Samen::neem_boot() {
	const net::Speler* ik = klant.ik();
	if (!ik || ik->boot >= b.vloot->aantal) return;
	b.gekozen = ik->boot;
	if (!race()) b.neem_boot(ik->boot);
}

net::Pas VletSpel::Binnen::Samen::mijn_pas() const {
	net::Pas p;
	p.zeiler = b.eigen->p.zeiler;
	p.stoot = b.schouw ? 0 : b.stoot;
	if (b.eigen->vaart()) p.vlet = b.eigen->p.vlet;
	return p;
}

/// Elk beeld: stuur wat er aan jou veranderde, en neem over wat er aan de anderen veranderde.
void VletSpel::Binnen::Samen::passen() {
	const bool er = b.eigen->p.vlet.er;
	if (er && !had_vlet && b.boot_nr == b.eigen->p.vlet.plek) met_eigen = true;      // net in ontvangst genomen
	had_vlet = er;
	klant.stuur_pas([this] { return mijn_pas(); }, beeld_nu);
	for (Ander& a : anderen) {
		const auto i = klant.passen.find(a.id);
		if (i == klant.passen.end() || (a.uiterlijk && a.uiterlijk->versie == i->second.versie)) continue;
		if (!a.uiterlijk) a.uiterlijk = std::make_shared<Uiterlijk>(b.eigen->romp, b.eigen->huid);
		Uiterlijk& u = *a.uiterlijk;
		const net::Pas& p = i->second.pas;
		u.versie = i->second.versie;
		u.boot = {};
		u.boot.er = p.vlet.er;
		u.boot.naam = p.vlet.naam;
		u.boot.nummer = p.vlet.nummer;
		u.boot.beslag = eigen::KLEUREN[p.vlet.beslag].rgb;
		u.zeiler = p.zeiler;
		u.vuil = p.vlet.vuil;
		u.stoot = p.stoot;
		u.schade.neem_over(p.vlet);
	}
}

std::string VletSpel::Binnen::Samen::boot_van(const net::Speler& s) const {
	if (s.ponton >= 0 && s.oefening < b.ponton.oefeningen.size()) return "oefent " + b.ponton.oefeningen[s.oefening]["naam"].tekst();
	if (s.id == klant.welkom.id && in_eigen()) return eigen::toon_naam(b.eigen->p.vlet, filter.get());
	const auto i = klant.passen.find(s.id);
	if (i != klant.passen.end() && i->second.pas.vlet.er) return i->second.pas.vlet.naam;
	return s.boot < b.vloot->aantal ? (*b.vloot)[s.boot].naam : "";
}

/// Alleen varen, na het samen zeilen: je eigen vlet ligt weer op zijn eigen plek in de vloot.
void VletSpel::Binnen::Samen::eigen_terug() {
	if (in_eigen()) {
		b.gekozen = b.eigen->p.vlet.plek;
		b.neem_boot(b.gekozen);
	}
	met_eigen = false;
}

}  // namespace vletspel
