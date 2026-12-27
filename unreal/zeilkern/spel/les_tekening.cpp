// De plaatjes bij de uitleg (scripts/academy/wsa/les_tekening.gd).
#include "les_tekening.h"

#include <cmath>

namespace vletspel {

using namespace zeil;

namespace {

constexpr uint32_t WATER = 0x1F6A94FF, HOUT = 0xC99554FF, HOUT_DONKER = 0xA17743FF, ROMP = 0xFFF8ECFF, ZEIL_ROOD = 0xD8493AFF, FOK_ROOD = 0xEF7B5FFF, RAND = 0x20485FFF,
		HUID = 0xF3CDA4FF, ORANJE = 0xFF8A1FFF, MAST = 0x5B3A1CFF, ANDER = 0x7FB7FFFF, ANDER_FOK = 0xA9CEFFFF;
constexpr double RIJDT = 5.5, WACHT = 1.2;      // s per rondje

struct Vlak2 {      // omrekenen van het vak van -8..8 naar het scherm, met een draaiing
	double mx, my, k, hoek = 0.0;
	void zet(std::vector<float>& p, double x, double y) const {
		const double c = std::cos(hoek), s = std::sin(hoek);
		p.push_back(static_cast<float>(mx + (x * c - y * s) * k));
		p.push_back(static_cast<float>(my + (x * s + y * c) * k));
	}
	std::vector<float> lijst(std::initializer_list<Vector2> q) const {
		std::vector<float> p;
		for (const Vector2& a : q) zet(p, a.x, a.y);
		return p;
	}
};

struct Tekening {
	Doek& uit;
	const Variant& d;
	double x, y, b, h, t, k;

	double px(double a) const { return x + b * 0.5 + a * k; }
	double py(double a) const { return y + h * 0.5 - a * k; }
	void cirkel(double cx, double cy, double r, uint32_t kl) { uit.vlak(boog(cx, cy, r, 0.0, 360.0, 20), kl); }
	bool is(const char* wat, const char* waarde) const { return tekst(d.get(wat, "")) == waarde; }

	void windpijl() {
		const double op = y + 8.0 + 5.0 * absf(std::sin(t * 1.6));
		for (int i = -1; i <= 1; i++) {
			const float px_ = static_cast<float>(x + b - 38.0 + i * 22.0), hoog = static_cast<float>(op + (i == 0 ? 6.0 : 0.0));
			uit.lijn({px_, hoog, px_, hoog + 28.0f}, kleur::WIT, 4.0);
			uit.vlak({px_ - 7.0f, hoog + 26.0f, px_ + 7.0f, hoog + 26.0f, px_, hoog + 38.0f}, kleur::WIT);
		}
		uit.tekst(x + b - 38.0, y + 58.0, "wind", kleur::WIT, 20, 0);
	}

	void boei(double bx, double by, uint32_t kl, double r) {
		cirkel(px(bx), py(by), r * k, kleur::ACHTER);
		cirkel(px(bx), py(by), r * 0.8 * k, kl);
	}

	void zeildoek(const Vlak2& v, double mast_y, double hoek, double lang, double bolling, uint32_t kl) {
		const Vector2 r(std::sin(hoek), std::cos(hoek)), dwars(r.y, -r.x);
		std::vector<float> p;
		for (int i = 0; i <= 8; i++) {
			const double f = i / 8.0;
			const Vector2 q = Vector2(0.0, mast_y) + r * (lang * f) + dwars * (bolling * std::sin(GD_PI * f));
			v.zet(p, q.x, q.y);
		}
		uit.lijn(p, kl, 0.26 * v.k);
	}

	/// boeg = richting in het vlak (y omhoog). De zeilen staan aan lij, verder uit naarmate de wind meer van achteren komt.
	void boot(const Vector2& p, const Vector2& boeg, bool tweede) {
		const double rel = rad_to_deg(std::atan2(getal(boeg.x), getal(boeg.y)));
		const Vlak2 v{px(p.x), py(p.y), k * 1.25, deg_to_rad(rel)};      // -y = vooruit, +x = stuurboord
		std::vector<float> romp = v.lijst({{0, -2.0}, {0.55, -1.2}, {0.75, 0.0}, {0.6, 1.6}, {-0.6, 1.6}, {-0.75, 0.0}, {-0.55, -1.2}});
		uit.vlak(romp, ROMP);
		romp.push_back(romp[0]);
		romp.push_back(romp[1]);
		uit.lijn(romp, RAND, 0.14 * v.k);
		std::vector<float> man = v.lijst({{0.0, 1.05}});
		cirkel(man[0], man[1], 0.3 * v.k, HUID);
		if (!is("zeil", "neer")) {
			const double lij = rel >= 0.0 ? 1.0 : -1.0;
			const bool slap = absf(rel) < 25.0 || is("schoot", "los");      // wappert recht van de wind af
			const double hoek = slap ? deg_to_rad(minf(absf(rel), 85.0)) + 0.12 * std::sin(t * 14.0) : deg_to_rad(lerpf(8.0, 82.0, clampf((absf(rel) - 45.0) / 125.0, 0.0, 1.0)));
			zeildoek(v, -0.65, hoek * lij, 2.1, slap ? 0.0 : 0.38 * lij, tweede ? ANDER : ZEIL_ROOD);
			zeildoek(v, -1.95, hoek * lij * 0.9, 1.25, slap ? 0.0 : 0.25 * lij, tweede ? ANDER_FOK : FOK_ROOD);
		}
		const std::vector<float> mast = v.lijst({{0.0, -0.65}});
		cirkel(mast[0], mast[1], 0.18 * v.k, MAST);
		if (ja(d.get("vaan", false))) {      // het vaantje wijst naar de wind
			const Vlak2 r{px(p.x), py(p.y), k};
			const double w = std::sin(t * 3.0) * 0.12;
			uit.lijn(r.lijst({{0.0, 0.9}, {w, -1.7}}), kleur::GEEL, 0.22 * k);
			uit.vlak(r.lijst({{-0.5, -1.6}, {0.5, -1.6}, {w, -2.7}}), kleur::GEEL);
		}
	}

	/// Boot over een vloeiende lijn door de punten, met de koers van de lijn.
	void rijd(const Variant& punten, bool tweede) {
		const int n = static_cast<int>(punten.size());
		const auto punt = [&](int i) { const Variant& q = punten[clampi(i, 0, n - 1)]; return Vector2(getal(q[0]), getal(q[1])); };
		std::vector<Vector2> weg{punt(0)};
		std::vector<double> ver{0.0};
		for (int i = 0; i + 1 < n; i++) {
			const Vector2 a = punt(i), e = punt(i + 1), ta = (punt(i + 1) - punt(i - 1)) / 6.0, te = (punt(i + 2) - punt(i)) / 6.0;
			const Vector2 p1 = a + ta, p2 = e - te;
			for (int j = 1; j <= 24; j++) {
				const double f = j / 24.0, g = 1.0 - f;
				const Vector2 q = a * (g * g * g) + p1 * (3.0 * g * g * f) + p2 * (3.0 * g * f * f) + e * (f * f * f);
				ver.push_back(ver.back() + q.distance_to(weg.back()));
				weg.push_back(q);
			}
		}
		const double lang = ver.back();
		const auto op = [&](double s) {
			s = clampf(s, 0.0, lang);
			for (size_t i = 1; i < weg.size(); i++)
				if (s <= ver[i]) return weg[i - 1] + (weg[i] - weg[i - 1]) * (ver[i] > ver[i - 1] ? (s - ver[i - 1]) / (ver[i] - ver[i - 1]) : 0.0);
			return weg.back();
		};
		for (double s = 0.0; s + 0.4 < lang; s += 1.0) {      // streepjes
			const Vector2 a = op(s), e = op(s + 0.45);
			uit.lijn({static_cast<float>(px(a.x)), static_cast<float>(py(a.y)), static_cast<float>(px(e.x)), static_cast<float>(py(e.y))}, 0xFFFFFF90, 3.0);
		}
		const double f = n > 1 ? smoothstep(0.0, 1.0, clampf(fposmod(t, RIJDT + WACHT) / RIJDT, 0.0, 1.0)) : 0.0;
		Vector2 richting = (op(lang * f + 0.5) - op(lang * f - 0.5)).normalized();
		if (richting == Vector2()) richting = Vector2(1.0, 0.0);
		boot(op(lang * f), ja(d.get("achteruit", false)) && !tweede ? -richting : richting, tweede);
	}

	/// Waaier met de koersen; het rode stuk kun je niet bezeilen.
	void koersen() {
		const double mx = x + b * 0.5 - 46.0, my = y + h * 0.5 + 8.0, r = minf(b, h) * 0.37;
		struct Stuk { double van, tot; uint32_t kl; const char* naam; };
		const Stuk stukken[] = {{-42, 42, 0xD8493AFF, ""}, {42, 78, 0xE8A33AFF, "aan de wind"}, {78, 102, 0xF2D24AFF, "halve wind"}, {102, 165, 0x5FBF72FF, "ruime wind"},
				{165, 195, 0x3FA7D6FF, "voor de wind"}, {195, 258, 0x5FBF72FF, ""}, {258, 282, 0xF2D24AFF, ""}, {282, 318, 0xE8A33AFF, ""}};
		for (const Stuk& z : stukken) {
			std::vector<float> p{static_cast<float>(mx), static_cast<float>(my)};
			const std::vector<float> rand = boog(mx, my, r, z.van, z.tot, 12);
			p.insert(p.end(), rand.begin(), rand.end());
			uit.vlak(p, z.kl);
			std::vector<float> bij;
			rond(bij, mx, my, r + 12.0, (z.van + z.tot) * 0.5);
			const bool onder = z.van == 165;
			if (z.naam[0]) uit.tekst(bij[0], bij[1] - (onder ? 4.0 : 10.0), z.naam, kleur::WIT, 20, onder ? 0 : -1);
		}
		uit.tekst(mx, my - r * 0.75, "kan niet", kleur::WIT, 20, 0);
		const double hoek = deg_to_rad(100.0 + 58.0 * std::sin(t * 0.7));
		boot(Vector2((mx - x - b * 0.5) / k, -(my - y - h * 0.5) / k), Vector2(std::sin(hoek), std::cos(hoek)), false);
	}

	/// De vlet van opzij, met één onderdeel geel en knipperend.
	void zijkant(const std::string& welk) {
		uit.vak(x, y, b, h, 0x9FD0EAFF);
		const double s = minf(b, h) / 100.0;
		const Vlak2 v{x + b * 0.5, y + h * 0.5 + 6.0 * s, s};
		const uint32_t fel = std::sin(t * 5.0) > 0.0 ? kleur::GEEL : 0xFFE08AFF;
		const auto kl = [&](const char* naam, uint32_t gewoon) { return welk == naam ? fel : gewoon; };
		const double zee = v.my + 26.0 * s;
		uit.vak(x, zee, b, y + h - zee, WATER);
		uit.vlak(v.lijst({{2, 30}, {14, 30}, {10, 46}, {0, 46}}), kl("zwaard", 0x48606EFF));
		uit.vlak(v.lijst({{-41, 14}, {-36, 14}, {-35, 40}, {-43, 40}}), kl("roer", 0x8A5A2CFF));
		uit.lijn(v.lijst({{-38, 14}, {-24, 11}}), kl("roer", 0x8A5A2CFF), 2.2 * s);
		uit.vlak(v.lijst({{-37, 15}, {40, 12}, {34, 29}, {-33, 30}}), ROMP);
		uit.lijn(v.lijst({{-37, 15.5}, {40, 12.5}}), RAND, 2.0 * s);
		uit.vlak(v.lijst({{8, 4}, {8, -30}, {-17, -47}, {-31, 5}}), kl("grootzeil", ZEIL_ROOD));
		uit.vlak(v.lijst({{12, 6}, {11, -29}, {38, 9}}), kl("fok", FOK_ROOD));
		uit.lijn(v.lijst({{10, 14}, {10, -34}}), kl("mast", 0x7A4A1EFF), 3.0 * s);
		uit.lijn(v.lijst({{9, 6}, {-33, 7}}), kl("giek", 0x7A4A1EFF), 2.8 * s);
		uit.lijn(v.lijst({{-26, 8}, {-20, 18}}), kl("schoot", 0xF7F0DCFF), 1.8 * s);
		uit.lijn(v.lijst({{13, 7}, {-4, 15}}), kl("schoot", 0xF7F0DCFF), 1.8 * s);
	}

	void van_boven() {
		uit.vak(x, y, b, h, WATER);
		for (int i = 0; i < 14; i++) {      // golfjes
			const double gx = x + 12.0 + fposmod(i * 97.3 + 20.0, b - 24.0), gy = y + 12.0 + fposmod(i * 61.7 + t * 9.0, h - 18.0);
			uit.lijn(boog(gx, gy, 9.0, -63.0, 63.0, 6), 0x4FA3CB90, 2.0);
		}
		if (d.has("koersen")) {
			koersen();
			windpijl();
			return;
		}
		const auto plek = [&](const char* naam) { return Vector2(getal(d[naam][0]), getal(d[naam][1])); };
		if (d.has("vlaag")) cirkel(px(plek("vlaag").x), py(plek("vlaag").y - 0.4 * std::sin(t)), 3.0 * k, 0x08203878);
		if (d.has("geul")) {
			const double g = getal(d["geul"]);
			for (int gy = -8; gy <= 8; gy += 4) {
				boei(-g, gy, ZEIL_ROOD, 0.45);
				boei(g, gy, 0x2FA35CFF, 0.45);
			}
		}
		if (d.has("steiger")) {
			const Vector2 m = plek("steiger");
			uit.vak(px(m.x - 6.5), py(m.y + 1.1), 13.0 * k, 1.6 * k, HOUT, 4.0);
			for (int i = 0; i < 9; i++) {
				const float sx = static_cast<float>(px(m.x - 6.5 + 13.0 * (i + 0.5) / 9.0));
				uit.lijn({sx, static_cast<float>(py(m.y + 1.05)), sx, static_cast<float>(py(m.y - 0.45))}, HOUT_DONKER, 2.0);
			}
			uit.vak(px(m.x - 0.4), py(m.y - 0.5 * signf(m.y) + 0.45), 0.8 * k, 0.5 * k, ORANJE, 2.0);
		}
		if (d.has("boei")) boei(plek("boei").x, plek("boei").y, kleur::GEEL, 0.7);
		if (d.has("pop")) {
			const Vector2 p = plek("pop");
			cirkel(px(p.x), py(p.y), 0.75 * k, 0xFF7A18FF);
			cirkel(px(p.x), py(p.y), 0.36 * k, HUID);
			uit.lijn(boog(px(p.x), py(p.y), (1.1 + 0.3 * std::sin(t * 3.0)) * k, 0.0, 360.0, 24), 0xFFFFFF80, 2.0);
		}
		if (d.has("pad2")) rijd(d["pad2"], true);
		if (d.has("pad")) rijd(d["pad"], false);
		windpijl();
	}
};

}  // namespace

void les_tekening(Doek& uit, const Variant& d, double x, double y, double b, double h, double t) {
	Tekening q{uit, d, x, y, b, h, t, minf(b, h) / 19.0};
	if (d.has("onderdeel")) q.zijkant(tekst(d["onderdeel"]));
	else q.van_boven();
}

}  // namespace vletspel
