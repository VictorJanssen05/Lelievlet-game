// Botsen op zich, zonder water: behoud van stoot, wie er opzij gaat, geen veer, en nergens doorheen.  test_botsing
#include <cstdio>
#include <string>

#include "botsing.h"

using namespace boten;
using namespace zeil;

static int fout = 0;
static void meld(bool goed, const std::string& wat, double a, double b = 0.0) {
	fout += goed ? 0 : 1;
	std::printf("%s %s: %.4f %.4f\n", goed ? "[GOED]" : "[FOUT]", wat.c_str(), a, b);
}

static const Romprand RIB = {{{-0.61, 0.0}, {0.99, 0.0}}, 0.7}, SCHIP = bolle_rand({{-11.7, -1.6}, {-11.7, 1.6}, {-10.0, 1.95}, {8.0, 1.95}, {11.0, 0.9}, {11.7, 0.1}, {11.7, -0.1}, {11.0, -0.9}, {8.0, -1.95}, {-10.0, -1.95}});
static const Massa LICHT{175.0, 175.0, 95.0}, ZWAAR{47000.0, 80000.0, 2.5e6};
constexpr double DT = 1.0 / 60.0;

struct Proef {
	std::vector<Lichaam> l;
	std::vector<Muur> muren;
	std::vector<Vector2> duw;      // N op elke boot
	double klap = 0.0;
	Lichaam& erbij(const Romprand& r, const Massa& m, Vector2 p, double koers, Vector2 v) {
		Lichaam b;
		b.rand = &r;
		b.massa = m;
		b.naar = p;
		b.koers = koers;
		b.vaart = v;
		l.push_back(b);
		duw.push_back(Vector2());
		return l.back();
	}
	void stap() {
		for (size_t i = 0; i < l.size(); i++) {
			Lichaam& b = l[i];
			if (b.zwaar()) b.vaart += duw[i] * (DT / b.massa.langs);
			b.van = b.naar;
			b.koers_van = b.koers;
			b.naar += b.vaart * DT;
			b.koers += b.draait * DT;
			b.d_vaart = b.d_plek = Vector2();
			b.d_draait = b.d_koers = 0.0;
			b.muren = muren;
		}
		for (const Raak& r : bots(l, DT)) klap = maxf(klap, r.vn);
		for (Lichaam& b : l) {
			b.vaart += b.d_vaart;
			b.naar += b.d_plek;
			b.draait += b.d_draait;
			b.koers += b.d_koers;
			if (b.lijnen > 0.0) b.vaart = Vector2(), b.draait = 0.0;
		}
	}
};

int main() {
	{      // de RIB vol gas recht in de zij van het schip
		Proef p;
		p.erbij(SCHIP, ZWAAR, Vector2(1500.0, 0.0), 0.0, Vector2());
		p.erbij(RIB, LICHT, Vector2(1501.0, 8.0), -GD_PI * 0.5, Vector2(0.0, -12.0));
		double terug = 0.0, diep = 9.0;
		for (int i = 0; i < 180; i++) {
			p.stap();
			terug = maxf(terug, p.l[1].vaart.y);
			diep = minf(diep, p.l[1].naar.y - p.l[0].naar.y - 1.69 - 1.95);
		}
		meld(p.l[0].vaart.length() < 0.03 && p.l[0].naar.y > -0.1, "RIB met 12 m/s tegen 45 ton: het schip gaat (m/s, m)", p.l[0].vaart.length(), p.l[0].naar.y);
		meld(terug < 0.05 && diep > -0.02, "de RIB veert niet terug en steekt er niet in (m/s, m)", terug, diep);
		meld(p.klap > 11.9, "de klap is zo hard als hij voer (m/s)", p.klap);
		const double voor = 175.0 * -12.0, na = 175.0 * getal(p.l[1].vaart.y) + 80000.0 * getal(p.l[0].vaart.y);
		meld(absf(na / voor - 1.0) < 0.02, "de stoot blijft gelijk (N s)", voor, na);
	}
	{      // andersom: het schip vaart tegen een stilliggende RIB
		Proef p;
		p.erbij(SCHIP, ZWAAR, Vector2(), 0.0, Vector2(2.0, 0.0));
		p.erbij(RIB, LICHT, Vector2(14.0, 0.05), GD_PI * 0.5, Vector2());
		double terug = 0.0;
		for (int i = 0; i < 120; i++) p.stap(), terug = maxf(terug, p.l[1].vaart.length());
		meld(p.l[0].vaart.x > 1.98 && terug < 2.3, "schip duwt een RIB voor zich uit (m/s schip, RIB)", p.l[0].vaart.x, terug);
	}
	for (const double v : {5.0, 12.0, 36.0}) {      // een smalle plank
		Proef p;
		p.muren.push_back({Vector2(0.0, -10.0), Vector2(0.0, 10.0), 0.05});
		p.erbij(RIB, LICHT, Vector2(-9.0, 0.0), 0.0, Vector2(v, 0.0));
		double ver = -99.0, terug = 0.0;
		for (int i = 0; i < 180; i++) p.stap(), ver = maxf(ver, p.l[0].naar.x + 1.69), terug = minf(terug, p.l[0].vaart.x);
		meld(ver < -0.03 && ver > -0.2 && terug > -0.05, "RIB met " + std::to_string(static_cast<int>(v)) + " m/s stopt op een plank van 10 cm (m, m/s terug)", ver, terug);
	}
	{      // langszij blijven liggen terwijl je ertegenaan duwt
		Proef p;
		p.erbij(SCHIP, ZWAAR, Vector2(), 0.0, Vector2());
		p.erbij(RIB, LICHT, Vector2(-0.19, 2.7), 0.0, Vector2(0.0, -0.3));
		p.duw[1] = Vector2(0.0, -400.0);
		double tril = 0.0;
		for (int i = 0; i < 600; i++) {
			p.stap();
			if (i > 120) tril = maxf(tril, absf(p.l[1].draait) + absf(p.l[1].vaart.x));
		}
		meld(tril < 0.02 && absf(p.l[1].naar.y - p.l[0].naar.y - 2.65) < 0.02, "langszij: stil en strak ertegen (m/s, m)", tril, p.l[1].naar.y - p.l[0].naar.y);
		meld(absf(getal(p.l[0].vaart.y) + 400.0 * 10.0 / 80000.0) < 0.012, "en het schip komt langzaam mee (m/s)", p.l[0].vaart.y);
	}
	{      // klem tussen schip en kade
		Proef p;
		p.muren.push_back({Vector2(-30.0, 10.0), Vector2(30.0, 10.0), 0.3});
		p.erbij(RIB, LICHT, Vector2(0.0, 7.0), 0.0, Vector2());
		p.erbij(SCHIP, ZWAAR, Vector2(0.0, 2.0), 0.0, Vector2(0.0, 0.8));
		for (int i = 0; i < 600; i++) p.stap();
		meld(p.l[0].naar.y < 9.05 && p.l[0].naar.y - p.l[1].naar.y > 2.5, "RIB klem tussen schip en kade (m)", p.l[0].naar.y, p.l[0].naar.y - p.l[1].naar.y);
	}
	{      // landvasten: duwen helpt niet, een schip wel
		Proef p;
		p.erbij(RIB, LICHT, Vector2(), 0.0, Vector2()).lijnen = 2700.0;
		p.erbij(RIB, LICHT, Vector2(0.0, 1.41), 0.0, Vector2());
		p.duw[1] = Vector2(0.0, -1000.0);
		for (int i = 0; i < 600; i++) p.stap();
		meld(absf(p.l[0].naar.y) < 0.001, "vast aan de lijnen, zacht geduwd (m)", p.l[0].naar.y);
		p.l[1].naar = Vector2(0.0, 50.0);
		p.erbij(SCHIP, ZWAAR, Vector2(0.0, 5.0), 0.0, Vector2(0.0, -1.0));
		for (int i = 0; i < 300; i++) p.stap();
		meld(p.l[0].naar.y < -0.3 && p.l[2].naar.y - p.l[0].naar.y > 2.6, "vast aan de lijnen, door een schip geduwd (m)", p.l[0].naar.y, p.l[2].naar.y - p.l[0].naar.y);
	}
	{      // begint half in een muur: rustig eruit, zonder vaart
		Proef p;
		p.muren.push_back({Vector2(-5.0, 0.0), Vector2(5.0, 0.0), 0.6});
		p.erbij(RIB, LICHT, Vector2(0.0, 0.5), 0.0, Vector2());
		for (int i = 0; i < 120; i++) p.stap();
		meld(absf(getal(p.l[0].naar.y) - 1.3) < 0.02 && p.l[0].vaart.length() < 0.01, "uit een steiger geschoven (m, m/s)", p.l[0].naar.y, p.l[0].vaart.length());
	}
	return fout;
}
