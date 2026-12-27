// Bij een ponton: welke manoeuvre wil je oefenen, en met hoeveel hulp (scripts/academy/wsa/ponton_keuze.gd)? En wat er tijdens het oefenen in beeld staat.
#pragma once
#include "knoppen.h"
#include "ponton_spel.h"

namespace vletspel {

class PontonScherm {
public:
	explicit PontonScherm(PontonSpel& s) : spel(s) {}
	bool open = false;
	void doe_open();
	const std::vector<MeterDing>& beeld(double breed, const SchermInvoer& in, bool controller, double kijk_x, double kijk_z);

private:
	enum Knop { TERUG, OPNIEUW, STOP, NIVEAU = 100, OEFENING = 200 };
	PontonSpel& spel;
	Knoppen knoppen;
	Doek doek;
	bool pad = false;
	void doe(int id);
	void teken();
	void uitleg(const zeil::Variant& o);
};

}  // namespace vletspel
