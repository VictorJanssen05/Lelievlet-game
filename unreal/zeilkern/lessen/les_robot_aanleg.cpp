// De robot bij een steiger en bij een drenkeling: langzaam aankomen op de goede lijn.
#include "les_robot.h"

namespace lessen {

static constexpr double TE_DICHT = 9.0;      // m onder de steiger
static constexpr double ROER = 0.47;

double LesRobot::aanleg(const Vaart& w) {
	if (w.o.lagerwal()) return lagerwal(w);
	if (w.o.tekst_uit("manier") == "opschieter") return opschieter(w);
	const Vector2 mik = w.o.doel() - Vector2(0.0, BOEG + 0.2);
	if (fase != 2 && w.s.p.y > w.o.doel().y - TE_DICHT && absf(w.s.p.x - w.o.doel().x) < w.o.getal_uit("lengte", STEIGER) * 0.5 + 6.0) weg = true;
	if (weg && w.s.p.y < w.o.doel().y - 2.2 * TE_DICHT) weg = false;
	if (weg) return opnieuw(w, w.o.doel());
	const double naar = aanloop(w, mik);
	if (!std::isnan(naar)) return naar;
	regel(w, clampf(0.28 + 0.075 * w.s.p.distance_to(mik), 0.3, 1.3));
	if (w.o.tot_steiger(w.s) < 2.2) {      // klein boogje de wind in
		schoten(w, 1.0, 1.0, 2.0);
		return houd(w, signf(w.s.rel) * 20.0);
	}
	return op_lijn(w, mik);
}

/// Te dicht onder de steiger om nog overstag te gaan: afvallen, een stuk terug en opnieuw aankomen.
double LesRobot::opnieuw(const Vaart& w, const Vector2& doel) {
	const LesStand& s = w.s;
	wend = 0.0;
	kant = signf(s.rel);
	if (s.hoek < 50.0 && s.u < 0.5) {      // hij ligt stil: met de fok bak draait de punt weg
		schoten(w, 1.0, 0.2, 2.0);
		w.inp["jib_mode"] = "bak";
		return kant * ROER * (s.u >= -0.02 ? 1.0 : -1.0);
	}
	trim(w);
	return houd(w, kant * 130.0);
}

/// Zorgt dat we schuin onder het doel komen, zo dat het aan de wind te halen is met ruimte om langzaam te varen. NAN = we
/// liggen op die lijn (fase 2).
double LesRobot::aanloop(const Vaart& w, const Vector2& mik) {
	const LesStand& s = w.s;
	const double b = s.peiling(mik), ver = s.p.distance_to(mik);
	if (fase == 2) {
		if (!((absf(b) < 46.0 && ver > 5.0) || s.p.y > mik.y + 1.8 || absf(b) > 105.0)) return NAN;
		fase = 1;
	}
	if (wend == 0.0 && b * s.rel > 0.0 && absf(b) > 55.0 && absf(b) < 86.0 && s.hoek < 88.0 && ver < 36.0) {
		fase = 2;
		return NAN;
	}
	if (wend == 0.0 && absf(b) >= 86.0) return ga(w, mik + Vector2((s.p.x != mik.x ? signf(s.p.x - mik.x) : 1.0) * 22.0, -11.0));      // te hoog: eerst eronder komen
	return ga(w, mik);
}

/// Wie langzaam vaart, verlijert: iets hoger sturen dan het doel.
double LesRobot::op_lijn(const Vaart& w, const Vector2& mik) { return houd(w, signf(w.s.rel) * clampf(absf(w.s.peiling(mik)) - 9.0, 49.0, 75.0)); }

/// Met halve wind langs, op het laatst hard de wind in draaien en uitglijden.
double LesRobot::opschieter(const Vaart& w) {
	const LesStand& s = w.s;
	const Vector2 doel = w.o.doel();
	const double naast = doel.x - s.p.x;
	const double k = fase != 0 ? kant : absf(naast) > 10.0 ? signf(naast) : signf(s.rel);
	const Vector2 draai = doel - Vector2(k * 4.0, BOEG + w.o.getal_uit("uitglij", 5.0));
	if (fase == 0 && s.rel * k < 0.0) return ga(w, draai);      // we varen er nog vandaan
	if (fase == 0) {
		if (!(absf(s.p.x - draai.x) < 1.5 || (s.p.x - draai.x) * k > 0.0)) {
			if (s.u < 1.6) trim(w);
			if (s.u > 1.35) schoten(w, 1.0, 1.0);
			return houd(w, clampf(s.peiling(draai), -115.0, 115.0));
		}
		fase = 1;
		kant = k;
	}
	schoten(w, 1.0, 1.0, 2.0);
	return houd(w, clampf(s.peiling(doel), -25.0, 25.0));
}

/// Bovenwinds zeilen strijken, daarna op de wind naar de wal drijven.
double LesRobot::lagerwal(const Vaart& w) {
	const LesStand& s = w.s;
	const Vector2 doel = w.o.doel(), hoog = doel + Vector2(0.0, 22.0);
	if (fase == 0) {
		if (!(absf(s.p.x - hoog.x) < 4.0 && s.p.y > doel.y + 14.0)) return ga(w, hoog);
		fase = 1;
	}
	w.inp["main_hoist"] = 0.0;
	if (s.groot_op > 0.05) {
		schoten(w, 1.0, 1.0, 2.0);
		return houd(w, signf(s.rel) * 40.0);
	}
	w.inp["jib_hoist"] = 0.0;
	if (w.o.tot_steiger(s) < 4.0) return houd(w, signf(s.rel) * 90.0);      // opdraaien, dwars op de wind naar de wal drijven
	const double voor = w.o.getal_uit("lengte", STEIGER) < 10.0 ? signf(s.rel) * 6.0 : 0.0;      // na het opdraaien schuif je nog door
	return houd(w, clampf(s.peiling(doel + Vector2(-voor, 3.0)), -180.0, 180.0));
}

/// Man over boord: afvallen tot voor de wind, oploeven, en aan de wind met losse zeilen naar de drenkeling.
double LesRobot::drenkeling(const Vaart& w) {
	const LesStand& s = w.s;
	const Vector2 hier = w.o.doel(), naast = hier - Vector2(0.0, 1.8);      // iets onder hem: dan ligt hij aan loef
	if (fase == 0) {
		kant = signf(s.rel);
		schoten(w, 0.9, 0.9, 2.0);
		if (s.p.y < hier.y - 13.0) fase = 1;
		return houd(w, kant * 160.0);
	}
	if (fase == 1 && wend == 0.0 && t > 30.0 && s.p.distance_to(naast) < 9.0 && s.u > 0.8) {      // te hard langs hem: nog een rondje
		fase = 0;
		t = 0.0;
	}
	if (s.hoek > 100.0 && fase == 1 && wend == 0.0) {      // oploeven over dezelfde boeg, niet gijpen
		trim(w);
		return houd(w, kant * 60.0);
	}
	const double naar = aanloop(w, naast);
	if (!std::isnan(naar)) return naar;
	regel(w, clampf(0.12 + 0.065 * s.p.distance_to(naast), 0.35, 1.3));
	return op_lijn(w, naast);
}

}  // namespace lessen
