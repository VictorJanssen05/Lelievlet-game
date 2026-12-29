// Uitleg staat in omleiding.h. De lijn is een strak touw om schijven: rechte stukken die de palen raken, met bogen ertussen. Hij glijdt zonder
// wrijving om de paal, dus aan allebei de einden trekt hij even hard.
#include "omleiding.h"

#include <cmath>

namespace boten {

namespace {
constexpr double KORT = 0.3, DIK = 0.8;          // m: een vorm die korter en dunner is dan dit is een paal
constexpr double ZELFDE = 0.25;                  // m: deze paal hadden we al
constexpr double DIKTE = 0.01;                   // m, het touw zelf
constexpr double SPELING = 0.002;                // m die de lijn in de paal mag steken, anders haakt hij om en om vast en los
constexpr double EIGEN = 0.05;                   // m: zo dicht bij een eind is het de paal waar de lijn aan vastzit
constexpr double KIJK = 6.0, OPNIEUW = 3.0;      // m om de lijn heen waar we palen onthouden, en zoveel verder zoeken we opnieuw
constexpr double SPRONG = 2.0;                   // m in een stap: de boot is ergens anders neergezet
constexpr size_t HOOGSTENS = 8;                  // bochten in een lijn
constexpr int RONDES = 12;                       // zo vaak per stap kan er iets veranderen
constexpr int BOOG = 3;                          // knikken in beeld voor een halve slag
}  // namespace

void Palen::erbij(const Vector2& a, const Vector2& b, double r) {
	const double lang = a.distance_to(b);
	const Vector2 m = (a + b) * 0.5;
	if (lang < KORT && r < DIK) erbij(m.x, m.y, r + lang * 0.5, 1e9);
}

void Palen::erbij(double x, double z, double r, double top) {
	for (const Paal& p : lijst) if (std::hypot(p.x - x, p.z - z) < ZELFDE) return;
	lijst.push_back({x, z, r + DIKTE, top});
}

/// Het rechte stuk dat allebei de schijven raakt, elk aan zijn eigen kant. Een eind van de lijn is een schijf zonder straal.
Omleiding::Stuk Omleiding::raak(const Bocht& van, const Bocht& naar) {
	const double dx = naar.paal.x - van.paal.x, dz = naar.paal.z - van.paal.z, ver = std::hypot(dx, dz);
	const double van_r = van.kant * van.paal.r, naar_r = naar.kant * naar.paal.r, opzij = naar_r - van_r;
	Stuk s;
	s.koers = std::atan2(dz, dx) - (ver > 1e-9 ? std::asin(clampf(opzij / ver, -1.0, 1.0)) : 0.0);
	s.lang = std::sqrt(maxf(0.0, ver * ver - opzij * opzij));
	const double c = std::cos(s.koers), z = std::sin(s.koers);
	s.p = {van.paal.x + z * van_r, van.paal.z - c * van_r};
	s.q = {naar.paal.x + z * naar_r, naar.paal.z - c * naar_r};
	return s;
}

std::vector<Omleiding::Stuk> Omleiding::span(const Punt& a, const Punt& b) const {
	std::vector<Stuk> uit;
	Bocht vorige{{a.x, a.z, 0.0}, 0.0, 0.0};
	for (const Bocht& h : om) {
		uit.push_back(raak(vorige, h));
		vorige = h;
	}
	uit.push_back(raak(vorige, {{b.x, b.z, 0.0}, 0.0, 0.0}));
	return uit;
}

void Omleiding::zoek(const Palen& palen, const Punt& a, const Punt& b) {
	const auto ver = [](const Punt& p, const Punt& q) { return std::hypot(p.x - q.x, p.z - q.z); };
	if (begonnen && ver(a, gezocht_a) < OPNIEUW && ver(b, gezocht_b) < OPNIEUW) return;
	gezocht_a = a;
	gezocht_b = b;
	double x0 = minf(a.x, b.x), x1 = maxf(a.x, b.x), z0 = minf(a.z, b.z), z1 = maxf(a.z, b.z);
	for (const Bocht& h : om) x0 = minf(x0, h.paal.x), x1 = maxf(x1, h.paal.x), z0 = minf(z0, h.paal.z), z1 = maxf(z1, h.paal.z);
	dichtbij.clear();
	for (const Palen::Paal& p : palen.lijst) if (p.x > x0 - KIJK && p.x < x1 + KIJK && p.z > z0 - KIJK && p.z < z1 + KIJK) dichtbij.push_back(p);
}

/// Werkt de hoeken bij. Draait de lijn een paal niet meer om, dan is hij daar vrij; geeft ja als dat zo is.
bool Omleiding::laat_los(const std::vector<Stuk>& nu) {
	size_t vrij = om.size();
	double minst = 0.0;
	for (size_t i = 0; i < om.size(); i++) {
		const double hoek = om[i].kant * (nu[i + 1].koers - nu[i].koers);
		om[i].hoek += wrapf(hoek - om[i].hoek, -GD_PI, GD_PI);      // bij wat hij al om de paal lag
		if (om[i].hoek < minst) minst = om[i].hoek, vrij = i;
	}
	if (vrij == om.size()) return false;
	om.erase(om.begin() + static_cast<std::ptrdiff_t>(vrij));
	was.clear();      // de stukken zijn anders; vergelijk in deze stap alleen nog met waar hij nu ligt
	return true;
}

/// Steekt een recht stuk nu in een paal, of ging hij er in deze stap helemaal overheen? Dan komt daar een bocht bij.
bool Omleiding::haak(const std::vector<Stuk>& nu, const Vector3& a, const Vector3& b) {
	if (om.size() >= HOOGSTENS) return false;
	double heel = 0.0, tot = 0.0;
	for (const Stuk& s : nu) heel += s.lang;
	const auto naast = [](const Stuk& s, const Palen::Paal& p, double& langs) {      // m opzij van de lijn, en m erlangs
		const double c = std::cos(s.koers), z = std::sin(s.koers), dx = p.x - s.p.x, dz = p.z - s.p.z;
		langs = c * dx + z * dz;
		return c * dz - z * dx;
	};
	for (size_t i = 0; i < nu.size(); tot += nu[i++].lang) {
		for (const Palen::Paal& p : dichtbij) {
			const auto is = [&](const Bocht& h) { return h.paal.x == p.x && h.paal.z == p.z; };
			if ((i > 0 && is(om[i - 1])) || (i < om.size() && is(om[i]))) continue;
			if (std::hypot(p.x - a.x, p.z - a.z) < p.r + EIGEN || std::hypot(p.x - b.x, p.z - b.z) < p.r + EIGEN) continue;
			double langs = 0.0, toen_langs = 0.0;
			const double opzij = naast(nu[i], p, langs), toen = i < was.size() ? naast(was[i], p, toen_langs) : opzij;
			bool raakt = absf(opzij) < p.r - SPELING && langs > 0.0 && langs < nu[i].lang;
			if (!raakt && toen * opzij < 0.0) {
				const double f = toen / (toen - opzij), hier = lerpf(toen_langs, langs, f);      // waar op de lijn, toen hij over het midden ging
				raakt = hier > 0.0 && hier < lerpf(was[i].lang, nu[i].lang, f);
			}
			if (!raakt || lerpf(a.y, b.y, (tot + clampf(langs, 0.0, nu[i].lang)) / maxf(heel, 1e-6)) > p.top) continue;      // hij gaat eroverheen
			om.insert(om.begin() + static_cast<std::ptrdiff_t>(i), Bocht{p, toen < 0.0 ? -1.0 : 1.0, 0.0});
			was.clear();
			return true;
		}
	}
	return false;
}

Omleiding::Pad Omleiding::volg(const Palen* palen, const Vector3& a, const Vector3& b) {
	const Vector3 recht = b - a;
	const double ver = recht.length();
	const Punt pa{a.x, a.z}, pb{b.x, b.z};
	if (palen) {
		if (begonnen && maxf(std::hypot(pa.x - was_a.x, pa.z - was_a.z), std::hypot(pb.x - was_b.x, pb.z - was_b.z)) > SPRONG) vergeet();
		zoek(*palen, pa, pb);
		if (!om.empty() || !dichtbij.empty()) {
			std::vector<Stuk> nu = span(pa, pb);
			for (int i = 0; i < RONDES && (laat_los(nu) || haak(nu, a, b)); i++) nu = span(pa, pb);
			was.swap(nu);
		} else was.clear();
		was_a = pa;
		was_b = pb;
		begonnen = true;
	}
	Pad uit;
	uit.lang = ver;
	uit.vlak = std::hypot(recht.x, recht.z);
	if (om.empty()) {
		uit.bij_a = recht / maxf(ver, 1e-3);
		uit.bij_b = uit.bij_a * -1.0;
		return uit;
	}
	double vlak = 0.0;
	for (const Stuk& s : was) vlak += s.lang;
	for (const Bocht& h : om) vlak += maxf(h.hoek, 0.0) * h.paal.r;
	const double hoog = b.y - a.y, lang = maxf(std::hypot(vlak, hoog), 1e-3), f = vlak / lang;      // hij loopt over de hele lengte even schuin
	uit.lang = lang;
	uit.vlak = vlak;
	uit.bij_a = Vector3(std::cos(was.front().koers) * f, hoog / lang, std::sin(was.front().koers) * f);
	uit.bij_b = Vector3(-std::cos(was.back().koers) * f, -hoog / lang, -std::sin(was.back().koers) * f);
	return uit;
}

int Omleiding::stukken(const Bocht& h) { return 1 + static_cast<int>(std::ceil(maxf(h.hoek, 0.0) / GD_PI * BOOG)); }

int Omleiding::extra() const {
	int uit = 0;
	for (const Bocht& h : om) uit += stukken(h);
	return uit;
}

std::vector<Vector3> Omleiding::punten(const Vector3& a, const Vector3& b, int n) const {
	std::vector<Vector3> uit;
	const int bochten = static_cast<int>(om.size());
	if (bochten == 0 || n < 2 * bochten + 1) {
		for (int i = 0; i <= n; i++) uit.push_back(a.lerp(b, static_cast<double>(i) / n));
		return uit;
	}
	const std::vector<Stuk> nu = span({a.x, a.z}, {b.x, b.z});
	// eerst elke bocht zijn stukjes, zolang elk recht stuk er een overhoudt; de rest gaat naar het langste stuk
	std::vector<int> recht(nu.size(), 1), boog(om.size(), 1);
	int over = n - 2 * bochten - 1;
	for (bool nog = true; nog && over > 0;) {
		nog = false;
		for (size_t i = 0; i < om.size() && over > 0; i++) if (boog[i] < stukken(om[i])) boog[i]++, over--, nog = true;
	}
	for (; over > 0; over--) {
		size_t langst = 0;
		for (size_t i = 1; i < nu.size(); i++) if (nu[i].lang / recht[i] > nu[langst].lang / recht[langst]) langst = i;
		recht[langst]++;
	}
	std::vector<double> tot;      // m langs de lijn, voor de hoogte
	double m = 0.0;
	const auto erbij = [&](double x, double z) {
		uit.push_back(Vector3(x, 0.0, z));
		tot.push_back(m);
	};
	erbij(nu[0].p.x, nu[0].p.z);
	for (size_t i = 0; i < nu.size(); i++) {
		const Stuk& s = nu[i];
		for (int k = 1; k <= recht[i]; k++) {
			m += s.lang / recht[i];
			const double f = static_cast<double>(k) / recht[i];
			erbij(lerpf(s.p.x, s.q.x, f), lerpf(s.p.z, s.q.z, f));
		}
		if (i == om.size()) break;
		const Bocht& h = om[i];
		// de knikken liggen net buiten de paal, zodat de stukjes ertussen hem raken en er niet doorheen gaan
		const double hoek = maxf(h.hoek, 0.0), stap = boog[i] > 1 ? hoek / (boog[i] - 1) : 0.0, ruim = h.paal.r / maxf(std::cos(minf(stap * 0.5, 1.0)), 0.5), begin = m;
		for (int k = 1; k <= boog[i]; k++) {
			const bool eind = k == boog[i];
			const double tot_hier = eind ? hoek : stap * (k - 0.5), koers = s.koers + h.kant * tot_hier, r = eind ? h.paal.r : ruim;
			m = begin + tot_hier * h.paal.r;
			erbij(h.paal.x + std::sin(koers) * h.kant * r, h.paal.z - std::cos(koers) * h.kant * r);
		}
	}
	for (size_t i = 0; i < uit.size(); i++) uit[i].y = lerpf(a.y, b.y, tot[i] / maxf(m, 1e-6));
	uit.front() = a;
	uit.back() = b;
	return uit;
}

std::vector<Vector3> Omleiding::andersom(const Vector3& b, const Vector3& a, int n) const {
	const std::vector<Vector3> uit = punten(a, b, n);
	return {uit.rbegin(), uit.rend()};
}

}  // namespace boten
