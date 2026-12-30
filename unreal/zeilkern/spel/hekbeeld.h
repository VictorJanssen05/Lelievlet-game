// Laat de golven achter de boten vloeiend lopen, al komt er maar zo'n 30 keer per seconde een nieuw veld (hekgolf.h).
// Er liggen steeds twee velden op de videokaart, elk uitgerekend voor een eigen tijd; het beeld loopt van het ene naar het andere. Omdat een veld
// tijd kost, is het voor straks: de boten varen dan nog een paar honderdste seconde door. Zo lopen ook bochten en de golven van andere boten door.
#pragma once
#include "hekgolf.h"

namespace vletspel {

class Hekbeeld {
public:
	/// Elk beeld, na volg(): de boot waar je in zit en hoe laat het is. Ja: begin met rekenen (h.blok, h.klaar) en meld het met af().
	/// Reken altijd maar aan een veld tegelijk; zolang dat loopt geeft dit nee.
	bool verder(Hekgolf& h, double t);
	/// Het veld van h is klaar; haal plaat() leeg voordat verder() weer ja zegt.
	void af(const Hekgolf& h, double t);
	/// Na verder() en af(): op welke plaat (0 of 1) het nieuwe veld nu hoort, of -1 als er niets te sturen is. Vraag dit elk beeld een keer.
	int plaat(double t);
	void vergeet() { *this = Hekbeeld(); }

	struct Vel { double x = 1e5, z = 1e5; };      // plek van het eerste punt van een plaat, nu
	Vel vel(int nr) const;
	/// Hoe zwaar plaat 1 nu telt; plaat 0 krijgt de rest.
	double deel(double t) const;

private:
	struct Plaat {
		const Hekgolf* van = nullptr;
		int reis = -1;                         // Hekgolf::reis() toen; daarna verplaatst: dan blijft het veld liggen
		double x = 0.0, z = 0.0, bx = 0.0, bz = 0.0, t = 0.0;      // hoek, en waar de boot dan is
		bool bij(const Plaat& p) const { return van && van == p.van && reis == p.reis; }
	};
	Plaat platen[2], straks;
	int nieuw = 0;                             // de plaat met het laatste veld
	bool bezig = false, wacht = false;         // er wordt gerekend; er ligt een veld klaar
	double doel = 0.0, begon = 0.0, stap = 1.0 / 30.0;
};

}  // namespace vletspel
