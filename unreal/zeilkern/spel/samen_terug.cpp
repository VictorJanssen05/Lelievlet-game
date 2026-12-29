// Samen zeilen als de verbinding even wegvalt: je vaart gewoon door terwijl we proberen er weer in te komen. Lukt dat, dan lig je nog waar je
// lag, in dezelfde boot, en ook de motorboot die je voer is weer van jou. Het oude deel op de server ruimt net/server_spullen.cpp op.
#include "helling.h"
#include "samen.h"

namespace vletspel {

namespace {
constexpr double STILTE = 3.0;               // s niets gehoord: dan viel het net weg; sluit de server zelf, dan hoorden we net nog iets
constexpr double BLIJF = 60.0, ELKE = 2.0;   // s: zo lang proberen we het, en zoveel tijd tussen twee pogingen
}

/// Niet bij een wedstrijd: daar kun je niet halverwege weer in.
bool VletSpel::Binnen::Samen::viel_weg() const { return stand == AAN && !race() && !klant.geweigerd && klant.stilte(beeld_nu) > STILTE; }

void VletSpel::Binnen::Samen::begin_terug() {
	stand = TERUG;
	terug_tot = beeld_nu + BLIJF;
	probeer_t = beeld_nu;
	anderen.clear();
	lopers.clear();
	mijn_motor = -1;
	mijn_kar = false;
	volg_motorboten();
	b.helling->ander = {};
	b.helling->buren.clear();
	melding = "De verbinding is weg. We proberen het opnieuw";
}

void VletSpel::Binnen::Samen::probeer_terug() {
	if (klant.stand == net::Klant::BINNEN && klant.klok_klaar() && klant.ik()) return weer_binnen();
	if (klant.stand != net::Klant::UIT) return;
	if (klant.geweigerd) return weg(klant.waarom);
	if (beeld_nu > terug_tot) return weg("De verbinding met het spel is weg.");
	if (beeld_nu < probeer_t) return;
	probeer_t = beeld_nu + ELKE;
	net::Hallo h;
	h.spelversie = net::SPELVERSIE;
	h.naam = net::nette_naam(keuze.naam);
	h.sleutel = doel.sleutel;
	h.zelfde = zelfde;
	h.boot = b.boot_nr;
	klant.verbind(doel.ip, doel.poort, h, beeld_nu);
}

void VletSpel::Binnen::Samen::weer_binnen() {
	if (klant.welkom.gebied != gebied || klant.welkom.race) return weg("Er is nu een ander spel bezig. Doe opnieuw mee.");
	stand = AAN;
	wind_gezien = motor_gezien = spelers_gezien = race_gezien = 0;
	motor_vraag = lijn_vraag = boot_server = -1;
	gevraagd.clear();
	stil_gemeld.clear();
	kar_vraag = 0;
	kar_gezien = -1;
	nieuwe_sluizen();
	neem_wind();
	if (b.ponton.bezig()) meld_oefening();      // de server kent ons als een nieuwe speler
	if (b.aan_stuur >= 0) {
		const int nr = b.aan_stuur;
		if (!vraag_motor(nr)) {      // intussen vaart een ander ermee
			b.aan_stuur = -1;
			b.te_voet = false;
		}
	}
	melding = "Je bent er weer";
}

}  // namespace vletspel
