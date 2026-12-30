// Botsen met stoten in plaats van veren: wat elkaar raakt houdt op naar elkaar toe te bewegen, en het gewicht bepaalt wie er opzij gaat.
// Een RIB van 175 kg brengt een schip van 45 ton dus amper in beweging. De boten volgen hun weg in kleine stukjes, zodat ook een snelle
// boot niet door een steiger heen schiet. Alles plat op de kaart: x naar het oosten, y is de z van het spel (zuid), draaien is naar stuurboord.
#pragma once
#include <vector>

#include "../bron/gd.h"

namespace boten {

using zeil::Vector2;

/// De buitenrand van een romp: x langs de boot naar voren, y naar stuurboord, met de klok mee gezien van boven. rond: m die er nog omheen zit.
struct Romprand {
	std::vector<Vector2> punten;
	double rond = 0.0;
	double ver() const {      // m van het midden tot het verste punt
		double uit = 0.0;
		for (const Vector2& p : punten) uit = zeil::maxf(uit, p.length());
		return uit + rond;
	}
};
/// De bolle rand om deze punten heen, zonder punten die er niet toe doen.
Romprand bolle_rand(std::vector<Vector2> punten, double rond = 0.0);

/// Hoe zwaar een boot aanvoelt, met het water dat meebeweegt: kg vooruit, kg opzij, en kg m2 om te draaien.
struct Massa { double langs = 0.0, dwars = 0.0, draai = 0.0; };

struct Muur { Vector2 a, b; double r = 0.0; };

struct Lichaam {
	const Romprand* rand = nullptr;
	Vector2 van, naar;                   // waar hij voor en na deze rekenstap ligt
	double koers_van = 0.0, koers = 0.0; // rad, 0 = boeg naar het oosten, + = naar stuurboord
	Vector2 vaart;                       // m/s
	double draait = 0.0;                 // rad/s
	Massa massa;                         // allemaal 0: hij staat vast
	double lijnen = 0.0;                 // N die zijn landvasten houden; pas bij een hardere duw schuift hij op
	double zacht = 0.0;                  // m die hij in een muur mag drukken, omdat zijn eigen berekening daar al terugduwt
	double stroef = 0.0;                 // wrijving van zijn stootrand tegen een andere boot, 0 = die van nat hout
	std::vector<Muur> muren;             // steigers, palen en kades in de buurt

	// wat er door het botsen verandert
	Vector2 d_vaart, d_plek;
	double d_draait = 0.0, d_koers = 0.0;
	bool ander = false;                  // iemand anders rekent hem uit: twee van zulke boten botsen hier niet met elkaar
	bool los() const { return massa.langs > 0.0 && lijnen <= 0.0; }
	bool zwaar() const { return massa.langs > 0.0; }
};

/// Een aanraking. n wijst van de boot naar wat hij raakt; vn en vt zijn hoe hard ze naar elkaar toe en langs elkaar gingen.
struct Raak {
	int wie = 0, ander = -1, muur = -1;  // ander: de tweede boot, of -1; muur: nummer in zijn eigen muren, of -1
	Vector2 punt, n;
	double vn = 0.0, vt = 0.0, stoot = 0.0;      // m/s, m/s en N s
};

std::vector<Raak> bots(std::vector<Lichaam>& boten, double dt);

}  // namespace boten
