// Hoe de stuurautomaat bij hoger wal naar een steiger vaart: dat hangt af van de wind en van hoe de steiger ligt.
// De getallen zijn gezocht met honderden proefvaarten; test_aanleg.cpp kijkt na of ze nog werken.
#pragma once

namespace wedstrijd {

struct Aanlegmanier {
	double opzij = 0.0;            // m verder van de steiger mikken; negatief is dichterbij
	double langs = 0.0;            // m verder langs de steiger mikken; negatief is eerder stoppen
	double rest = 0.38;            // m/s die er bij het doel nog in mag zitten
	double remt = 1.0;             // keer de gewone uitloop: groter is later afremmen
	double binnen = 0.0;           // m die hij de aanloop dichter langs de lijn van de steiger legt
	double drift = 0.0;            // zoveel van zijn verlijeren stuurt hij tegen, 0..1
	double macht = 30.0;           // graden van de wind waarboven de schoten vaart geven
	double hoek = 0.0;             // graden van de wind waarop hij het laatste stuk stilhoudt met de schoten; 0 = evenwijdig, met losse schoten
	double houdt_vanaf = 0.0;      // m van het doel waar dat begint
	double groot_neer = 0.0, fok_neer = 0.0;      // m van het doel waar dat zeil zakt; 0 = blijft staan

	/// hoek: graden tussen de wind en de steiger; wind in m/s.
	static Aanlegmanier kies(double hoek, double wind);
};

/// Aan lager wal bij harde wind: allebei de zeilen zakken op tijd, en de wind duwt hem het laatste stuk naar de steiger.
struct Drijfmanier {
	double vaart;                  // m/s die hij naast de aanlegplek nog heeft; negatief = hij is dan al eerder uitgevaren
	double fok_neer;               // m voor de aanlegplek gaat de fok omlaag, wat zijn vaart ook is
	double hoger;                  // graden die hij hoger stuurt dan de steiger ligt
	double zwaard;                 // hoe ver het nog in het water is
	/// hoek: graden tussen de steiger en de wind.
	static Drijfmanier kies(double hoek);
	/// Is het zo hard dat hij dit nodig heeft?
	static bool nodig(double wind);
};

}  // namespace wedstrijd
