// De radio op het olievat in de botenloods: welk nummer hij draait, en hoe hard je hem hoort. Binnen luid, buiten zachter, en dof als de
// deuren dicht zijn. De nummers maakt tools/geluid/radio.py; ze staan in assets/geluid als radio_1.ogg enzovoort.
#include <cmath>
#include <ctime>

#include "helling.h"
#include "klanken.h"
#include "klus.h"
#include "pad_namen.h"
#include "voorkeuren.h"

namespace vletspel {

using namespace helling;

/// De volgorde en de lengtes zijn die van tools/geluid/radio.py.
const std::vector<RadioNummer> RADIO_NUMMERS = {
	{"Bouncer", "Of Far Different Nature", 78.8}, {"Technomania101", "Fupi", 142.0}, {"Vengeance Electro", "Of Far Different Nature", 180.0},
	{"Cool", "Spring Spring", 168.9}, {"Hyperpulse generator", "oglsdl", 171.5}, {"Acidious", "iamoneabe", 176.0}};

namespace {
constexpr double RADIO_A = 2.80, RADIO_D = -18.67, RADIO_Y = LOODS_VLOER + 1.10;      // midden op het olievat
constexpr double HARD = 0.9, DICHT = 12.0;           // en m waarop hij half zo hard klinkt
constexpr double DEUR_OPEN = 0.6, DEUR_DICHT = 0.25; // wat er buiten van over is
constexpr double DREMPEL = 0.08;                     // dit valt buiten weg tegen de wind: tot 65 m met open deuren, 20 m met dichte
constexpr double BEREIK = 1.9;                       // m, zo dicht bij de radio kun je hem aanzetten
constexpr double RUST = 1.0;                         // s stil tussen twee nummers
}

void VletSpel::Binnen::Klus::radio_begin() {
	beeld.radio.plek = punt(op_terrein(RADIO_A, RADIO_D, KADE + RADIO_Y).plek);
	beeld.radio.nummer = static_cast<int>(std::time(nullptr) % static_cast<long>(RADIO_NUMMERS.size()));
}

bool VletSpel::Binnen::Klus::bij_radio() const {
	if (!in_loods() || bezig() || b.bezig() || b.helling->bezig()) return false;
	const double x = beeld.radio.plek.x - b.loper.x, z = beeld.radio.plek.z - b.loper.z, l = std::hypot(x, z);
	return l < BEREIK && x * std::sin(b.loper.koers) - z * std::cos(b.loper.koers) > 0.4 * l;
}

bool VletSpel::Binnen::Klus::raak_radio() {
	if (!bij_radio()) return false;
	radio_knop(1);
	return true;
}

/// 1: aan of uit, 2: het volgende nummer.
void VletSpel::Binnen::Klus::radio_knop(int knop) {
	if (knop == 0) return;
	const bool aan = wil_aan(RADIO_AAN);
	if (knop == 1) zet_voorkeur(RADIO_AAN, aan ? 0.0 : 1.0);
	else if (aan) radio_volgende();
}

void VletSpel::Binnen::Klus::radio_volgende() {
	RadioBeeld& r = beeld.radio;
	r.nummer = (r.nummer + 1) % static_cast<int>(RADIO_NUMMERS.size());
	r.keer++;
	radio_t = 0.0;
}

void VletSpel::Binnen::Klus::radio_verder(double dt) {
	RadioBeeld& r = beeld.radio;
	r.aan = wil_aan(RADIO_AAN);
	const Vector2 ik = b.mijn_plek();
	const helling::Plek p = b.helling->t.naar_terrein(ik.x, ik.y);
	const bool binnen = p.a > LOODS_A0 && p.a < LOODS_A1 && p.d > LOODS_D0 && p.d < LOODS_D1, open = b.helling->deuren_op_een_kier();
	const double ver = std::hypot(r.plek.x - ik.x, r.plek.z - ik.y);
	const double was = r.sterkte;
	r.sterkte = r.aan ? maxf(0.0, HARD * afstand_deel(ver, DICHT) * (binnen ? 1.0 : open ? DEUR_OPEN : DEUR_DICHT) - (binnen ? 0.0 : DREMPEL)) : 0.0;
	r.dof = !binnen && !open;
	if (r.sterkte <= 0.0) return;
	if (was <= 0.0) return radio_volgende();      // hij gaat aan, of je komt weer in de buurt: een vers nummer
	radio_t += dt;
	if (radio_t > RADIO_NUMMERS[static_cast<size_t>(r.nummer)].duur + RUST) radio_volgende();
}

void VletSpel::Binnen::Klus::radio_stand(KlusStand& s) const {
	const RadioNummer& n = RADIO_NUMMERS[static_cast<size_t>(beeld.radio.nummer)];
	s.radio = beeld.radio.aan ? std::string("Radio: ") + n.titel + " van " + n.maker : "De radio staat uit";
	s.radio_aan = beeld.radio.aan;
}

}  // namespace vletspel
