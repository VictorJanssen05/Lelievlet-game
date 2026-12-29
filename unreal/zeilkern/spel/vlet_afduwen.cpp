// Afduwen: de bemanning zet met armen, benen of de pikhaak de boot weg van wat er naast ligt, een steiger, de wal of een andere boot.
// Ze duwen recht van de kant af. Stuur je daarbij, dan lopen ze naar voren of naar achteren, zodat de boeg die kant op draait: zo kom je ook
// aan lager wal weg. Een andere boot krijgt dezelfde duw terug, dus je duwt vooral de lichtste weg.
#include "botser.h"
#include "helling.h"

namespace vletspel {

using boten::Lichaam;

namespace {
constexpr double MAN = 0.5 * BoatPhysics::AFDUW_N;      // N die een mens volhoudt
constexpr double REIK = 2.0;                     // m van het boord waar je met de pikhaak nog bij kunt
constexpr double ONDIEP = 2.0;                   // m: zo ver voor de wal staat de pikhaak al op de bodem
constexpr double TEMPO = 1.5;                    // m/s, sneller loopt een duwer niet mee
constexpr double TRAAG = 1.0;                    // m/s, harder langs iets op varen: dan kun je niet duwen
constexpr double LOPEN = 0.6;                    // deel van de halve bootlengte dat ze naar voren of achteren kunnen
constexpr double WACHT = 1.0;                    // s
constexpr double STAPJE = 0.25;                  // m tussen twee plekken langs het boord
constexpr double LIGT = 0.25, RUSTIG = 0.25;       // m en m/s: zo lig je ergens tegenaan

struct Plek { Vector2 p, n; double ruimte = 1e9; int ander = -1; };      // op het boord, n ernaartoe

double kruis(const Vector2& a, const Vector2& b) { return a.x * b.y - a.y * b.x; }
Vector2 draai(const Vector2& p, double h) { return Vector2(p.x * std::cos(h) - p.y * std::sin(h), p.x * std::sin(h) + p.y * std::cos(h)); }

/// Van q naar het dichtste punt van een lijnstuk.
Vector2 naar_lijn(const Vector2& q, const Vector2& a, const Vector2& b) {
	const Vector2 d = b - a;
	const double l2 = d.dot(d);
	return a + d * (l2 > 1e-12 ? clampf((q - a).dot(d) / l2, 0.0, 1.0) : 0.0) - q;
}
}  // namespace

/// Alle plekken langs het boord vanwaar je iets kunt raken, en daarvan de beste om de boot met stuur (-1..1, + = naar stuurboord) te draaien.
bool VletSpel::Binnen::Botser::zoek_kant(size_t ik, double stuur, double reik, Kant& uit) const {
	const Lichaam& l = alle[ik].l;
	const std::vector<Vector2>& rand = l.rand->punten;
	std::vector<Plek> plekken;
	double dichtst = 1e9;
	Vector2 kant;
	const auto kijk = [&](const Vector2& q, Vector2 d, double rond, int ander) {
		const double ver = d.length(), ruimte = ver - rond - l.rand->rond;
		if (ver < 1e-6 || ruimte > reik) return;
		d = d / ver;
		if (d.dot(q + d * ver - l.naar) < 0.0) d = d * -1.0;      // hij zit er een paar centimeter in
		plekken.push_back({q + d * l.rand->rond, d, ruimte, ander});
		if (ruimte < dichtst) dichtst = ruimte, kant = d;
	};
	for (size_t i = 0; i < rand.size(); i++) {
		const Vector2 a = l.naar + draai(rand[i], l.koers), b2 = l.naar + draai(rand[(i + 1) % rand.size()], l.koers), d = b2 - a;
		const int stukken = std::max(1, static_cast<int>(std::ceil(d.length() / STAPJE)));
		for (int k = 0; k < stukken; k++) {
			const Vector2 q = a + d * (static_cast<double>(k) / stukken);
			for (const boten::Muur& m : l.muren) kijk(q, naar_lijn(q, m.a, m.b), m.r, -1);
			for (size_t o = 0; o < alle.size(); o++) {
				const Lichaam& w = alle[o].l;
				if (o == ik || w.naar.distance_to(q) > w.rand->ver() + l.rand->rond + reik) continue;
				const std::vector<Vector2>& r = w.rand->punten;
				Vector2 beste(1e6, 0.0);
				for (size_t j = 0; j < r.size(); j++) {
					const Vector2 naar = naar_lijn(q, w.naar + draai(r[j], w.koers), w.naar + draai(r[(j + 1) % r.size()], w.koers));
					if (naar.length() < beste.length()) beste = naar;
				}
				kijk(q, beste, w.rand->rond, static_cast<int>(o));
			}
			const double land = b.plas.land_sdf(q.x, q.y);
			if (land > -reik - ONDIEP - l.rand->rond) kijk(q, b.plas.land_grad(q.x, q.y) * maxf(0.01, -land), land < -ONDIEP ? ONDIEP : maxf(0.0, -land), -1);
		}
	}
	const double wil = stuur * LOPEN * l.rand->ver();      // m naast het midden, + = de boeg naar stuurboord
	double beste = 1e9;
	for (const Plek& p : plekken) {
		if (p.n.dot(kant) < 0.5) continue;      // aan de andere kant ligt ook iets
		const double mis = absf(kruis(p.p - l.naar, p.n * -1.0) - wil) + 0.2 * p.ruimte;
		if (mis >= beste) continue;
		beste = mis;
		uit = {p.p, p.n, p.ruimte, p.ander};
	}
	return beste < 1e9;
}

/// De snelheid van een punt van deze boot.
static Vector2 snelheid(const Lichaam& l, const Vector2& p) {
	const Vector2 r = p - l.naar;
	return l.vaart + l.d_vaart + Vector2(-r.y, r.x) * (l.draait + l.d_draait);
}

/// Een stoot (N s) op dit punt.
static void geef(Lichaam& l, const Vector2& p, const Vector2& stoot) {
	if (!l.los()) return;
	const Vector2 f(std::cos(l.koers), std::sin(l.koers)), s(-f.y, f.x);
	l.d_vaart += f * (stoot.dot(f) / l.massa.langs) + s * (stoot.dot(s) / l.massa.dwars);
	l.d_draait += kruis(p - l.naar, stoot) / l.massa.draai;
}

/// Voor het botsen: kan de boot waar je in zit zich afduwen, en doet hij dat?
void VletSpel::Binnen::Botser::zet_af() {
	duwt = false;
	const bool motor = b.aan_stuur >= 0;
	int ik = -1;
	for (size_t i = 0; i < alle.size() && ik < 0; i++) if (motor ? alle[i].motor == b.aan_stuur : i == 0 && !b.te_voet && !b.helling->droog()) ik = static_cast<int>(i);
	const bool mag = ik >= 0 && alle[static_cast<size_t>(ik)].l.los() && (motor || (b.vast == 0 && b.landvasten.empty() && !b.vlet.flooded));
	Kant kant;
	if (!mag || (duw <= 0.0 && !motor)) return void(stil_t = 0.0);
	const size_t nr = static_cast<size_t>(ik);
	Lichaam& l = alle[nr].l;
	const double vaart = l.vaart.length();
	const bool ligt = duw > 0.0 || (vaart < RUSTIG && zoek_kant(nr, 0.0, LIGT, kant));
	stil_t = ligt ? stil_t + STAP : 0.0;
	if (duw <= 0.0 || vaart > TRAAG || !zoek_kant(nr, clampf(duw_stuur, -1.0, 1.0), REIK, kant)) return;
	const double mensen = motor ? 1.0 : 2.0;      // de stuurman blijft aan het roer; in een motorboot sta je er alleen voor
	Lichaam* ander = kant.ander >= 0 ? &alle[static_cast<size_t>(kant.ander)].l : nullptr;
	const double weg = -kant.n.dot(snelheid(l, kant.punt) - (ander ? snelheid(*ander, kant.punt) : Vector2()));
	const double kracht = minf(duw, 1.0) * mensen * MAN * clampf(1.0 - weg / TEMPO, 0.0, 1.0);
	geef(l, kant.punt, kant.n * (-kracht * STAP));
	if (ander) geef(*ander, kant.punt, kant.n * (kracht * STAP));
	duwt = true;
}

/// Van de knop van de grootschoot of de fok naar duwen, en dat blijft hij tot je loslaat. Lig je al ergens tegenaan, dan meteen; hield je hem
/// al vast toen je aankwam, dan pas na een tel, want wie aanlegt viert vaak net zijn schoot.
double VletSpel::Binnen::Botser::knop(double hoeveel, double stuur, double dt) {
	const BoatPhysics& v = b.vlet;
	const bool kan = v.afduw_t > 0.0 && std::hypot(v.u, v.v) < TRAAG && b.vast == 0 && b.landvasten.empty();
	if (hoeveel < 0.1) afduwen = false, wacht = 0.0;
	else if (!afduwen) {
		if (!vastgehouden) wacht = kan ? WACHT : 0.0;
		wacht = kan ? wacht + dt : 0.0;
		afduwen = wacht > WACHT;
	}
	vastgehouden = hoeveel >= 0.1;
	if (!afduwen) return 0.0;
	duw = hoeveel;
	duw_stuur = stuur;
	return hoeveel;
}

}  // namespace vletspel
