// Waar de fokkenmaat, de derde en de vierde zitten: op hun eigen bank, of waar je hun gewicht heen verplaatst (zitplan.h), en wie eerst mag.
#include "bemanning.h"

namespace vletspel {

namespace {
constexpr double WEG = 0.45;       // en zo ver voor de ander opschuift
constexpr double RUIM = 0.80;      // zo ver moet de een onderweg zijn voor de volgende gaat
}

/// Er is plaats op die bank, en niemand gaat voor.
bool Bemanning::mag_gaan(int i, Bank heen) const {
	if (giek_onrust > 0.0) return false;
	const int richting = heen > op_bank[i] ? 1 : -1;
	for (int j = 1; j < PLEKKEN; j++) {
		if (j == i || op_bank[j] == BANKEN || !wie[static_cast<size_t>(j)].zichtbaar) continue;
		if (loopt[j].bezig()) {
			if (loopt[j].deel() < RUIM) return false;
			continue;
		}
		const Bank daar = plan.bank(j);
		if (daar == op_bank[j]) {
			if (daar == heen && (plan.schuift_op(j) || overstap[j].steekt())) return false;
			continue;
		}
		// wie nog moet gaan en verder in die richting zit gaat eerst; van dezelfde bank wie het dichtst bij het boord aan loef zit, maar van de voorste bank af wie midden op de bank zit
		if ((op_bank[j] - op_bank[i]) * richting > 0) return false;
		if (op_bank[j] == op_bank[i] && (plan.bank(i) == op_bank[i] || (plan.naast(j) - plan.naast(i)) * (nu_kant == 1 ? 1.0 : -1.0) * (op_bank[i] == VOORSTE ? -1.0 : 1.0) > 0.0)) return false;
	}
	return true;
}

std::vector<float> Bemanning::zet_neer(double dt, int i, const AanBoord::Boot& b, bool schouw, int kant, double wacht, const Omgeving& om, const Gewicht& g) {
	Lijf& lijf = *wie[static_cast<size_t>(i)].lijf;
	const Bank heen = plan.bank(i);
	if (op_bank[i] == BANKEN) {      // net aan boord
		op_bank[i] = heen;
		plan.vertrekt(i);
	}
	const bool gaat = heen != op_bank[i] && !loopt[i].bezig() && !overstap[i].steekt() && overstap[i].bij_mast() <= 0.0 && !overstap[i].stand().empty() && mag_gaan(i, heen);
	if (gaat) {
		kwam_van[i] = op_bank[i];
		op_bank[i] = heen;
		plan.vertrekt(i);
	}
	const Bank op = op_bank[i];
	const Zitplaats z = plan.plaats(i, op, b, schouw, lijf);
	// op het achterdek naast de stuurman, dus aan de andere kant; op het voordek aan loef, want aan lij staat de fok
	double daar = op == ACHTERDEK ? 1.0 - kant : kant;
	if ((op == VOORSTE || op == MIDDELSTE) && g.zelf) daar = plan.opzij(i, z, op, 0.5 + 0.5 * std::clamp(g.opzij, -1.0, 1.0), lijf, om, schouw);
	// wie blijft zitten schuift pas op als de ander van de bank weg is
	const bool wacht_even = g.zelf && !gaat && zat[i] >= 0.0 && (op == VOORSTE || op == MIDDELSTE);
	if (wacht_even && heen != op) daar = zat[i];
	if (wacht_even) for (int j = 1; j < PLEKKEN; j++) if (j != i && wie[static_cast<size_t>(j)].zichtbaar && ((op_bank[j] == op && plan.bank(j) != op) || (loopt[j].bezig() && loopt[j].deel() < WEG && kwam_van[j] == op))) daar = zat[i];
	zat[i] = daar;
	if (plan.naast(i) != 0.0 && !g.zelf) wacht = (plan.naast(i) > 0.0) == (kant == 1) ? 0.05 : 0.30;      // wie voorop zit gaat eerst
	if (gaat) {
		const std::vector<float> was = overstap[i].stand();
		std::vector<double> zitten;      // wie er op de banken zit waar hij langs moet
		for (int j = 1; j < PLEKKEN; j++) if (j != i && wie[static_cast<size_t>(j)].zichtbaar && !loopt[j].bezig() && op_bank[j] > std::min(kwam_van[i], op) && op_bank[j] < std::max(kwam_van[i], op)) zitten.push_back(lijf.heup_in(overstap[j].stand())[2]);
		overstap[i].verhuis(daar);
		loopt[i].begin(lijf, was, daar <= 0.0 ? *z.aan[0] : daar >= 1.0 ? *z.aan[1] : lijf.tussen(*z.aan[0], *z.aan[1], daar), schouw, zitten);
	}
	std::vector<float> stand = overstap[i].volg(dt, lijf, z, daar, wacht, om);
	if (loopt[i].bezig()) stand = loopt[i].volg(dt, lijf, stand, om);
	overstap[i].ben_elders(loopt[i].bezig() || !z.thuis);
	return stand;
}

}  // namespace vletspel
