// De lijst van instellingen met hun standaard, en bewaren als een regel tekst.
#include "voorkeuren.h"

#include <algorithm>
#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <sstream>

#include "toetsen.h"

namespace vletspel {

namespace {

constexpr double KORT = 25.0;      // s dat de toetsen in beeld blijven

const VoorkeurSoort& soort(size_t i) {
	using S = VoorkeurSoort;
	static const S LIJST[VOORKEUREN] = {
		{S::SCHUIF, "kijk_snelheid", INSTEL_KIJKEN, "Snelheid van rondkijken", "Hoe snel de camera draait met de muis of de rechterstick.", 1.0, 0.4, 2.0, 0.1},
		{S::AANUIT, "kijk_omgekeerd", INSTEL_KIJKEN, "Op en neer omdraaien", "Omhoog bewegen is dan naar beneden kijken.", 0.0},
		{S::SCHUIF, "beeldhoek", INSTEL_KIJKEN, "Beeldhoek (FOV)", "Hoger: je ziet meer om je heen, maar alles lijkt verder weg.", 75.0, 60.0, 110.0, 5.0, {}, -1, "°"},
		{S::AANUIT, "trillen", INSTEL_KIJKEN, "Controller laat je voelen", "Trillen bij een botsing, een gijp of in de RIB.", 1.0},
		{S::AANUIT, "muis_sturen", INSTEL_KIJKEN, "Sturen met de muis", "Schuiven in beeld voor het roer en de schoten.", 0.0},
		{S::SCHUIF, "vol_alles", INSTEL_GELUID, "Alles", "", 1.0, 0.0, 1.0, 0.1},
		{S::SCHUIF, "vol_natuur", INSTEL_GELUID, "Wind, water en vogels", "Alles wat je buiten hoort.", 1.0, 0.0, 1.0, 0.1},
		{S::SCHUIF, "vol_motor", INSTEL_GELUID, "Motoren", "De RIB en de andere motorboten.", 1.0, 0.0, 1.0, 0.1},
		{S::SCHUIF, "vol_effect", INSTEL_GELUID, "Botsen en lopen", "", 1.0, 0.0, 1.0, 0.1},
		{S::SCHUIF, "vol_muziek", INSTEL_GELUID, "Muziek", "De radio in de botenloods.", 1.0, 0.0, 1.0, 0.1},
		{S::AANUIT, "radio", INSTEL_GELUID, "Radio in de loods", "Kan ook bij de radio zelf.", 1.0},
		{S::KEUZE, "hud", INSTEL_BEELD, "Meters in beeld", "Alles: ook je helling, je schoten en de wind aan boord (geel).", 1.0, 0.0, 1.0, 1.0, {"Rustig", "Alles"}},
		{S::KEUZE, "hints", INSTEL_BEELD, "Toetsen in beeld", "Kort: alleen als je net bent in- of uitgestapt.", 0.0, 0.0, 2.0, 1.0, {"Uit", "Kort", "Altijd"}},
		{S::AANUIT, "meldingen", INSTEL_BEELD, "Meldingen en tips", "Een kleine melding tegelijk, met het knopje erbij.", 1.0},
		{S::KEUZE, "snelheid", INSTEL_BEELD, "Snelheid in", "", 0.0, 0.0, 1.0, 1.0, {"Knopen", "km per uur"}},
		{S::AANUIT, "vaarregels", INSTEL_BEELD, "Hulp bij voorrang", "In wedstrijden. Bij gewoon varen alleen met meldingen aan.", 1.0},
		{S::AANUIT, "spetters", INSTEL_BEELD, "Spetters", "Druppels als de boot door een golf slaat.", 1.0},
		{S::AANUIT, "windstrepen", INSTEL_BEELD, "Windstrepen", "Dunne strepen in de lucht: zo zie je waar de wind heen gaat.", 1.0},
		{S::KEUZE, "tekst", INSTEL_BEELD, "Grootte van tekst en meters", "Tijdens het varen.", 0.0, 0.0, 2.0, 1.0, {"Normaal", "Groot", "Extra groot"}},
		{S::KEUZE, "kaartje", INSTEL_BEELD, "Kaartje", "Donkere vlekken op het water zijn vlagen.", 1.0, 0.0, 2.0, 1.0, {"Uit", "Klein", "Groot"}},
		{S::KEUZE, "andere_boten", INSTEL_BEELD, "Andere boten", "Zoveel boten varen er rond als je gewoon zeilt.", 3.0, 0.0, 3.0, 1.0, {"Geen", "1", "2", "3"}},
		{S::AANUIT, "lessen_open", INSTEL_BEGELEIDER, "Alle zeillessen open", "Je hoeft niet eerst de lessen ervoor te halen.", 0.0},
		{S::AANUIT, "fps", INSTEL_BEGELEIDER, "Beelden per seconde tonen", "", 0.0},
		{S::AANUIT, "ontwikkel", INSTEL_BEGELEIDER, "Ontwikkelmodus", "Schuiven en knoppen voor alles aan boord, om uit te proberen.", 0.0},
		{S::AANUIT, "rib_turbo", INSTEL_BEGELEIDER, "Turbo voor de RIB (100 pk)", "Ongeveer 130 km per uur. Alleen als je in je eentje vaart.", 0.0, 0.0, 1.0, 1.0, {}, ONTWIKKEL},
	};
	return LIJST[i];
}

std::vector<double>& nu() {
	static std::vector<double> lijst = [] {
		std::vector<double> l;
		for (size_t i = 0; i < VOORKEUREN; i++) l.push_back(soort(i).vast);
		return l;
	}();
	return lijst;
}

bool vast(size_t i) { return std::fabs(nu()[i] - soort(i).vast) < 1e-6; }

}  // namespace

const VoorkeurSoort& voorkeur(Voorkeur v) { return soort(v); }
double wil(Voorkeur v) { return nu()[v]; }
bool voorkeur_te_zien(Voorkeur v) { return soort(v).alleen_bij < 0 || wil_aan(static_cast<Voorkeur>(soort(v).alleen_bij)); }

void zet_voorkeur(Voorkeur v, double w) {
	const VoorkeurSoort& s = soort(v);
	if (!std::isfinite(w)) w = s.vast;
	nu()[v] = std::clamp(std::round(w / s.stap) * s.stap, s.min, s.max);
}

void stap_voorkeur(Voorkeur v, int stap) {
	const VoorkeurSoort& s = soort(v);
	if (s.vorm == VoorkeurSoort::SCHUIF) return zet_voorkeur(v, wil(v) + stap * s.stap);
	const int n = static_cast<int>(s.max) + 1;
	zet_voorkeur(v, (static_cast<int>(std::lround(wil(v))) + stap + n) % n);
}

std::string voorkeur_tekst(Voorkeur v) {
	const VoorkeurSoort& s = soort(v);
	const int w = static_cast<int>(std::lround(wil(v)));
	if (s.vorm == VoorkeurSoort::SCHUIF) return std::to_string(std::lround(wil(v) * (s.eenheid[0] == '%' ? 100.0 : 1.0))) + s.eenheid;
	return s.vorm == VoorkeurSoort::AANUIT ? (w ? "Aan" : "Uit") : s.opties[static_cast<size_t>(w)];
}

void herstel_voorkeuren(int groep) {
	for (size_t i = 0; i < VOORKEUREN; i++) if (soort(i).groep == groep) nu()[i] = soort(i).vast;
}

void kijk_maat(double& opzij, double& op) {
	opzij *= wil(KIJK_SNELHEID);
	op *= wil(KIJK_SNELHEID) * (wil_aan(KIJK_OMGEKEERD) ? -1.0 : 1.0);
}

double beeldhoek(double breder) {
	constexpr double BREEDST = 120.0;      // daarboven trekt de rand van het beeld scheef
	return std::fmin(BREEDST, wil(BEELDHOEK) + breder * 1.25);      // Godot telt de hoek van boven naar beneden, Unreal van links naar rechts
}

std::string instel_regel() {
	std::string uit;
	for (size_t i = 0; i < VOORKEUREN; i++) {
		if (vast(i)) continue;
		char w[32];
		std::snprintf(w, sizeof w, "%d", static_cast<int>(std::lround(nu()[i] * 100.0)));      // in honderdsten: een komma hangt van de taal van de computer af
		uit += std::string(soort(i).id) + "=" + w + " ";
	}
	return uit + "| " + toetsen_regel();
}

void lees_instellingen(const std::string& regel) {
	for (int g = 0; g < INSTEL_GROEPEN; g++) herstel_voorkeuren(g);
	const size_t streep = regel.find('|');
	std::istringstream woorden(regel.substr(0, streep));
	for (std::string w; woorden >> w;) {
		const size_t is = w.find('=');
		for (size_t i = 0; is != std::string::npos && i < VOORKEUREN; i++) if (w.compare(0, is, soort(i).id) == 0) zet_voorkeur(static_cast<Voorkeur>(i), std::atoi(w.c_str() + is + 1) / 100.0);
	}
	lees_toetsen(streep == std::string::npos ? "" : regel.substr(streep + 1));
}

bool ToetsHulp::volg(double dt, int waarin, bool druk) {
	const int keuze = static_cast<int>(std::lround(wil(HULP_KORT)));
	if (waarin != was) {
		was = waarin;
		t = KORT;
		aan = uit = false;
	}
	const bool stond = aan || (!uit && (keuze == 2 || (keuze == 1 && t > 0.0)));
	if (druk) {
		aan = !stond;
		uit = stond;
	}
	t -= dt;
	return druk ? aan : stond;
}

}  // namespace vletspel
