// Uitleg staat in zijlijnen.h.
#include "zijlijnen.h"

namespace boten {

namespace {
constexpr double EA = 2.0e4;                 // N, rekstijfheid: hetzelfde touw als de sleeplijn van de Baldur
constexpr double DEMP = 1500.0;              // N per m/s, nooit meer dan de veerkracht zelf
constexpr double KORT = 0.5;                 // m touw dat er altijd staat
constexpr double HAAL_V = 0.25, HAAL_F = 200.0;      // m/s waarmee je een lijn inhaalt, en N die je er met de hand op krijgt
constexpr double STRAK = 0.5, HOOGSTENS = 20.0;      // s allemaal strak, of zo lang ingehaald: dan worden ze belegd
constexpr double WEG = 3.0;                  // m te ver: teruggezet; breken doen ze niet
}

double Zijlijnen::tussen(const Lijn& l, const Ligt2& a, const Ligt2& b, Vector2& vlak) {
	vlak = b.op(Vector2(l.b.x, l.b.z)) - a.op(Vector2(l.a.x, l.a.z));
	return std::hypot(vlak.length(), l.b.y - l.a.y);
}

void Zijlijnen::leg(const Ligt2& a, const Ligt2& b) {
	belegd = false;
	strak_t = haal_t = 0.0;
	Vector2 vlak;
	for (int i = 0; i < aantal; i++) {
		Lijn& l = lijn[i];
		l.d = tussen(l, a, b, vlak);
		l.lang = maxf(KORT, l.d);
		l.f = 0.0;
		l.trekt = Vector2();
	}
}

bool Zijlijnen::stap(const Ligt2& a, const Ligt2& b, double dt) {
	bool strak = true;
	for (int i = 0; i < aantal; i++) {
		Lijn& l = lijn[i];
		Vector2 vlak;
		const double d = tussen(l, a, b, vlak);
		if (d > l.lang + WEG) return false;
		if (!belegd && l.f < HAAL_F) l.lang = maxf(KORT, minf(l.lang, d) - HAAL_V * dt);
		const double veer = maxf(0.0, EA / l.lang * (d - l.lang));
		l.f = veer + clampf(DEMP * (d - l.d) / dt, -veer, veer);
		l.d = d;
		l.trekt = vlak * (l.f / maxf(d, 1e-6));
		strak = strak && l.f > 0.5 * HAAL_F;
	}
	if (belegd) return true;
	haal_t += dt;
	strak_t = strak ? strak_t + dt : 0.0;
	belegd = strak_t > STRAK || haal_t > HOOGSTENS;
	return true;
}

}  // namespace boten
