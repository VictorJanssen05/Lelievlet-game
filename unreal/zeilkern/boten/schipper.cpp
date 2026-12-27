// Koers kiezen, wenden en trimmen van een computerboot (scripts/ai/ai_skipper.gd).
#include "schipper.h"

namespace boten {

static constexpr double HARD = 9.0;                    // m/s, harde wind
static constexpr double WEND_MAX = 8.0, AANLOOP = 7.0; // s
static constexpr double HAALT = 58.0;                   // graden van de wind die hij bij harde wind over de grond echt haalt
static constexpr double OEVER = -22.0, AAN_DE_KANT = -9.0;      // m tot de kant
static constexpr double VAST = 12.0, DUWT = 25.0;               // s stil tegen de wal voor ze afduwen, en hoe lang hooguit
static const double HOOG = deg_to_rad(Schipper::DOOD), KRUIS_R = deg_to_rad(Schipper::KRUIS), RUIM = deg_to_rad(165.0);

static Vector2 heen(double kompas) { return Vector2(std::sin(kompas), -std::cos(kompas)); }
static double kruis(const Vector2& a, const Vector2& b) { return getal(a.x) * b.y - getal(a.y) * b.x; }
static double sdf(const LakeData* plas, const Vector2& p) { return plas->land_sdf(p.x, p.y); }

static bool oever_voor(const LakeData* plas, const Vector2& p, double koers) {
	return plas != nullptr && (sdf(plas, p + heen(koers) * 12.0) > OEVER || sdf(plas, p + heen(koers) * 25.0) > OEVER);
}
/// Meters water 25 m verderop.
static double ruimte(const LakeData* plas, const Vector2& p, double koers) { return maxf(0.0, -sdf(plas, p + heen(koers) * 25.0)); }

/// De kant op waar je het snelst vrij water hebt, zonder over land te hoeven. In een inham is dat niet recht van de wal af.
static double vrij_water(const LakeData* plas, const Vector2& p) {
	double beste = INFINITY, uit = 0.0;
	for (int k = 0; k < 24; k++) {
		const double koers = k * GD_TAU / 24.0;
		double land = 0.0, ver = -INFINITY;
		for (double m = 3.0; m <= 18.0; m += 3.0) {
			ver = sdf(plas, p + heen(koers) * m);
			land = maxf(land, ver + 1.5);
		}
		if (const double n = ver + 10.0 * land; n < beste) beste = n, uit = koers;
	}
	return uit;
}

void Schipper::route(const std::vector<Vector2>& p) {
	punten = p;
	nu = 0;
	vorig = boot.plek();
	nieuw = true;
}

/// Er ligt land recht voor: de koers die daar het minst van afwijkt, te zeilen is en wel vrij is. Anders aan de wind.
static double langs_de_kant(const LakeData* plas, const Vector2& p, double wind, double doel, double boeg) {
	for (double af = 15.0; af <= 120.0; af += 15.0) {
		for (const double kant : {boeg, -boeg}) {
			const double koers = doel - kant * deg_to_rad(af);
			if (absf(wrapf(koers - wind, -GD_PI, GD_PI)) >= KRUIS_R && !oever_voor(plas, p, koers)) return koers;
		}
	}
	return wind + boeg * KRUIS_R;
}

double Schipper::doelkoers(const EnvState& env, const LakeData* plas, double dt) {
	const Vector2 p = boot.plek();
	if (p.distance_to(punten[nu]) < rond) {
		vorig = punten[nu];
		nu = (nu + 1) % punten.size();
		nieuw = true;
	}
	const Vector2 naar = punten[nu];
	const double wind = env.wind_from, peiling = std::atan2(getal(naar.x) - p.x, -(getal(naar.y) - p.y)), rel = wrapf(peiling - wind, -GD_PI, GD_PI);
	const double was = boeg, snel = boot.snelheid().length();
	const bool kiest = nieuw;
	double doel = peiling;
	if (nieuw) {
		nieuw = false;
		if (!wendt && absf(rel) < HOOG && absf(rel) > deg_to_rad(12.0)) boeg = signf(rel);
	}
	// Bij harde wind pas over de andere boeg naar het punt als hij het met verlijeren haalt, anders komt hij te laag uit.
	const double hoog = env.wind_speed > HARD && rel * boeg < 0.0 ? deg_to_rad(HAALT) : HOOG;
	if (absf(rel) < hoog || absf(rel) > RUIM) {      // kruisen of afkruisen: wisselen als hij te ver opzij is of de kant nadert
		const double schuin = absf(rel) < hoog ? KRUIS_R : RUIM, koers = wind + boeg * schuin;
		const Vector2 lijn = (naar - vorig).normalized();
		const double opzij = kruis(p - vorig, lijn), kant = kruis(heen(koers), lijn) > 0.0 ? 1.0 : -1.0;
		const bool kust = oever_voor(plas, p, koers) && ruimte(plas, p, 2.0 * wind - koers) > ruimte(plas, p, koers) + 4.0;
		if (kust || (opzij * kant > baan && snel > 1.0)) boeg = -boeg;
		doel = wind + boeg * schuin;
	} else {
		boeg = rel >= 0.0 ? 1.0 : -1.0;
		if (oever_voor(plas, p, doel)) doel = langs_de_kant(plas, p, wind, doel, boeg);
	}
	gewenst = doel;
	if (std::isfinite(wijk_koers)) {
		const double uit = wrapf(wijk_koers - wind, -GD_PI, GD_PI);
		doel = absf(uit) > KRUIS_R ? wijk_koers : wind + (uit >= 0.0 ? 1.0 : -1.0) * KRUIS_R;
		if (oever_voor(plas, p, doel)) doel = wind + boeg * KRUIS_R;
	}
	// Overstag: eerst vaart, dan in één keer door de wind en halverwege niet van gedachten veranderen.
	const double twa = wrapf(boot.psi - wind, -GD_PI, GD_PI), wil = wrapf(doel - wind, -GD_PI, GD_PI);
	if (wendt) {
		boeg = was;
		wendt = twa * boeg < deg_to_rad(38.0);
	} else if (wil * twa < 0.0 && absf(wil) + absf(twa) < GD_PI) {
		wil_t += dt;
		wendt = wil_t > kijkt_uit;
		boeg = wendt ? signf(wil) : was;
		if (!wendt) {
			nieuw = kiest;      // nog rondkijken: straks opnieuw de boeg voor dit punt kiezen, anders vaart hij de lange slag
			doel = wind + (twa >= 0.0 ? 1.0 : -1.0) * KRUIS_R;
		}
	} else {
		wil_t = 0.0;
	}
	// Bij harde wind blijft een vlet zonder vaart steken: afvallen, vaart maken en opnieuw. Anders dan in Godot telt een
	// wending die al door de wind is niet als mislukt, en begint de klok na de aanloop weer bij nul. Daar bleef hij rechtdoor varen.
	wend_t = wendt ? wend_t + dt : 0.0;
	if (env.wind_speed > HARD && wend_t > WEND_MAX && -twa * boeg > deg_to_rad(25.0)) {
		wendt = false;
		aanloop = AANLOOP;
	}
	aanloop = maxf(0.0, aanloop - dt);
	if (aanloop > 0.0) {
		wendt = false;
		wend_t = 0.0;
		boeg = twa >= 0.0 ? 1.0 : -1.0;
		doel = wind + boeg * deg_to_rad(68.0);
	}
	if (wendt) doel = wind + boeg * KRUIS_R;
	if (plas != nullptr && sdf(plas, p) > AAN_DE_KANT) {      // tegen de oever: naar open water, zo hoog als dat kan
		const double wx = plas->land_sdf(p.x - 4.0, p.y) - plas->land_sdf(p.x + 4.0, p.y), wz = plas->land_sdf(p.x, p.y - 4.0) - plas->land_sdf(p.x, p.y + 4.0);
		const double kant = wrapf(std::atan2(wx, -wz) - wind, -GD_PI, GD_PI);
		boeg = kant >= 0.0 ? 1.0 : -1.0;
		doel = wind + boeg * maxf(absf(kant), KRUIS_R);
		wendt = false;
	}
	// Bijna stil pakt het roer niet meer: dan met de zeilen de boeg weg laten duwen tot er weer vaart is.
	if (boot.u < 0.45 && absf(twa) < deg_to_rad(65.0)) {
		haalt_vaart = true;
		wendt = false;
	} else if (boot.u > 1.2 || absf(twa) > deg_to_rad(110.0)) {
		haalt_vaart = false;
	}
	// Tegen de wal en geen vaart meer: afduwen, en dan weg over de boeg met het meeste water ervoor.
	stand.afduwen = NAN;
	const bool kant = plas != nullptr && sdf(plas, p) > AAN_DE_KANT;
	const double was_vast = vast_t;
	if (!kant) vast_t = 0.0;
	else if (snel < 0.8 || vast_t >= VAST) vast_t += dt;      // ook als hij af en toe een stukje langs de wal schuurt
	if (was_vast < VAST && vast_t >= VAST) duw = vrij_water(plas, p);
	if (vast_t >= VAST) {
		stand.afduwen = duw;
		boeg = ruimte(plas, p, wind + KRUIS_R) >= ruimte(plas, p, wind - KRUIS_R) ? 1.0 : -1.0;
		if (vast_t >= VAST + DUWT) vast_t = 0.0;
		haalt_vaart = wendt = false;
		return wind + boeg * deg_to_rad(60.0);
	}
	if (haalt_vaart) {
		boeg = twa >= 0.0 ? 1.0 : -1.0;
		doel = wind + boeg * deg_to_rad(80.0);
	}
	return doel;
}

void Schipper::trim(const EnvState& env, double doel) {
	const double twa = wrapf(boot.psi - env.wind_from, -GD_PI, GD_PI), fout = wrapf(doel - boot.psi, -GD_PI, GD_PI), vol = haalt_vaart ? 0.3 : wendt ? 0.6 : 0.75;
	stand.roer = clampf(1.6 * fout - 0.9 * boot.r, -vol, vol) * (boot.u < -0.05 ? -1.0 : 1.0);
	const double schijn = absf(rad_to_deg(boot.schijn_hoek));
	stand.schoot = clampf((schijn - 22.0) / 125.0, 0.04, 1.0);
	stand.fokkenschoot = clampf((schijn - 18.0) / 110.0, 0.06, 1.0);
	stand.zwaard = schijn < 120.0 ? 1.0 : 0.4;
	stand.bak = false;
	if (haalt_vaart && absf(twa) < deg_to_rad(70.0)) {
		stand.schoot = 1.0;
		stand.fokkenschoot = 0.12;
		stand.bak = absf(twa) < deg_to_rad(40.0);
	} else if (env.wind_speed > HARD && fout * twa > 0.0 && absf(twa) < deg_to_rad(75.0)) {      // vieren tot de boeg meekomt
		stand.schoot = lerpf(stand.schoot, 0.9, smoothstep(deg_to_rad(4.0), deg_to_rad(16.0), absf(fout)));
	}
}

void Schipper::stap(EnvState& env, const LakeData* plas, const std::vector<Buur>& buren, double dt) {
	if (!punten.empty()) trim(env, stuurt = doelkoers(env, plas, dt));
	boot.stap(stand, env, plas, buren, dt);
}

}  // namespace boten
