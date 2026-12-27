// Ruim om andere boten heen varen: probeert een waaier van koersen en neemt de beste. Voor de tegenstanders in een
// wedstrijd en de boten die rondvaren bij vrij zeilen.
#pragma once
#include "../bron/lake_data.h"
#include "voorrang.h"

namespace wedstrijd {

struct Wijkvraag {
	double gewenst = 0.0;                  // rad kompas: waar hij zonder anderen heen zou sturen
	double was = NAN;                      // het vorige antwoord: dan wisselt hij niet steeds van gedachten
	double wind_van = 0.0;                 // rad kompas
	std::vector<double> sturen = {};       // rad kompas: waar elke boot van alle nu heen stuurt; NAN of te kort = hij vaart rechtdoor
	const zeil::LakeData* plas = nullptr;  // zonder: overal water
	double ruim = 13.0;                    // m tussen twee boten: meer hoeft niet
	bool stelt_uit = true;                 // wacht met overstag gaan zolang er iemand in de buurt is: rustig, maar in een wedstrijd kost dat veel tijd
};

/// Welke koers boot i moet varen om vrij te blijven van de anderen; NAN = gewoon zijn eigen weg.
double ruim_uitwijken(const std::vector<Vaartuig>& alle, size_t i, const Wijkvraag& v);

}  // namespace wedstrijd
