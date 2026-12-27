// De kant van de speler: berichten verwerken, de klok, en de standen van de anderen (scripts/net/net_client.gd).
#include "klant.h"

namespace net {

namespace {
constexpr double WACHT = 8.0;                 // s op een antwoord
constexpr double PEIL_ELKE = 0.5, PEIL_BEGIN = 0.05;
constexpr size_t PEILINGEN = 12, ONTHOUD = 24;
constexpr double DOORVAREN = 0.6;             // s: langer raden we niet waar iemand heen vaart
constexpr double SPRONG = 12.0;               // m tussen twee standen: hij is ergens anders neergelegd
constexpr double PI_ = Schrijver::PI_;

double tussen(double a, double b, double f) { return a + (b - a) * f; }
double draai(double a, double b, double f) { return a + std::remainder(b - a, 2.0 * PI_) * f; }
}

void vaar_door(BootStaat& b, double s) {
	b.x += b.vx * s;
	b.z += b.vz * s;
	b.yaw += b.draai * s;
}

void vaar_door(MotorStaat& m, double s) {
	m.x += m.vx * s;
	m.z += m.vz * s;
}

Staat meng(const Staat& a, const Staat& b, double f) {
	Staat u = b;
	u.t = tussen(a.t, b.t, f);
	const BootStaat &p = a.boot, &q = b.boot;
	if (std::hypot(q.x - p.x, q.z - p.z) < SPRONG) {
		u.boot.x = tussen(p.x, q.x, f);
		u.boot.y = tussen(p.y, q.y, f);
		u.boot.z = tussen(p.z, q.z, f);
		u.boot.yaw = draai(p.yaw, q.yaw, f);
		u.boot.duik = draai(p.duik, q.duik, f);
		u.boot.helling = draai(p.helling, q.helling, f);
		u.boot.giek = tussen(p.giek, q.giek, f);
		u.boot.fok = tussen(p.fok, q.fok, f);
		u.boot.roer = tussen(p.roer, q.roer, f);
		u.boot.mast = tussen(p.mast, q.mast, f);
	}
	if (a.te_voet && b.te_voet && a.loper.dek == b.loper.dek && std::hypot(b.loper.x - a.loper.x, b.loper.z - a.loper.z) < SPRONG) {
		u.loper.x = tussen(a.loper.x, b.loper.x, f);
		u.loper.y = tussen(a.loper.y, b.loper.y, f);
		u.loper.z = tussen(a.loper.z, b.loper.z, f);
		u.loper.koers = draai(a.loper.koers, b.loper.koers, f);
		u.loper.vaart = tussen(a.loper.vaart, b.loper.vaart, f);
		u.loper.buk = tussen(a.loper.buk, b.loper.buk, f);
	}
	if (a.heeft_kar && b.heeft_kar && std::hypot(b.kar.a - a.kar.a, b.kar.d - a.kar.d) < SPRONG) {
		u.kar.a = tussen(a.kar.a, b.kar.a, f);
		u.kar.d = tussen(a.kar.d, b.kar.d, f);
		u.kar.hoek = draai(a.kar.hoek, b.kar.hoek, f);
	}
	const MotorStaat &m = a.vaartuig, &n = b.vaartuig;
	if (a.motor >= 0 && a.motor == b.motor && std::hypot(n.x - m.x, n.z - m.z) < SPRONG) {
		MotorStaat& w = u.vaartuig;
		w.x = tussen(m.x, n.x, f);
		w.y = tussen(m.y, n.y, f);
		w.z = tussen(m.z, n.z, f);
		const auto as = [f](const double* van, const double* naar, double* uit) {
			double l = 0.0;
			for (int i = 0; i < 3; i++) {
				uit[i] = tussen(van[i], naar[i], f);
				l += uit[i] * uit[i];
			}
			for (int i = 0; i < 3; i++) uit[i] /= std::sqrt(std::max(l, 1e-9));
		};
		as(m.ax, n.ax, w.ax);
		as(m.ay, n.ay, w.ay);
		for (int i = 0; i < 8; i++) w.w[i] = std::fabs(n.w[i] - m.w[i]) < PI_ ? tussen(m.w[i], n.w[i], f) : n.w[i];
	}
	return u;
}

bool Klant::verbind(const std::string& ip, int poort, const Hallo& h, double nu) {
	stop();
	hallo = h;
	poort_ = poort;
	waarom.clear();
	geweigerd = false;
	welkom = {};
	spelers.clear();
	vaartuigen.clear();
	sluizen.clear();
	kar = {};
	wedloop = {};
	standen.clear();
	passen.clear();
	pas_was.clear();
	pas_t = 0.0;
	peilingen.clear();
	meldingen.clear();
	begonnen = laatst = vorig_nu = nu;
	peil_t = stuur_t = 0.0;
	if (!lijn.verbind(ip, poort)) {
		waarom = "Dit adres is niet te bereiken.";
		return false;
	}
	stand = VERBINDEN;
	return true;
}

void Klant::stop() {
	lijn.sluit();
	stand = UIT;
}

void Klant::op(const std::string& reden) {
	if (stand == UIT) return;
	if (waarom.empty()) waarom = reden;
	stop();
}

void Klant::wens(const Wens& w) {
	if (stand == BINNEN) lijn.stuur(1, pak_wens(w), true);
}

void Klant::stuur(const Staat& s, double nu) {
	if (stand != BINNEN || !klok_klaar() || nu < stuur_t) return;
	stuur_t = std::max(stuur_t + STAND_ELKE, nu);
	Schrijver b;
	b.u8(STAAT);
	pak(b, s);
	lijn.stuur(1, b.b, false);
}

void Klant::verder(double nu) {
	if (stand == UIT) return;
	for (const Gebeurtenis& g : lijn.haal()) {
		if (g.soort == Gebeurtenis::ERBIJ) lijn.stuur(1, pak_hallo(hallo), true);
		else if (g.soort == Gebeurtenis::BERICHT) bericht(g.data, nu);
		else return op(stand == BINNEN ? "De verbinding met het spel is weg." : "Dit spel geeft geen antwoord.");
		if (stand == UIT) return;
	}
	if (stand == VERBINDEN && nu - begonnen > WACHT) return op("Dit spel geeft geen antwoord. Zitten jullie op dezelfde wifi?");
	if (stand != BINNEN) return;
	if (nu >= peil_t) {
		peil_t = nu + (peilingen.size() < 5 ? PEIL_BEGIN : PEIL_ELKE);
		Schrijver s;
		lijn.stuur(1, s.u8(PEIL).f64(nu).b, false);
	}
	stel_klok(nu - vorig_nu);
	vorig_nu = nu;
}

/// De peiling met de kortste reis klopt het best. Kleine verschillen halen we langzaam in, dan loopt het water gewoon door.
void Klant::stel_klok(double dt) {
	if (peilingen.empty()) return;
	const Peiling* beste = &peilingen.front();
	for (const Peiling& p : peilingen) if (p.heen < beste->heen) beste = &p;
	rtt = beste->heen;
	const double fout = beste->verschil - verschil;
	verschil += std::fabs(fout) > 0.5 || peilingen.size() < 5 ? fout : std::clamp(fout, -0.05 * dt, 0.05 * dt);
}

void Klant::bericht(const Bytes& b, double nu) {
	laatst = nu;
	switch (b[0]) {
		case WELKOM:
			if (!lees_welkom(b, welkom)) return op("Dit spel is van een andere versie.");
			stand = BINNEN;
			break;
		case WEIGER:
			waarom = lees_zin(b);
			geweigerd = true;
			return op("Je kunt hier nu niet meedoen.");
		case SPELERS:
			if (std::vector<Speler> s; lees_spelers(b, s)) {
				spelers = s;
				spelers_versie++;
				std::erase_if(standen, [&](const auto& i) { return !zoek(i.first); });
				std::erase_if(passen, [&](const auto& i) { return !zoek(i.first); });
			}
			break;
		case WIND:
			if (Wind w; lees_wind(b, w)) {
				welkom.wind = w;
				wind_versie++;
			}
			break;
		case WEDLOOP:
			if (Wedloop w; lees_wedloop(b, w)) {
				wedloop = w;
				wedloop_versie++;
			}
			break;
		case VAARTUIGEN:
			if (std::vector<Vaartuig> v; lees_vaartuigen(b, v)) {
				vaartuigen = v;
				vaartuigen_versie++;
			}
			break;
		case SLUIZEN:
			if (std::vector<Sluisstand> v; lees_sluizen(b, v)) {
				sluizen = v;
				sluizen_versie++;
			}
			break;
		case KAR:
			if (Kar k; lees_kar(b, k)) {
				kar = k;
				kar_versie++;
			}
			break;
		case PAS_VAN: {
			Pas p;
			if (int id = 0; lees_pas(b, id, p) && zoek(id)) passen[id] = {p, ++pas_nr};
			break;
		}
		case MELDING:
			if (const std::string z = lees_zin(b); !z.empty() && meldingen.size() < 20) meldingen.push_back(z);
			break;
		case PEIL: {
			Lezer l(b);
			l.u8();
			const double toen = l.f64(), daar = l.f64();
			if (!l.goed || toen > nu || nu - toen > 5.0) break;
			peilingen.push_back({nu - toen, daar + (nu - toen) * 0.5 - nu});
			if (peilingen.size() > PEILINGEN) peilingen.pop_front();
			break;
		}
		case STANDEN: {
			Lezer l(b);
			l.u8();
			for (int n = l.u8(); n > 0; n--) {
				const int id = l.u8();
				Staat s;
				if (!lees(l, s)) return;
				if (id == welkom.id || !zoek(id)) continue;
				std::deque<Staat>& rij = standen[id];
				if (!rij.empty() && s.t <= rij.back().t) continue;
				rij.push_back(s);
				if (rij.size() > ONTHOUD) rij.pop_front();
			}
			break;
		}
		default: break;
	}
}

const Speler* Klant::zoek(int id) const {
	for (const Speler& s : spelers) if (s.id == id) return &s;
	return nullptr;
}

bool Klant::toen(int id, double t, Staat& uit) const {
	const auto i = standen.find(id);
	if (i == standen.end() || i->second.empty()) return false;
	const std::deque<Staat>& rij = i->second;
	if (t >= rij.back().t) return nu(id, t, uit);
	uit = rij.front();
	for (size_t k = rij.size() - 1; k > 0; k--) {
		if (rij[k - 1].t > t) continue;
		uit = meng(rij[k - 1], rij[k], (t - rij[k - 1].t) / (rij[k].t - rij[k - 1].t));
		break;
	}
	return true;
}

bool Klant::nu(int id, double t, Staat& uit) const {
	const auto i = standen.find(id);
	if (i == standen.end() || i->second.empty()) return false;
	uit = i->second.back();
	const double s = std::clamp(t - uit.t, 0.0, DOORVAREN);
	vaar_door(uit.boot, s);
	if (uit.motor >= 0) vaar_door(uit.vaartuig, s);
	return true;
}

}  // namespace net
