// Wat het groepje op het balkon van Maasgroep 18 van je vindt. Het is nooit goed: te hard, te zacht, te veel gas, en zij hadden het beter gedaan.
#include "praters.h"

#include <algorithm>
#include <cmath>

namespace vletspel {

using namespace helling;

namespace {
constexpr Plek BALKON{6.5, -9.0}, LIG{15.5, 18.0};                 // hun balkon, en de ligplaats van de Avontuur
constexpr double ZIEN = 85.0;                                      // m
constexpr double HAVEN_A0 = -6.0, HAVEN_A1 = 34.0, HAVEN_D = 48.0;      // hier hoor je rustig aan te doen
constexpr double SNEL = 1.6, SNEL_BUITEN = 6.5;                    // m/s: te hard in de haven, en erbuiten
constexpr double GAS = 0.6, TRAAG = 0.45, TRAAG_S = 6.0, SCHEEF = 24.0;      // hendel, m/s, s, graden
constexpr double SCHIP = 0.35;                                     // m/s: zo hard moet de Avontuur naar zijn plek toe of er vandaan varen
constexpr double PAUZE = 6.0, PAUZE_ERBIJ = 7.0;                   // s tussen twee meningen
constexpr double LEEG = 16.0, LEEG_ERBIJ = 18.0;                   // en als er niets te zien is
constexpr double KANS_ANTWOORD = 0.6, NA = 0.5;                    // en s na de ander
}

const Praters::Boot* Praters::blikvanger(const Ziet& z) const {
	if (z.mijn.id >= 0 && afstand(z.mijn.p, BALKON) < ZIEN) return &z.mijn;
	const Boot* beste = nullptr;
	for (const Boot& b : z.anderen) if (b.vaart > 0.3 && afstand(b.p, BALKON) < ZIEN && (!beste || afstand(b.p, BALKON) < afstand(beste->p, BALKON))) beste = &b;
	return beste;
}

const Zinnen* Praters::nieuws(const Ziet& z) {
	const BalkonZinnen& zin_ = BALKON_Z;
	const bool erbij = z.mijn.id >= 0 && afstand(z.mijn.p, BALKON) < ZIEN, zelfde = z.mijn.id == boot, nat = z.vol || z.zwemt;
	const Zinnen* uit = nullptr;
	if (z.worpen > worpen) uit = &zin_.bami;
	else if (nat && !was_nat && afstand(z.jij, BALKON) < ZIEN) uit = &zin_.nat;
	else if (erbij && zelfde && z.klappen > klappen) uit = &zin_.klap;
	else if (erbij && zelfde && z.vast && !was_vast) uit = &zin_.aangelegd;
	else if (erbij && zelfde && !z.vast && was_vast) uit = z.mijn.avontuur ? &zin_.avontuur_weg : &zin_.vertrekt;
	worpen = z.worpen;
	klappen = z.klappen;
	was_vast = z.vast;
	was_nat = nat;
	boot = z.mijn.id;
	return uit;
}

const Zinnen* Praters::mening(const Ziet& z) {
	const BalkonZinnen& zin_ = BALKON_Z;
	const Boot* b = blikvanger(z);
	if (schip >= 0 && std::fabs(naar_lig) > SCHIP) return naar_lig < 0.0 ? &zin_.avontuur_binnen : &zin_.avontuur_weg;
	if (b == &z.mijn && z.mijn.id >= 0) {
		if (z.vast) return nullptr;
		const auto hier = [](const Plek& p) { return p.a > HAVEN_A0 && p.a < HAVEN_A1 && p.d < HAVEN_D; };
		const bool haven = hier(b->voor) || hier(b->achter);
		if (b->vaart > (haven ? SNEL : SNEL_BUITEN)) return &zin_.te_snel;
		if (z.motor && std::fabs(z.gas) > GAS) return &zin_.veel_gas;
		if (z.grond) return &zin_.grond;
		if (z.roeit) return &zin_.roeien;
		if (!z.motor && std::fabs(z.helling) > SCHEEF) return &zin_.scheef;
		if (z.bak) return &zin_.bak;
		if (traag > TRAAG_S) return &zin_.te_langzaam;
		return &zin_.gewoon;
	}
	if (z.te_voet && !z.zwemt && z.hoog > BALKON_HOOG - 0.6 && afstand(z.jij, BALKON) < 6.0) return &zin_.op_balkon;
	if (z.te_voet && !z.zwemt && afstand(z.jij, BALKON) < 26.0 && gril.randf() < 0.6) return &zin_.te_voet;
	return b ? &zin_.anderen : nullptr;
}

void Praters::balkon(double dt, const Ziet& z) {
	const auto groep = [&](int i) -> Prater& { return wie[static_cast<size_t>(i % 4)]; };      // de eerste vier
	// vaart de Avontuur naar zijn ligplaats toe of ervandaan?
	const Boot* av = z.mijn.avontuur && z.mijn.id >= 0 ? &z.mijn : nullptr;
	for (const Boot& b : z.anderen) if (!av && b.avontuur) av = &b;
	const double lig = av ? afstand(av->p, LIG) : -1.0;
	if (av && av->id == schip && lig_was >= 0.0 && dt > 0.0) naar_lig += (std::clamp((lig - lig_was) / dt, -8.0, 8.0) - naar_lig) * std::fmin(1.0, dt * 1.5);
	else naar_lig = 0.0;
	schip = av && afstand(av->p, BALKON) < ZIEN && av->vaart > SCHIP ? av->id : -1;
	if (av && schip < 0) naar_lig = 0.0;
	lig_was = schip >= 0 ? lig : -1.0;
	traag = z.mijn.id >= 0 && !z.vast && z.mijn.vaart < TRAAG ? traag + dt : 0.0;

	const Zinnen* net = nieuws(z);
	if (!z.telt || afstand(z.jij, BALKON) > ZIEN) {
		antwoord = -1.0;
		stil = std::fmax(stil, 2.0);
		return;
	}
	bool praat = false;
	for (int i = 0; i < 4; i++) praat = praat || groep(i).praat();
	if (antwoord >= 0.0 && !praat && (antwoord -= dt) < 0.0) {      // een ander doet er nog een schepje bovenop
		spreker += 1 + static_cast<int>(gril.randf() * 3.0) % 3;
		zeg(groep(spreker), pak(BALKON_Z.antwoord));
		return;
	}
	if (antwoord < 0.0 && !praat) stil -= dt;
	if (net) {
		for (int i = 0; i < 4; i++) groep(i).zegt.clear(), groep(i).zegt_t = 0.0;      // daar houden ze hun verhaal voor in
	} else if (stil > 0.0 || praat || antwoord >= 0.0) return;
	const Zinnen* wat = net ? net : mening(z);
	if (!net && wat && wat == laatst && keer >= 2 && z.mijn.id >= 0 && !z.vast) wat = &BALKON_Z.gewoon;      // niet eindeloos over hetzelfde
	const bool leeg = !wat;
	if (leeg) wat = &BALKON_Z.onder_elkaar;
	keer = wat == laatst ? keer + 1 : 1;
	laatst = wat;
	spreker += 1 + static_cast<int>(gril.randf() * 3.0) % 3;      // nooit twee keer dezelfde
	Prater& q = groep(spreker);
	zeg(q, pak(*wat));
	if (wat == &BALKON_Z.avontuur_weg || wat == &BALKON_Z.vertrekt) for (int i = 0; i < 4; i++) if (i != spreker % 4 && gril.randf() < 0.5) groep(i).zwaai_t = 2.0 + gril.randf();
	stil = leeg ? LEEG + LEEG_ERBIJ * gril.randf() : PAUZE + PAUZE_ERBIJ * gril.randf();
	antwoord = gril.randf() < KANS_ANTWOORD ? NA : -1.0;
}

}  // namespace vletspel
