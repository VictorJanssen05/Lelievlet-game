// Uitleg staat in anker.h.
#include "anker.h"

#include "trossen.h"

namespace boten {

static constexpr double G = 9.81;
static constexpr double KG = 139.0;                 // van het model: inhoud maal 7850 kg/m3
static constexpr double KETTING_N = 3.8 * 0.87 * G;      // N per m onder water: ketting van 13 mm, 3,8 kg/m
// Aannames, gewone waarden voor een stokloos anker in de modder en het zand van een plas:
static constexpr double HOUD = 22.0, SLEEP = 0.7;   // keer zijn gewicht: goed ingegraven, en als het alleen over de bodem glijdt. Je moet er echt aan kunnen hangen, ook met vol gas (Victor, 2026-12-30)
static constexpr double KETTING_WRIJF = 0.7;        // keer het gewicht van de ketting die op de bodem ligt
static constexpr double STEIL = 0.70;               // rad: trekt de ketting zo schuin omhoog, dan houden de vloeien niets meer. Zo houdt het bij 3, 5 en 7 keer de diepte aan ketting 51, 71 en 80 procent; de vuistregel uit ankertabellen is 53, 77 en 91
static constexpr double GRAAF = 1.0;                // m schuiven tot het anker vastzit
static constexpr double LANG = 5.0, KORTST = 12.0, ERBIJ = 5.0;      // keer de hoogte tot de kluis; m; en m per druk op de knop
static constexpr double VAL = 1.6, UITLOOP = 0.8, HAAL = 0.2;        // m/s: het anker valt aan de rem, de ketting loopt uit, en de lier haalt op
static constexpr double LIER_N = 12000.0;           // N: harder kan de lier niet trekken; dan wacht hij
static constexpr double REM = 20000.0, LOOPT = 4.0; // N: trekt het schip harder, dan slipt de rem van de lier en loopt er ketting uit, hooguit zo snel (m/s); zo staat een zwaar schip niet met een klap stil
static constexpr double DEMP = 2500.0, DEMP_STRAK = 15000.0;      // Ns/m: de ketting moet door het water en de modder; staat hij strak, dan veert het schip niet terug
static constexpr double TE_HARD = 1.0e7;            // N: de ketting staat kaarsrecht

Anker::Boog Anker::boog(double lang, double hoog, double ver) {
	Boog b;
	if (lang <= hoog || ver <= lang - hoog) {      // hij hangt recht omlaag, de rest ligt op een hoopje
		b.top = minf(lang, hoog);
		b.ligt = maxf(lang - hoog, 0.0);
		return b;
	}
	const double w = KETTING_N, vol = w * (lang * lang - hoog * hoog) / (2.0 * hoog);      // N: dan komt de laatste schakel net los van de bodem
	const auto plat = [&](double n) { return n / w * std::acosh(1.0 + w * hoog / n); };
	if (ver <= plat(vol)) {
		double a = 1e-3, e = vol;
		for (int i = 0; i < 50; i++) {
			const double m = 0.5 * (a + e);
			(lang - std::sqrt(hoog * hoog + 2.0 * hoog * m / w) + plat(m) < ver ? a : e) = m;
		}
		b.trek = e;
		b.top = std::sqrt(hoog * hoog + 2.0 * hoog * e / w);
		b.ligt = maxf(lang - b.top, 0.0);
		return b;
	}
	const double recht = std::sqrt(lang * lang - hoog * hoog), rek = recht / ver;      // sinh(u) / u = rek
	if (rek < 1.0 + 1e-9) {
		b.trek = TE_HARD;
		b.top = b.trek * hoog / recht / w + 0.5 * lang;
		b.hoek = std::atan2(hoog, recht);
		return b;
	}
	double a = 1e-6, e = 20.0;
	for (int i = 0; i < 50; i++) {
		const double m = 0.5 * (a + e);
		(std::sinh(m) / m < rek ? a : e) = m;
	}
	b.trek = minf(w * ver / (2.0 * e), TE_HARD);
	const double onder = maxf(0.5 * (hoog / std::tanh(e) - lang), 0.0);      // m van het laagste punt van de kettinglijn tot het anker
	b.top = onder + lang;
	b.hoek = std::atan2(onder * w, b.trek);
	return b;
}

Vector2 Anker::langs(const Boog& b, double m) {
	if (b.trek < 1.0) return Vector2(0.0, minf(m, b.top));
	const double k = b.trek / KETTING_N, s = maxf(b.top - m, 0.0), t = b.top / k, u = s / k;
	return Vector2(k * (std::asinh(t) - std::asinh(u)) + maxf(m - b.top, 0.0), k * (std::sqrt(1.0 + t * t) - std::sqrt(1.0 + u * u)));
}

double Anker::houdt(const Boog& b) const {
	const double vlak = clampf(1.0 - b.hoek / STEIL, 0.0, 1.0);
	return KG * G * (SLEEP + (HOUD - SLEEP) * ingraven * vlak) + KETTING_WRIJF * KETTING_N * b.ligt;
}

std::string Anker::wissel() {
	if (fase == ZAKT || fase == LIGT) {
		fase = HAALT;
		return "Anker op";
	}
	doel = 0.0;      // hoeveel ketting erbij hoort, blijkt als het anker de bodem raakt
	fase = ZAKT;
	return "Anker zakt";
}

std::string Anker::vier() {
	if (fase == OP) return wissel();
	if (doel >= MEEST) return "Alle ketting is uit";
	doel = minf((fase == HAALT ? ketting : maxf(doel, ketting)) + ERBIJ, MEEST);
	fase = ZAKT;
	return "Ketting erbij";
}

void Anker::neem(const Anker& a) {
	const double k = ketting, l = lier;
	const bool verder = uit() && absf(a.ketting - k) < 0.5;
	*this = a;
	ketting_was = verder ? k : ketting;
	lier_was = verder ? l : lier;
	ingraven = grond ? 1.0 : 0.0;
}

Vector3 Anker::stap(WachtschipPhysics& s, double diepte, double dt) {
	trek = 0.0;
	ketting_was = ketting;
	lier_was = lier;
	krabt = maxf(krabt - krabt * dt * 2.0, 0.0);
	if (fase == OP) return Vector3();
	const Vector3 uit(KLUIS[0], KLUIS[1], KLUIS[2]), k = Trossen::stand(s.yaw, s.pitch, s.roll) * uit + s.pos + Vector3(0.0, s.heave, 0.0);
	const Vector2 hier(k.x, k.z);
	if (!grond) bodem = diepte;
	hoogte = maxf(bodem + k.y, 0.3);
	if (fase == ZAKT) {
		ketting += (grond ? UITLOOP : VAL) * dt;
		if (!grond && ketting >= hoogte) {
			grond = true;
			ingraven = 0.0;
			plek = hier;
		}
		if (grond) {
			doel = clampf(maxf(doel, maxf(LANG * hoogte, KORTST)), 0.0, MEEST);
			ketting = maxf(ketting, minf(std::hypot(plek.distance_to(hier), hoogte) + 0.3, ketting + LOOPT * dt));      // het schip vaart nog: het trekt de ketting zelf naar buiten
		}
		if (grond && ketting >= doel) {
			ketting = doel;
			fase = LIGT;
		}
	}
	Boog b;
	if (grond) {
		double ver = plek.distance_to(hier);
		b = boog(ketting, hoogte, ver);
		if (b.trek > REM && houdt(b) > REM && fase != HAALT && ketting < MEEST) {
			double a = ketting, e = minf(ketting + LOOPT * dt, MEEST);
			if (boog(e, hoogte, ver).trek > REM) a = e;
			for (int i = 0; i < 30; i++) {
				const double m = 0.5 * (a + e);
				(boog(m, hoogte, ver).trek > REM ? a : e) = m;
			}
			ketting = e;
			doel = maxf(doel, ketting);
			b = boog(ketting, hoogte, ver);
		}
		if (b.trek > houdt(b)) {      // het anker schuift mee tot het weer net houdt
			double a = 0.0, e = ver;
			for (int i = 0; i < 30; i++) {
				const double m = 0.5 * (a + e);
				const Boog q = boog(ketting, hoogte, m);
				(q.trek > houdt(q) ? e : a) = m;
			}
			const double weg = ver - a;
			plek += (hier - plek) * (weg / ver);
			b = boog(ketting, hoogte, a);
			ingraven = clampf(ingraven + (b.hoek < 0.5 * STEIL ? weg : -weg) / GRAAF, 0.0, 1.0);
			krabt = minf(krabt + weg * 2.0, 5.0);
			ver = a;
		}
	}
	if (fase == HAALT) {
		if (!grond || b.trek < LIER_N) ketting = maxf(ketting - HAAL * dt, 0.0);
		if (grond && ketting <= hoogte + 0.05) grond = false;      // recht op en neer: het breekt uit
		if (ketting <= 0.0) {
			fase = OP;
			doel = krabt = 0.0;
		}
	}
	lier += (ketting - ketting_was) / WIEL;
	const Vector2 d = plek - hier;
	const double l = d.length();
	if (!grond || b.trek <= 0.0 || l < 1e-3) return Vector3();
	const Vector3 f3 = s.forward(), s3 = s.starboard(), v = f3 * (s.u - s.r * uit.z) + s3 * (s.v + s.r * uit.x);
	const double rx = d.x / l, rz = d.y / l;
	trek = clampf(b.trek - (DEMP + DEMP_STRAK * minf(b.trek / REM, 1.0)) * (v.x * rx + v.z * rz), 0.0, houdt(b));
	const double fx = trek * (rx * f3.x + rz * f3.z), fy = trek * (rx * s3.x + rz * s3.z);
	return Vector3(fx, fy, uit.x * fy - uit.z * fx);
}

}  // namespace boten
