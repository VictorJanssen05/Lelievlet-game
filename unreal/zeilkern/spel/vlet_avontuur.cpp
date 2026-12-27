// De Avontuur in het spel (scripts/gameplay/wachtschip_mode.gd): landvasten los en vast, de stuurhut die omlaag kan, wat er aan boord beweegt
// en de touwen in beeld. Varen zelf: boten/wachtschip.cpp. Rondlopen: vlet_dek.cpp en wal/avontuurdek.cpp.
#include "samen.h"

namespace vletspel {

namespace {
constexpr double WAL_Y = 0.26;                           // m boven het dek van de steiger ligt de lijn om de bolder
constexpr double BOORD_R = 0.107, WAL_R = 0.137, TOUW = 0.016;      // m, straal van een slag om de bolder aan boord en op de steiger, en van het touw
constexpr int STUKJES = 12, SLAG = 9;                    // stukjes per lijn, en per slag om een bolder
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

/// Steiger of kade vlak naast het schip, voor of achter de stuurhut.
bool VletSpel::Binnen::kant_naast(const Motorplek& m) const {
	const Vector3 p = m.boot->plek(), f = m.boot->houding().kolom(0), s = m.boot->houding().kolom(2);
	for (const double langs : {-9.0, -6.5, -4.0, -1.0, 2.0}) {
		for (const double zij : {-1.0, 1.0}) {
			for (const double uit : {0.6, 1.2, 2.0, 2.8}) {
				const Vector3 q = p + f * langs + s * (zij * (m.breed + uit));
				if (kaart.droog(q.x, q.z)) return true;
			}
		}
	}
	return false;
}

/// Aan het stuurwiel van de Avontuur.
void VletSpel::Binnen::bestuur_avontuur(boten::Wachtschip& w, const Invoer& in) {
	if (in.vastmaken) meters.bericht = w.wissel_alles(kant_naast(motorboten[aan_stuur]));
	if (in.landvast > 0) meters.bericht = w.wissel_lijn(in.landvast - 1);
	if (in.stuurhut) meters.bericht = w.wissel_hut();
}

/// De bolder waar je bij staat, of -1.
int VletSpel::Binnen::bolder_bij() {
	const Motorplek* m = schip();
	if (!m || !m->hut || !m->dek->aan_boord || !m->boot->wachtschip()) return -1;
	Vector3 plek[4];
	const auto& lijnen = m->wacht()->trossen.lijnen;
	const int n = static_cast<int>(mini(4, static_cast<int64_t>(lijnen.size())));
	for (int i = 0; i < n; i++) plek[i] = lijnen[static_cast<size_t>(i)].bolder;
	return m->hut->bij_bolder(plek, n);
}

/// Te voet op het dek: de landvast bij deze bolder los of vast.
void VletSpel::Binnen::wissel_bolder() {
	const int i = bolder_bij();
	if (i < 0) meters.bericht = "Loop naar een bolder, of pak het stuurwiel";
	else if (samen->aan()) meters.bericht = "Pak eerst het stuurwiel";      // wie stuurt, rekent het schip uit
	else meters.bericht = schip()->wacht()->wissel_lijn(i);
}

/// Wat het dek van dit beeld moet weten.
void VletSpel::Binnen::stel_hut(Motorplek& m, double hut) const {
	m.hut->plank = m.boot->vast && m.thuis(0.5);
	m.hut->hut = hut;
}

/// De stuurhut omlaag: eerst schuift het dak naar achteren, dan klappen de ramen plat, dan zakken de zijwanden (avontuur_stuurhut.gd, zet_stand).
void VletSpel::Binnen::hut_waarden(const Motorplek& m, double hut, double* w) const {
	const double dak = zacht(0.0, 0.35, hut), zak = zacht(0.65, 1.0, hut);
	w[B_DAK] = dak;
	w[B_DAK_OP] = 0.30 * std::sin(GD_PI * minf(dak * 1.15, 1.0)) - 0.52 * dak;
	w[B_RAAM] = zacht(0.30, 0.70, hut);
	w[B_ZAK] = zak;
	w[B_ZAK_IN] = minf(zak * 6.0, 1.0);
	w[B_DEUR_SB] = zacht(0.0, 1.0, m.dek->deur[1]);
	w[B_PLANK_WEG] = m.hut->plank ? 0.0 : 1.0;
	w[B_VERTROKKEN] = m.thuis(0.8) ? 0.0 : 1.0;
	const Vector3 p = m.boot->plek();
	const double blok = plas.op_route(p.x) ? 1.0 - smoothstep(BLOK_BIJ, BLOK_VER, plas.route->sluizen.ver(Vector2(p.x, p.z))) : 0.0;
	w[B_BLOK_OP] = minf(blok * 2.0, 1.0);      // eerst omhoog, dan binnenboord
	w[B_BLOK_IN] = maxf(blok * 2.0 - 1.0, 0.0);
	const boten::Wachtschip* s = m.boot->wachtschip();
	w[B_OLIE] = s ? s->olie : 0.0;
	w[B_AMPERE] = s ? clampf(s->ampere, -30.0, 30.0) : 0.0;
	w[B_TEMPERATUUR] = s ? clampf(s->temperatuur, 40.0, 130.0) : 40.0;
	w[boten::W_TOEREN] = minf(w[boten::W_TOEREN], 3000.0);
}

/// Strak een rechte lijn, slap met een doorhang; aan allebei de einden een slag om de bolder. Alles in de assen van het schip.
void VletSpel::Binnen::maak_trossen(const Motorplek& m, const Stand3& st, std::vector<Houding>& uit) {
	uit.clear();
	const boten::Wachtschip* w = m.wacht();
	const bool volgt = !m.boot->wachtschip();      // van een ander weten we alleen of hij op zijn plek vastligt
	const Basis terug = st.basis.inverse();
	const auto slag = [&](const Vector3& p, double r) {
		for (int i = 0; i < SLAG; i++) {
			const double a = GD_TAU * i / SLAG, b = GD_TAU * (i + 1) / SLAG;
			maak_lijn(uit, p + Vector3(std::cos(a) * r, 0.0, std::sin(a) * r), p + Vector3(std::cos(b) * r, 0.0, std::sin(b) * r), TOUW);
		}
	};
	for (const boten::Trossen::Lijn& l : w->trossen.lijnen) {
		if (volgt ? !(m.boot->vast && m.thuis(0.5)) : !l.vast) continue;
		const Vector3 q = terug * (l.wal + Vector3(0.0, WAL_Y, 0.0) - st.plek);
		const double binnen = l.bolder.distance_to(l.uit), buiten = l.uit.distance_to(q), slap = maxf(l.lengte - binnen - buiten, 0.0);
		const double hang = l.spanning < 1.0 ? clampf(std::sqrt(slap * buiten) * 0.6, 0.02, 1.6) : 0.02;
		const int in = binnen > 0.05 ? 1 : 0, n = STUKJES - in;
		if (in > 0) maak_lijn(uit, l.bolder, l.uit, TOUW);
		Vector3 vorige = l.uit;
		for (int k = 1; k <= n; k++) {
			const double f = static_cast<double>(k) / n;
			Vector3 p = l.uit.lerp(q, f);
			p.y -= hang * 4.0 * f * (1.0 - f);
			maak_lijn(uit, vorige, p, TOUW);
			vorige = p;
		}
		slag(l.bolder, BOORD_R);
		slag(q, WAL_R);
	}
}

void VletSpel::Binnen::meters_avontuur() {
	meters.landvasten.clear();
	meters.bolder.clear();
	for (bool& v : meters.landvast_vast) v = false;
	meters.motor_roer = 0.0;
	meters.stuurhut_laag = false;
	const int i = bolder_bij();
	if (i >= 0) {
		const boten::Trossen::Lijn& l = schip()->wacht()->trossen.lijnen[static_cast<size_t>(i)];
		meters.bolder = l.naam + (l.vast ? " losgooien" : " vastmaken");
	}
	const boten::Wachtschip* w = aan_stuur >= 0 ? motorboten[aan_stuur].boot->wachtschip() : nullptr;
	if (!w) return;
	meters.motor_roer = rad_to_deg(w->stand(1.0).w[boten::W_ROER]);
	meters.stuurhut_laag = w->hut > 0.5;
	int nr = 0;
	for (const boten::Trossen::Lijn& l : w->trossen.lijnen) {
		if (nr < 4) meters.landvast_vast[nr++] = l.vast;
		if (l.vast) meters.landvasten += (meters.landvasten.empty() ? "" : ", ") + l.naam + (l.spanning > 3000.0 ? " (strak)" : "");
	}
}

}  // namespace vletspel
