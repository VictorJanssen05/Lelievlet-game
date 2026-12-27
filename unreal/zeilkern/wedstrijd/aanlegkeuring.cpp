// Aanleggen en een drenkeling oppikken beoordelen.
#include "aanlegkeuring.h"

namespace wedstrijd {

void AanlegKeuring::volg(const Vector2& plek, const Vector2& boeg, double t, const Melding& meld) {
	if (!begonnen) {
		begonnen = true;
		vorige = plek;
		vorige_t = t;
		return;
	}
	const double dt = t - vorige_t;
	if (dt <= 1e-6) return;
	const double v = plek.distance_to(vorige) / dt;
	vorige = plek;
	vorige_t = t;
	vaart = lerpf(vaart, v, clampf(dt * 6.0, 0.0, 1.0));
	if (fase == KLAAR) return;
	if (vak.soort == Poort::DRENKELING) drenkeling(plek, boeg, t, meld);
	else aanleg(plek, boeg, dt, t, meld);
}

bool AanlegKeuring::is_van_mij(const std::string& waartegen, const Vector2& punt) const {
	return vak.soort == Poort::AANLEG && waartegen == "steiger" && vak.heeft_steiger && afstand_lijnstuk(punt, vak.steiger.a, vak.steiger.b) - vak.steiger.r < 1.5;
}

void AanlegKeuring::klap(double hard, const Melding& meld) {
	if (fase == KLAAR) return;
	hardste = maxf(hardste, hard);
	if (raak < 0.0) raak = maxf(vaart, hard);
	if (hard >= GEEL) {
		harde++;
		meld("hard", "Au, dat was hard! Haal eerder de vaart eruit.");
	} else if (hard >= GROEN) {
		meld("let_op", "Flinke tik tegen de steiger.");
	} else {
		meld("goed", "Zacht tegen de steiger. Netjes!");
	}
}

int AanlegKeuring::sterren() const {
	if (fase != KLAAR) return 0;
	const double v = maxf(aankomst, 0.0);
	int s = v < GROEN ? 3 : v < GEEL ? 2 : 1;
	if (vak.soort == Poort::AANLEG) {
		if (scheef > vak.max_hoek) s--;
		if (harde > 0) s = 1;
	}
	return clampi(s, 1, 3);
}

std::string AanlegKeuring::tip() const {
	if (sterren() == 3 || sterren() == 0) return "";
	if (vak.soort == Poort::DRENKELING) return "Lig bijna stil als je de drenkeling oppikt.";
	if (harde == 0 && aankomst < GROEN) return "Leg de boot recht langs de steiger.";
	return vak.wal == "hoger" ? "Laat eerder de zeilen los en draai in de wind, dan lig je stil bij de steiger."
			: vak.wal == "lager" ? "Laat ver voor de steiger de zeilen los en drijf er rustig naartoe."
								 : "Laat eerder de zeilen los, dan kom je zacht aan.";
}

void AanlegKeuring::aanleg(const Vector2& plek, const Vector2& boeg, double dt, double t, const Melding& meld) {
	const Vector2 bij = plek - vak.midden;
	const double uit = bij.dot(vak.normaal), half = vak.lengte * 0.5 + 0.3;
	const double voor = (plek + boeg * HALF_LANG - vak.midden).dot(vak.richting), achter = (plek - boeg * HALF_LANG - vak.midden).dot(vak.richting);
	const bool lang_goed = absf(voor) <= half && absf(achter) <= half, diep_goed = uit > 0.0 && uit <= vak.diepte;
	scheef = rad_to_deg(std::acos(clampf(boeg.dot(vak.richting), -1.0, 1.0)));
	if (vak.beide_kanten) scheef = minf(scheef, 180.0 - scheef);
	const bool was = binnen;
	binnen = lang_goed && diep_goed;
	if (was && !binnen && diep_goed) meld("hard", "Doorgeschoten! Draai om en probeer het nog een keer.");
	if (binnen && !was) {
		fase = IN_VAK;
		meld("goed", "Je bent er. Blijf " + std::to_string(static_cast<int>(vak.wacht)) + " tellen stil liggen.");
	}
	if (!binnen) {
		fase = ONDERWEG;
		stil_t = 0.0;
		gezegd = false;
		return;
	}
	if (vaart < 0.25) {
		if (stil_t == 0.0) stil_vaart = vaart;
		stil_t += dt;
		if (stil_t >= vak.wacht) af(t, maxf(raak, stil_vaart));
	} else {
		stil_t = 0.0;
		if (vaart >= GEEL && !gezegd) {
			gezegd = true;
			meld("let_op", "Te hard! Laat de zeilen los.");
		}
	}
}

void AanlegKeuring::drenkeling(const Vector2& plek, const Vector2& boeg, double t, const Melding& meld) {
	binnen = afstand_lijnstuk(vak.midden, plek - boeg * HALF_LANG, plek + boeg * HALF_LANG) - HALF_BREED <= vak.straal;
	if (!binnen) {
		gezegd = false;
	} else if (vaart < GEEL) {
		af(t, vaart);
	} else if (!gezegd) {
		gezegd = true;
		meld("let_op", "Te hard, je vaart hem voorbij! Kom bijna stil naast hem.");
	}
}

void AanlegKeuring::af(double t, double v) {
	fase = KLAAR;
	klaar_t = t;
	aankomst = v;
}

}  // namespace wedstrijd
