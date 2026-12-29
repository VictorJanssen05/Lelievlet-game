// De Avontuur in het spel (scripts/gameplay/wachtschip_mode.gd): landvasten los en vast, de stuurhut die omlaag kan, wat er aan boord beweegt
// en de touwen in beeld. Varen zelf: boten/wachtschip.cpp. Rondlopen: vlet_dek.cpp en wal/avontuurdek.cpp.
#include "samen.h"
#include "langszij.h"
#include "slepen.h"
#include "voordek.h"

namespace vletspel {

namespace {
constexpr double WAL_Y = 0.26;                           // m boven het dek van de steiger ligt de lijn om de bolder
constexpr double BOORD_R = 0.107, WAL_R = 0.137, TOUW = 0.016;      // m, straal van een slag om de bolder aan boord en op de steiger, en van het touw
constexpr double KOPLIJN = 11.4, SCHUIN = 3.0;           // m van het midden tot waar de koplijn over de boeg gaat, en zoveel wijst hij in een sluis naar achteren
constexpr double LIGT_STIL = 0.15;                       // m/s: vaart een ander niet harder, dan ligt hij in de sluis aan zijn lijnen
constexpr double WORP_HOOG = 0.8;                        // m hoger dan een rechte lijn vliegt een gegooide lus
constexpr int STUKJES = 12;                              // per lijn
constexpr double DAK_TIL = 0.26, DAK_ZAK = 0.96;         // m dat het dak omhoog komt, en dat het onder zijn oude plek op de platte ramen ligt
constexpr double MAST_OM = 50.0, MAST_PLAT = 24.0;       // m van het midden van het schip tot een brug: daartussen gaat de mast plat, voor zijn boeg eronder is
constexpr double BLOK_VER = 75.0, BLOK_BIJ = 55.0;      // m van de sluis: de bemanning haalt de stootblokken op, want ze passen niet mee de kolk in
double zacht(double a, double b, double x) { return smoothstep(a, b, x); }
}  // namespace

boten::Wachtschip* VletSpel::Binnen::Motorplek::wacht() const {
	boten::Wachtschip* w = boot->wachtschip();
	return w || !echt ? w : echt->wachtschip();
}

/// Ligt hij op zijn eigen ligplaats?
bool VletSpel::Binnen::Motorplek::thuis(double ruim) const {
	const Vector3 p = boot->plek();
	return std::hypot(p.x - lig.x, p.z - lig.y) < ruim && absf(wrapf(boot->koers() - koers, -GD_PI, GD_PI)) < 0.05;
}

/// Ligt hij in een kolk: een bolder voor de koplijn en een voor het achterlandvast, en waar die lijnen over de rand van de kade gaan.
/// De koplijn wijst wat naar achteren en het achterlandvast naar voren, zo kan hij geen van beide kanten op.
bool VletSpel::Binnen::sluisbolders(const Vector3& p, const Vector3& voor, Vector3 rand[2], Vector3 bolder[2]) const {
	const int nr = plas.op_route(p.x) ? plas.route->sluizen.kolk(Vector2(p.x, p.z)) : -1;
	if (nr < 0) return false;
	const route::Sluis& s = plas.route->sluizen.lijst[static_cast<size_t>(nr)];
	const Vector2 m(p.x, p.z), neus(voor.x, voor.z), muur = s.q * ((plas.route->sluizen.opzij(nr, m) < 0.0 ? -1.0 : 1.0) * s.half);
	for (int i = 0; i < 2; i++) {
		const Vector2 oog = m + neus * (i == 0 ? KOPLIJN - SCHUIN : SCHUIN - KOPLIJN);
		bolder[i] = plas.route->sluizen.bolder(s.a + s.r * clampf((oog - s.a).dot(s.r), 0.0, s.lang) + muur * 0.5);
		rand[i] = plas.route->sluizen.over_rand(bolder[i]);
	}
	return true;
}

/// Aan het stuurwiel van de Avontuur.
void VletSpel::Binnen::bestuur_avontuur(boten::Wachtschip& w, const Invoer& in) {
	Vector3 rand[2], bolder[2];
	if (in.vastmaken && !w.vast && w.trossen.aantal_vast() == 0 && sluisbolders(w.plek(), w.houding().kolom(0), rand, bolder)) meters.bericht = w.vast_in_sluis(rand, bolder);
	else if (in.vastmaken && !w.vast && w.trossen.aantal_vast() == 0 && (meters.kan_haken || langszij->vast(Slepen::MOTOR + aan_stuur) || !slepen->leeg(Slepen::MOTOR + aan_stuur) || slepen->achter_wie(Slepen::MOTOR + aan_stuur) >= 0)) meters.bericht = slepen->wissel(aan_stuur, false);
	else if (in.vastmaken) meters.bericht = w.wissel_alles(ligging(motorboten[aan_stuur]));
	if (in.landvast > 0) meters.bericht = w.wissel_lijn(in.landvast - 1, ligging(motorboten[aan_stuur]));
	if (in.stuurhut) meters.bericht = w.wissel_hut();
	doe_anker(w, in.anker);
}

/// De bolder waar je bij staat, of -1.
int VletSpel::Binnen::bolder_bij() {
	Motorplek* m = schip();
	if (!m || !m->hut || !m->dek->aan_boord || !m->boot->wachtschip()) return -1;
	m->wacht()->trossen.richt_los(ligging(*m));      // de lijnen horen bij de bolders aan de kant van de wal
	Vector3 plek[4];
	const auto& lijnen = m->wacht()->trossen.lijnen;
	const int n = static_cast<int>(mini(4, static_cast<int64_t>(lijnen.size())));
	for (int i = 0; i < n; i++) plek[i] = lijnen[static_cast<size_t>(i)].bolder;
	return m->hut->bij_bolder(plek, n);
}

/// Te voet op het dek: de landvast bij deze bolder los of vast.
void VletSpel::Binnen::wissel_bolder() {
	const int i = bolder_bij();
	if (i < 0) meters.bericht = slepen->wissel(static_cast<int>(schip() - motorboten.data()), false);
	else if (samen->aan()) meters.bericht = "Pak eerst het stuurwiel";      // wie stuurt, rekent het schip uit
	else meters.bericht = schip()->wacht()->wissel_lijn(i, ligging(*schip()));
}

/// Wat het dek van dit beeld moet weten.
void VletSpel::Binnen::stel_hut(Motorplek& m, double hut) const {
	m.hut->plank = m.boot->vast && m.thuis(0.5);
	m.hut->hut = hut;
}

/// De stuurhut omlaag: de mast gaat plat, het dak komt los en schuift naar voren, de ramen klappen eronder plat en het dak zakt op de kajuit (Victor, 2026-12-29).
void VletSpel::Binnen::hut_waarden(const Motorplek& m, double hut, double* w) const {
	const double dak = zacht(0.10, 0.50, hut), zak = zacht(0.65, 1.0, hut);
	w[B_DAK] = dak;
	w[B_DAK_OP] = DAK_TIL * zacht(0.0, 0.12, hut) - (DAK_TIL + DAK_ZAK) * zacht(0.76, 1.0, hut);
	w[B_RAAM] = zacht(0.50, 0.76, hut);
	w[B_ZAK] = zak;
	w[B_ZAK_IN] = minf(zak * 6.0, 1.0);
	w[B_DEUR_SB] = zacht(0.0, 1.0, m.dek->deur[1]);
	w[B_PLANK_WEG] = m.hut->plank ? 0.0 : 1.0;
	w[B_VERTROKKEN] = m.thuis(0.8) ? 0.0 : 1.0;
	const Vector3 p = m.boot->plek();
	const double blok = plas.op_route(p.x) ? 1.0 - smoothstep(BLOK_BIJ, BLOK_VER, plas.route->sluizen.ver(Vector2(p.x, p.z))) : 0.0;
	w[B_BLOK_OP] = minf(blok * 2.0, 1.0);      // eerst omhoog, dan binnenboord
	w[B_BLOK_IN] = maxf(blok * 2.0 - 1.0, 0.0);
	double ver = MAST_OM;
	if (plas.op_route(p.x)) plas.route->bruggen.bij(Vector2(p.x, p.z), MAST_OM, ver);
	w[B_MAST] = maxf(1.0 - smoothstep(MAST_PLAT, MAST_OM, ver), zacht(0.0, 0.35, hut));      // voor een lage brug, en altijd meteen met de stuurhut: de kachelpijp moet ook weg voor het dak naar voren kan
	w[B_WANT_WEG] = w[B_MAST] > 0.01 ? 1.0 : 0.0;
	const boten::Wachtschip* s = m.boot->wachtschip();
	w[B_OLIE] = s ? s->olie : 0.0;
	w[B_AMPERE] = s ? clampf(s->ampere, -30.0, 30.0) : 0.0;
	w[B_TEMPERATUUR] = s ? clampf(s->temperatuur, 40.0, 130.0) : 40.0;
	w[boten::W_TOEREN] = minf(w[boten::W_TOEREN], 3000.0);
}

/// Strak een rechte lijn, slap met een doorhang; aan allebei de einden een slag om de bolder. Alles in de assen van het schip.
void VletSpel::Binnen::maak_trossen(const Motorplek& m, const Stand3& st, std::vector<Houding>& uit) const {
	uit.clear();
	const boten::Wachtschip* w = m.wacht();
	const bool volgt = !m.boot->wachtschip();      // van een ander weten we alleen of hij op zijn plek vastligt
	const Basis terug = st.basis.inverse();
	Vector3 rand[2], bolder[2];      // ligt een ander ermee stil in een kolk, dan liggen de koplijn en het achterlandvast om de bolders
	const bool kolk = volgt && !m.thuis(0.5) && m.boot->vaart() < LIGT_STIL && sluisbolders(st.plek, st.basis.kolom(0), rand, bolder);
	boten::Ligging daar;
	if (kolk) daar.kant = (bolder[0] - st.plek).dot(st.basis.kolom(2)) < 0.0 ? -1.0 : 1.0;
	else if (volgt && m.boot->vast) daar = ligging(m);
	for (size_t i = 0; i < w->trossen.lijnen.size() && i < 4; i++) {
		boten::Trossen::Lijn l = w->trossen.lijnen[i];
		if (volgt) boten::Trossen::richt(l, i, daar);
		if (kolk && (i == 0 || i == 3)) {
			l.wal = rand[i / 3];
			l.om = bolder[i / 3];
			l.in_sluis = true;
			l.lengte = l.spanning = 0.0;
		} else if (volgt ? !daar.er[i] : !l.vast) continue;
		if (volgt && !kolk && l.elders) l.lengte = l.spanning = 0.0;
		const Vector3 q = terug * (l.wal + Vector3(0.0, l.in_sluis || l.om_paal ? 0.0 : l.elders ? 0.03 : WAL_Y, 0.0) - st.plek);
		const double binnen = l.bolder.distance_to(l.uit), buiten = l.uit.distance_to(q), slap = maxf(l.lengte - binnen - buiten, 0.0);
		const double hang = l.spanning < 1.0 ? clampf(std::sqrt(slap * buiten) * 0.6, 0.02, 1.6) : 0.02;
		const int in = binnen > 0.05 ? 1 : 0, n = STUKJES - in;
		if (in > 0) maak_lijn(uit, l.bolder, l.uit, TOUW);
		lus(uit, l.bolder, BOORD_R, TOUW);
		if (l.worp < 1.0) {      // de lus vliegt nog, met een boog
			const Vector3 lucht = l.uit.lerp(q, l.worp) + Vector3(0.0, WORP_HOOG * 4.0 * l.worp * (1.0 - l.worp), 0.0);
			touw(uit, l.uit, lucht, 0.15, TOUW, n);
			lus(uit, lucht, WAL_R + 0.08, TOUW);
			continue;
		}
		if (!volgt && l.om_palen.haakt() > 0) {      // hij ligt onderweg om een andere paal
			const std::vector<Vector3> langs = l.om_palen.punten(st * l.uit, st * q, n + l.om_palen.extra());
			for (size_t k = 1; k < langs.size(); k++) maak_lijn(uit, terug * (langs[k - 1] - st.plek), terug * (langs[k] - st.plek), TOUW);
		} else touw(uit, l.uit, q, hang, TOUW, n);
		const Vector3 eind = l.in_sluis ? terug * (l.om - st.plek) : q;
		if (l.in_sluis) maak_lijn(uit, q, eind, TOUW);      // over de rand van de kade
		lus(uit, eind, l.om_paal ? l.straal + TOUW : l.elders ? 0.1 : WAL_R, TOUW);
	}
	voordek->teken(m, st, uit);
}

void VletSpel::Binnen::meters_avontuur() {
	meters.landvasten.clear();
	meters.bolder.clear();
	for (bool& v : meters.landvast_vast) v = false;
	meters.stuurhut_laag = false;
	const int i = bolder_bij();
	if (i >= 0) {
		const boten::Trossen::Lijn& l = schip()->wacht()->trossen.lijnen[static_cast<size_t>(i)];
		meters.bolder = l.naam + (l.vast ? " losgooien" : " vastmaken");
	}
	voordek->vul();
	const boten::Wachtschip* w = aan_stuur >= 0 ? motorboten[aan_stuur].boot->wachtschip() : nullptr;
	if (!w) return;
	meters.stuurhut_laag = w->hut > 0.5;
	int nr = 0;
	for (const boten::Trossen::Lijn& l : w->trossen.lijnen) {
		if (nr < 4) meters.landvast_vast[nr++] = l.vast;
		if (l.vast) meters.landvasten += (meters.landvasten.empty() ? "" : ", ") + l.naam + (l.spanning > 3000.0 ? " (strak)" : "");
	}
}

}  // namespace vletspel
