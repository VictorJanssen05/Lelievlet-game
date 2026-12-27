// Knoppen tekenen en kiezen: de pijltjes gaan naar de dichtstbijzijnde knop die kant op.
#include "knoppen.h"

#include <cmath>

namespace vletspel {

void Knoppen::nieuw(int eerst) {
	gekozen = eerst;
	lijst.clear();
}

bool Knoppen::vlak(Doek& uit, int id, double x, double y, double b, double h, Stijl stijl) {
	lijst.push_back({id, x, y, b, h});
	const bool aan = id == gekozen;
	if (aan) uit.vak(x - 4.0, y - 4.0, b + 8.0, h + 8.0, kleur::GEEL, 20.0);
	uit.vak(x, y, b, h, stijl == HOOFD ? (aan ? kleur::HOOFD_AAN : kleur::HOOFD) : aan ? kleur::KNOP_AAN : kleur::KNOP, 16.0);
	return aan;
}

void Knoppen::knop(Doek& uit, int id, double x, double y, double b, double h, const std::string& naam, const std::string& plaatje, Stijl stijl, double maat) {
	vlak(uit, id, x, y, b, h, stijl);
	const double p = plaatje.empty() ? 0.0 : h * 0.62;
	const auto regels = regels_van(naam, maat, b - 40.0 - (p > 0.0 ? p + 18.0 : 0.0));
	if (p > 0.0) uit.plaatje(x + 20.0, y + (h - p) * 0.5, p, plaatje);
	double ry = y + (h - static_cast<double>(regels.size()) * maat * REGEL_HOOG) * 0.5;
	for (const auto& r : regels) {
		uit.tekst(x + 20.0 + (p > 0.0 ? p + 18.0 : 0.0), ry, r, kleur::WIT, maat);
		ry += maat * REGEL_HOOG;
	}
}

const Knoppen::Plek* Knoppen::zoek(int id) const {
	for (const Plek& p : lijst)
		if (p.id == id) return &p;
	return nullptr;
}

void Knoppen::stap(double dx, double dy) {
	const Plek* nu = zoek(gekozen);
	if (!nu) {
		if (!lijst.empty()) gekozen = lijst.front().id;
		return;
	}
	const Plek* beste = nullptr;
	double kortst = 1e9;
	for (const Plek& p : lijst) {
		const double x = p.x + p.b * 0.5 - nu->x - nu->b * 0.5, y = p.y + p.h * 0.5 - nu->y - nu->h * 0.5;
		const double langs = x * dx + y * dy;
		if (langs < 4.0) continue;
		// knoppen die er recht onder of naast liggen gaan voor
		const double naast = dx != 0.0 ? std::fmax(0.0, std::fabs(y) - (p.h + nu->h) * 0.5 + 6.0) : std::fmax(0.0, std::fabs(x) - (p.b + nu->b) * 0.5 + 6.0);
		const double ver = langs + 3.0 * naast + 0.01 * (std::fabs(x) + std::fabs(y));
		if (ver < kortst) {
			kortst = ver;
			beste = &p;
		}
	}
	if (beste) gekozen = beste->id;
}

int Knoppen::verwerk(const SchermInvoer& in) {
	if (in.op != 0) stap(0.0, in.op);
	if (in.opzij != 0) stap(in.opzij, 0.0);
	int onder_muis = -1;
	for (const Plek& p : lijst)
		if (in.x >= p.x && in.x < p.x + p.b && in.y >= p.y && in.y < p.y + p.h) onder_muis = p.id;
	if ((in.muis || in.klik) && onder_muis >= 0) gekozen = onder_muis;
	if (in.klik) return onder_muis;
	return in.ok && zoek(gekozen) ? gekozen : -1;
}

}  // namespace vletspel
