// Het parkoers dat een speler zelf aan het maken is: een lijst punten om neer te zetten, te verslepen en te draaien (scripts/gameplay/course_draft.gd).
#pragma once
#include <optional>
#include <string>
#include <vector>

#include "baan.h"

namespace wedstrijd {

struct Bouwpunt {
	Poort::Soort soort = Poort::POORT;      // elke soort uit baan.h
	Vector2 plek;
	double breed = 18.0;                    // m; bij een steiger de lengte van de plek waar je moet liggen
	bool bakboord = true;                   // boei: hij blijft links van je; steiger: hij ligt links als je langs de richting kijkt
	std::optional<double> richting;         // graden; leeg = vanaf het vorige punt
	std::string naam;                       // leeg = vanzelf
	double steiger_lang = 0.0, max_hoek = 35.0;      // steiger: 0 = tien meter langer dan de plek; graden dat je scheef mag liggen
	bool beide_kanten = true;               // steiger: je boeg mag ook de andere kant op
};

struct Ontwerp {
	static constexpr double SMALST = 6.0, BREEDST = 60.0, STEIGER_MIN = 8.0, STEIGER_MAX = 20.0;      // m
	std::string id, naam = "Mijn parkoers", uitleg;
	double wind_van = 225.0, koers = 135.0;                    // graden
	Vector2 start;                                             // hier begint de boot
	std::vector<Bouwpunt> punten;
	bool ster_vanzelf = true;
	double drie = 0.0, twee = 0.0, een = 0.0;                  // s, als ster_vanzelf uitstaat

	/// De startlijn komt altijd vooraan en de finish achteraan, en daar is er een van; de rest komt na punt `na`, of voor de finish. Geeft het nummer.
	int zet(Poort::Soort soort, const Vector2& plek, int na = -1);
	void weg(int i);
	void breder(int i, double m);
	/// Graden met de klok mee; daarna volgt de richting niet meer vanzelf uit het vorige punt.
	void draai(int i, double graden);
	void vanzelf_recht(int i);
	void andersom(int i);
	/// Het dichtstbijzijnde punt binnen zoveel meter, of -1. De twee boeien van een poortje tellen ook.
	int pak(const Vector2& p, double ver) const;

	struct Tijden { double drie, twee, een; };
	Tijden tijden() const;                                     // uit de lengte, of zoals zelf gekozen
	void zet_tijd(int sterren, double s);                      // de andere twee schuiven mee als dat moet

	/// Precies het formaat van data/courses/*.json; de plekken tellen vanaf anker.
	std::string json(const Vector2& anker) const;
	/// Zoals het spel hem straks vaart; met plas staat erin wat er mis is.
	Baan baan(const Vector2& anker, const LakeData* plas) const;
	/// Een bestaand parkoers om te veranderen. Nee als er iets in staat wat de bouwer niet kan maken: een losse steiger, of een aanlegplek zonder.
	bool neem(const Baan& b);

private:
	std::string schrijf(const Vector2& anker, const Tijden& t) const;
	Baan vorm() const;                                         // zonder controle, om mee te meten
	bool is(int i) const { return i >= 0 && i < static_cast<int>(punten.size()); }
};

}  // namespace wedstrijd
