// Uitleg staat in botsing.h. De aanpak is die van bekende spelrekenaars (Box2D): bolle vormen, hooguit twee raakpunten per paar, en de stoten
// een paar keer rondrekenen tot alles klopt.
#include "botsing.h"

#include <algorithm>

namespace boten {

using namespace zeil;

namespace {
constexpr double STUK = 0.2;             // m die een boot hooguit beweegt voor we weer kijken
constexpr int STUKKEN = 10, RONDES = 30, KLEM = 300;      // KLEM: rondes als een boot klem zit tussen iets zwaars en de wal
constexpr double WRIJVING = 0.15;        // natte stootranden en wrijfhout langs glad hout of een begroeide muur
constexpr double SPELING = 0.003;        // m die ze in elkaar mogen, dan blijft het raakpunt bestaan
constexpr double UIT_ELKAAR = 3.0;       // m/s waarmee boten die al in elkaar steken uit elkaar schuiven
constexpr double MARGE = 0.02;           // m

double kruis(const Vector2& a, const Vector2& b) { return a.x * b.y - a.y * b.x; }

/// Een vorm op de kaart.
struct Vorm {
	std::vector<Vector2> p;
	double r = 0.0;
	Vector2 laag, hoog;      // de rechthoek eromheen
	void meet() {
		laag = hoog = p[0];
		for (const Vector2& q : p) laag = Vector2(minf(laag.x, q.x), minf(laag.y, q.y)), hoog = Vector2(maxf(hoog.x, q.x), maxf(hoog.y, q.y));
		laag = laag - Vector2(r, r);
		hoog += Vector2(r, r);
	}
	bool bij(const Vorm& o, double ruim) const { return laag.x < o.hoog.x + ruim && o.laag.x < hoog.x + ruim && laag.y < o.hoog.y + ruim && o.laag.y < hoog.y + ruim; }
};

struct Punt { Vector2 plek; double tussen; };
struct Raakvlak { Vector2 n; int aantal = 0; Punt punt[2]; };      // n van a naar b

Vector2 buiten(const Vorm& v, size_t i) {
	const Vector2 d = v.p[(i + 1) % v.p.size()] - v.p[i];
	const double l = d.length();
	return l > 1e-9 ? Vector2(d.y, -d.x) / l : Vector2();
}

/// Langs welke zijde van a zit b er het verst vandaan?
double tussenruimte(const Vorm& a, const Vorm& b, size_t& zijde) {
	double beste = -GD_INF;
	for (size_t i = 0; i < a.p.size() && a.p.size() > 1; i++) {
		const Vector2 n = buiten(a, i);
		double diep = GD_INF;
		for (const Vector2& q : b.p) diep = minf(diep, n.dot(q - a.p[i]));
		if (diep > beste) beste = diep, zijde = i;
	}
	return beste;
}

/// Waar op een lijnstuk zit het punt het dichtst bij, 0..1.
double deel(const Vector2& q, const Vector2& a, const Vector2& b) {
	const Vector2 d = b - a;
	const double l2 = d.dot(d);
	return l2 > 1e-12 ? clampf((q - a).dot(d) / l2, 0.0, 1.0) : 0.0;
}

Raakvlak raakvlak(const Vorm& a, const Vorm& b, double marge) {
	Raakvlak uit;
	size_t za = 0, zb = 0;
	const double ta = tussenruimte(a, b, za), tb = tussenruimte(b, a, zb), rond = a.r + b.r;
	if (maxf(ta, tb) > rond + marge) return uit;
	const bool om = tb > ta + 1e-4;
	const Vorm &vast = om ? b : a, &los = om ? a : b;
	const size_t z = om ? zb : za;
	const Vector2 v1 = vast.p[z], v2 = vast.p[(z + 1) % vast.p.size()], n = buiten(vast, z);
	// de zijde van de ander die er het meest recht tegenover staat
	Vector2 w1 = los.p[0], w2 = los.p[0];
	double recht = GD_INF;
	for (size_t i = 0; i < los.p.size() && los.p.size() > 1; i++) {
		const double c = buiten(los, i).dot(n);
		if (c < recht) recht = c, w1 = los.p[i], w2 = los.p[(i + 1) % los.p.size()];
	}
	const auto klaar = [&](const Vector2& naar, const Vector2& op_vast, const Vector2& op_los, double ruimte) {
		const Vector2 m = (op_vast + naar * vast.r + op_los - naar * los.r) * 0.5;
		uit.n = om ? -naar : naar;
		uit.punt[uit.aantal++] = {m, ruimte};
	};
	if (maxf(ta, tb) > 1e-3) {      // de hoeken zitten het dichtst bij elkaar
		double beste = GD_INF;
		Vector2 pv, pl;
		bool hoek = false;
		const auto kijk = [&](const Vector2& op_vast, const Vector2& op_los, bool is_hoek) {
			const double d = op_vast.distance_to(op_los);
			if (d < beste - 1e-9) beste = d, pv = op_vast, pl = op_los, hoek = is_hoek;
		};
		for (const Vector2& w : {w1, w2}) {
			const double t = deel(w, v1, v2);
			kijk(v1 + (v2 - v1) * t, w, t <= 0.0 || t >= 1.0);
		}
		for (const Vector2& v : {v1, v2}) {
			const double t = deel(v, w1, w2);
			kijk(v, w1 + (w2 - w1) * t, true);
		}
		if (hoek) {
			if (beste <= rond + marge) klaar((pl - pv) / beste, pv, pl, beste - rond);
			return uit;
		}
	}
	const double lang = v1.distance_to(v2);
	const Vector2 langs = (v2 - v1) / lang;
	double s1 = (w1 - v1).dot(langs), s2 = (w2 - v1).dot(langs);
	if (s1 > s2) std::swap(s1, s2), std::swap(w1, w2);
	if (s2 - s1 < 1e-6 && n.dot(w2 - w1) < 0.0) w1 = w2;      // hij steekt er recht op: de punt telt
	const auto op = [&](double s) { return s2 - s1 < 1e-6 ? w1 : w1 + (w2 - w1) * clampf((s - s1) / (s2 - s1), 0.0, 1.0); };
	const double van = clampf(s1, 0.0, lang), tot = clampf(s2, 0.0, lang);
	const Vector2 e[2] = {op(van), op(tot)};
	for (int i = 0; i < (e[0].distance_to(e[1]) < 0.01 ? 1 : 2); i++) {
		const double diep = n.dot(e[i] - v1);
		if (diep - rond <= marge) klaar(n, e[i] - n * diep, e[i], diep - rond);
	}
	return uit;
}

/// Een boot onderweg, met wat een stoot van 1 N s met hem doet.
struct Loop {
	Lichaam* l;
	Vorm vorm;
	std::vector<Vorm> muur;
	Vector2 plek, f, s;      // f vooruit, s naar stuurboord
	double h = 0.0, ml = 0.0, md = 0.0, i = 0.0;
	Vector2 lijn;            // wat de landvasten in dit stukje al tegenhielden
	double lijn_draai = 0.0;

	void leg() {
		f = Vector2(std::cos(h), std::sin(h));
		s = Vector2(-f.y, f.x);
		for (size_t k = 0; k < vorm.p.size(); k++) vorm.p[k] = plek + f * l->rand->punten[k].x + s * l->rand->punten[k].y;
		vorm.meet();
	}
	Vector2 vaart(const Vector2& arm) const {
		const double w = l->draait + l->d_draait;
		return l->vaart + l->d_vaart + Vector2(-w * arm.y, w * arm.x);
	}
	Vector2 licht(const Vector2& j) const { return f * (j.dot(f) * ml) + s * (j.dot(s) * md); }
	void stoot(const Vector2& arm, const Vector2& j) {
		l->d_vaart += licht(j);
		l->d_draait += kruis(arm, j) * i;
	}
	double mee(const Vector2& arm, const Vector2& n) const {
		const double k = kruis(arm, n);
		return n.dot(licht(n)) + k * k * i;
	}
	/// De landvasten houden hem op zijn plek, tot ze het niet meer houden.
	void houd(double dt) {
		if (l->lijnen <= 0.0) return;
		const double hooguit = l->lijnen * dt;
		const Vector2 v = l->vaart + l->d_vaart, wil = lijn - (f * (v.dot(f) / ml) + s * (v.dot(s) / md)), nu = wil.length() > hooguit ? wil * (hooguit / wil.length()) : wil;
		l->d_vaart += licht(nu - lijn);
		lijn = nu;
		const double arm = 0.5 * l->rand->ver(), draai = clampf(lijn_draai - (l->draait + l->d_draait) / i, -hooguit * arm, hooguit * arm);
		l->d_draait += (draai - lijn_draai) * i;
		lijn_draai = draai;
	}
};

struct Contact {
	int a, b, muur;
	Vector2 n, punt, arm_a, arm_b;
	double tussen, voor_n, voor_t, jn = 0.0, jt = 0.0, kn = 0.0, kt = 0.0;
};
}

Romprand bolle_rand(std::vector<Vector2> p, double rond) {
	constexpr double RECHT = 0.002;      // m: een punt dat zo weinig uitsteekt mag weg
	std::sort(p.begin(), p.end(), [](const Vector2& a, const Vector2& b) { return a.x < b.x || (a.x == b.x && a.y < b.y); });
	std::vector<Vector2> h;
	const auto erbij = [&](const Vector2& q, size_t minst) {
		while (h.size() >= minst + 2) {
			const Vector2 a = h[h.size() - 2], b = h.back();
			if (kruis(b - a, q - a) > RECHT * a.distance_to(q)) break;
			h.pop_back();
		}
		h.push_back(q);
	};
	for (const Vector2& q : p) erbij(q, 0);
	const size_t onder = h.size() - 1;
	for (size_t k = p.size() - 1; k-- > 0;) erbij(p[k], onder);
	if (h.size() > 1) h.pop_back();
	return {h, rond};
}

std::vector<Raak> bots(std::vector<Lichaam>& boten, double dt) {
	std::vector<Loop> loop;
	double weg = 0.0;
	for (Lichaam& l : boten) {
		Loop o;
		o.l = &l;
		o.vorm.p.resize(l.rand->punten.size());
		o.vorm.r = l.rand->rond;
		o.plek = l.van;
		o.h = l.koers_van;
		if (l.zwaar()) o.ml = 1.0 / l.massa.langs, o.md = 1.0 / l.massa.dwars, o.i = 1.0 / l.massa.draai;
		o.leg();
		for (const Muur& m : l.muren) {
			Vorm v;
			v.p = {m.a};
			if (m.a.distance_squared_to(m.b) > 1e-6) v.p.push_back(m.b);
			v.r = m.r;
			v.meet();
			o.muur.push_back(v);
		}
		weg = maxf(weg, l.van.distance_to(l.naar) + absf(wrapf(l.koers - l.koers_van, -GD_PI, GD_PI)) * l.rand->ver());
		loop.push_back(std::move(o));
	}
	const int stukken = static_cast<int>(clampf(std::ceil(weg / STUK), 1.0, STUKKEN));
	const double h = dt / stukken, marge = MARGE + 2.0 * weg / stukken;
	std::vector<Raak> uit;
	for (int stuk = 0; stuk < stukken; stuk++) {
		std::vector<Contact> c;
		const auto zoek = [&](int a, int b, int nr, const Vorm& ander, double zacht) {
			const Loop& la = loop[static_cast<size_t>(a)];
			if (!la.vorm.bij(ander, marge)) return;
			const Raakvlak v = raakvlak(la.vorm, ander, marge);
			for (int k = 0; k < v.aantal; k++) {
				Contact q{a, b, nr, v.n, v.punt[k].plek, v.punt[k].plek - la.plek, {}, v.punt[k].tussen + zacht, 0.0, 0.0};
				const Vector2 t(-q.n.y, q.n.x);
				Vector2 vv = -la.vaart(q.arm_a);
				q.kn = la.mee(q.arm_a, q.n);
				q.kt = la.mee(q.arm_a, t);
				if (b >= 0) {
					const Loop& lb = loop[static_cast<size_t>(b)];
					q.arm_b = q.punt - lb.plek;
					vv += lb.vaart(q.arm_b);
					q.kn += lb.mee(q.arm_b, q.n);
					q.kt += lb.mee(q.arm_b, t);
				}
				q.voor_n = -vv.dot(q.n);
				q.voor_t = -vv.dot(t);
				c.push_back(q);
			}
		};
		for (int a = 0; a < static_cast<int>(boten.size()); a++) {
			const Lichaam& l = boten[static_cast<size_t>(a)];
			for (int b = a + 1; b < static_cast<int>(boten.size()); b++) {
				const Lichaam& m = boten[static_cast<size_t>(b)];
				if ((l.los() || m.los()) && !(l.ander && m.ander)) zoek(a, b, -1, loop[static_cast<size_t>(b)].vorm, 0.0);
			}
			const std::vector<Vorm>& muur = loop[static_cast<size_t>(a)].muur;
			if (l.zwaar()) for (int k = 0; k < static_cast<int>(muur.size()); k++) zoek(a, -1, k, muur[static_cast<size_t>(k)], l.zacht);
		}
		for (Loop& o : loop) o.lijn = Vector2(), o.lijn_draai = 0.0;
		bool klem = false;
		for (const Contact& q : c) if (q.muur >= 0) for (const Contact& o : c) klem = klem || (o.muur < 0 && (o.a == q.a || o.b == q.a));
		for (int ronde = 0; ronde < (klem ? KLEM : RONDES) && !c.empty(); ronde++) {
			for (Loop& o : loop) if (o.ml > 0.0) o.houd(h);
			for (Contact& q : c) {
				Loop& a = loop[static_cast<size_t>(q.a)];
				Loop* b = q.b >= 0 ? &loop[static_cast<size_t>(q.b)] : nullptr;
				const auto naar_elkaar = [&] { return a.vaart(q.arm_a) - (b ? b->vaart(q.arm_b) : Vector2()); };
				const auto geef = [&](const Vector2& j) {
					a.stoot(q.arm_a, -j);
					if (b) b->stoot(q.arm_b, j);
				};
				const double jn = maxf(0.0, q.jn + (naar_elkaar().dot(q.n) - maxf(q.tussen, 0.0) / h) / q.kn);
				geef(q.n * (jn - q.jn));
				q.jn = jn;
				const Vector2 t(-q.n.y, q.n.x);
				const double grip = jn * (b ? maxf(WRIJVING, maxf(a.l->stroef, b->l->stroef)) : WRIJVING), jt = clampf(q.jt + naar_elkaar().dot(t) / q.kt, -grip, grip);
				geef(t * (jt - q.jt));
				q.jt = jt;
			}
		}
		for (const Contact& q : c) if (q.jn > 0.0) uit.push_back({q.a, q.b, q.muur, q.punt, q.n, q.voor_n, q.voor_t, q.jn});
		// wat al in elkaar stak schuift uit elkaar, zonder er vaart van te krijgen; het lichtste gaat het verst
		std::vector<Vector2> duw(loop.size());
		std::vector<double> draai(loop.size(), 0.0);
		for (const Contact& q : c) {
			const size_t ia = static_cast<size_t>(q.a), ib = q.b >= 0 ? static_cast<size_t>(q.b) : ia;
			const double ka = boten[ia].los() ? loop[ia].mee(q.arm_a, q.n) : 0.0, kb = q.b >= 0 && boten[ib].los() ? loop[ib].mee(q.arm_b, q.n) : 0.0;
			double al = (duw[ia] + Vector2(-draai[ia] * q.arm_a.y, draai[ia] * q.arm_a.x)).dot(q.n);
			if (q.b >= 0) al -= (duw[ib] + Vector2(-draai[ib] * q.arm_b.y, draai[ib] * q.arm_b.x)).dot(q.n);
			const double diep = minf(-q.tussen - SPELING + al, UIT_ELKAAR * h);
			if (diep <= 0.0 || ka + kb <= 0.0) continue;
			const Vector2 j = q.n * (diep / (ka + kb));
			if (ka > 0.0) duw[ia] = duw[ia] - loop[ia].licht(j), draai[ia] -= kruis(q.arm_a, j) * loop[ia].i;
			if (kb > 0.0) duw[ib] += loop[ib].licht(j), draai[ib] += kruis(q.arm_b, j) * loop[ib].i;
		}
		for (size_t k = 0; k < loop.size(); k++) {
			Loop& o = loop[k];
			const Lichaam& l = *o.l;
			const double schuif = duw[k].length() + absf(draai[k]) * l.rand->ver(), deel = minf(1.0, UIT_ELKAAR * h / maxf(schuif, 1e-9));      // alle raakpunten samen
			o.l->d_plek += l.d_vaart * h + duw[k] * deel;      // apart bijhouden: zonder botsing blijft dit precies 0
			o.l->d_koers += l.d_draait * h + draai[k] * deel;
			const double t = (stuk + 1.0) / stukken;
			o.plek = l.van + (l.naar - l.van) * t + l.d_plek;
			o.h = l.koers_van + wrapf(l.koers - l.koers_van, -GD_PI, GD_PI) * t + l.d_koers;
			o.leg();
		}
	}
	return uit;
}

}  // namespace boten
