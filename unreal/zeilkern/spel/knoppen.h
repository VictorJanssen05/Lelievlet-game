// Grote knoppen op een scherm uit de tekenlijst, te bedienen met muis, toetsenbord en controller.
#pragma once
#include <string>
#include <vector>

#include "tekenlijst.h"

namespace vletspel {

/// Wat de speler dit beeld met het scherm doet. Alles is een tik; de muis in de maten van de tekenlijst.
struct SchermInvoer {
	int op = 0, opzij = 0;       // -1 omhoog of links, 1 omlaag of rechts
	bool ok = false, terug = false, klik = false;
	bool muis = false;           // de muis bewoog
	double x = 0.0, y = 0.0;
	std::string toets;           // de toets die net ingedrukt is, alleen als VletSpel::vraagt_toets() ja zegt; namen als in toetsen.h
	std::string getypt;          // letters, alleen als VletSpel::typt() ja zegt; in UTF-8
	int wis = 0;                 // zo vaak op Backspace gedrukt
	// alleen voor een scherm met een kaart (bouw_scherm.cpp)
	bool vast = false;           // de linkermuisknop of de knop voor ok is nog ingedrukt
	bool schuif = false;         // de rechtermuisknop is ingedrukt
	bool weg = false;            // Delete
	double wijs_x = 0.0, wijs_y = 0.0, duw_x = 0.0, duw_y = 0.0;      // linker en rechter stick, -1..1, + is rechts en omlaag
	double zoom = 0.0;           // stappen van het muiswiel, + is dichterbij; van een controller een stukje per beeld
};

class Knoppen {
public:
	enum Stijl { GEWOON, HOOFD };
	/// Nieuw scherm: vergeet wat er gekozen was. eerst = de knop waar je op begint.
	void nieuw(int eerst);
	/// Aan het begin van elk beeld, voordat de knoppen er weer bij komen.
	void begin() { lijst.clear(); }
	void knop(Doek& uit, int id, double x, double y, double b, double h, const std::string& naam, const std::string& plaatje = "", Stijl stijl = GEWOON, double maat = 30.0);
	/// Alleen de knop zelf, zonder tekst; geeft terug of hij gekozen is.
	bool vlak(Doek& uit, int id, double x, double y, double b, double h, Stijl stijl = GEWOON);
	/// Verplaatst de keuze, en geeft de knop die ingedrukt is of -1.
	int verwerk(const SchermInvoer& in);
	int gekozen = -1;

private:
	struct Plek { int id; double x, y, b, h; };
	std::vector<Plek> lijst;
	const Plek* zoek(int id) const;
	void stap(double dx, double dy);
};

}  // namespace vletspel
