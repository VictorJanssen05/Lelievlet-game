// Wanneer je zichtbaar in of uit een open boot stapt (overboord.h): na Enter, bij je eigen boot en bij de RIB, Baldur, Whaly, Animal, het jeugdbestuursbootje en Aphrodite.
#include "eigen.h"
#include "helling.h"
#include "meevaren.h"

#include <algorithm>

namespace vletspel {

namespace {
struct Boord { const char* boot; double hoog; };      // m boven het nulpunt van de boot, gemeten aan de romp waar de stuurman zit
constexpr Boord BOORD[] = {{"rib", 0.26}, {"baldur", 0.42}, {"whaly", 0.46}, {"animal", 0.35}, {"jeugd", 0.40}, {"aphrodite", 0.80}};
constexpr double VLET = 0.52, SCHOUW = 0.63;
}

/// Een boot waar je over het boord in stapt; -1 is een vlet of schouw.
bool VletSpel::Binnen::open_boot(int motor) const {
	return motor < 0 || std::any_of(std::begin(BOORD), std::end(BOORD), [&](const Boord& q) { return motor_beeld[static_cast<size_t>(motor)].sleutel == q.boot; });
}

/// Bij een schip met een dek loop je zelf van boord. Wie zwemt hijst zich over het boord.
void VletSpel::Binnen::begin_overboord(bool uit, int motor) {
	overboord.stop();
	if (film) return;
	if (!open_boot(motor)) return;
	overboord_boot = motor;
	overboord_wal = {draai_y(GD_PI * 0.5 - loper.koers), Vector3(loper.x, loper.y, loper.z)};
	overboord.begin(uit, loper.zwemt);
}

/// Een beeld verder voor wie er bezig is. vletplek: de vlet of schouw, als het geen motorboot is. zit: wie er in die boot zit. zat: hoe hij er het laatst in zat,
/// voor wie eruit stapt. loopt: hij aan wal, op de plek wal.
void VletSpel::Binnen::stap_over(Overboord& o, double dt, int motor, const Houding& vletplek, bool is_schouw, Lijf* zit, const std::vector<float>& zat, Lijf& loopt, const Stand3& wal, size_t wie) {
	Bootrand rand;
	Stand3 boot, zitplek;
	if (motor < 0) {
		const Tuig& tuig = tuigen[is_schouw ? 1 : 0];
		boot = zitplek = stand(vletplek);
		const Vector3 f = boot.basis * Vector3(tuig.half_lang - tuig.half_breed, 0.0, 0.0);
		rand = {Vector2(boot.plek.x - f.x, boot.plek.z - f.z), Vector2(boot.plek.x + f.x, boot.plek.z + f.z), tuig.half_breed, is_schouw ? SCHOUW : VLET};
	} else {
		const MotorBeeld& m = motor_beeld[static_cast<size_t>(motor)];
		const Vorm v = motorboten[static_cast<size_t>(motor)].vorm();
		boot = stand(m.boot);
		for (const auto& d : m.delen) if (d.man) zitplek = boot * stand(d.stand);
		rand = {v.a, v.b, v.r, 0.4};
		for (const Boord& q : BOORD) if (m.sleutel == q.boot) rand.hoog = q.hoog;
		if (m.mensen) zit = wie < m.mensen->wie.size() ? m.mensen->wie[wie].lijf.get() : nullptr;
	}
	const bool uit = o.gaat_uit();
	if (uit && !zat.empty()) zit = nullptr;      // is hij eruit, dan zit in zijn boot meteen niemand meer te wrikken of te sturen, of al een ander
	if (!zit && (!uit || zat.empty())) return o.stop();
	const std::vector<float> nu = o.volg(dt, loopt, zit ? zit->stand_nu() : zat, zitplek, loopt.stand_nu(), wal, boot, rand, !uit);
	(uit ? loopt : *zit).zet(nu);
}

/// Na alle boten en mensen van dit beeld.
void VletSpel::Binnen::teken_overboord(double dt) {
	if (overboord.bezig()) stap_zelf_over(dt);
	const Lijf* zit = mijn_zit();
	if ((!te_voet || mee->zit()) && zit) zat = zit->stand_nu();
}

/// Jij zoals je nu in je boot zit, ook als je met een ander meevaart.
const Lijf* VletSpel::Binnen::mijn_zit() const {
	const int nr = mee->zit() ? mee->motor : aan_stuur;
	if (nr < 0) return mensen.wie[0].lijf.get();
	const MotorBeeld& m = motor_beeld[static_cast<size_t>(nr)];
	const size_t wie = static_cast<size_t>(mee->zitje + 1);
	return m.mensen && wie < m.mensen->wie.size() ? m.mensen->wie[wie].lijf.get() : nullptr;
}

void VletSpel::Binnen::stap_zelf_over(double dt) {
	const bool uit = overboord.gaat_uit(), klopt = uit ? te_voet && !loper.zwemt && !mee->zit() : mee->zit() ? mee->motor == overboord_boot : !te_voet && aan_stuur == overboord_boot;
	if (!klopt || helling->droog()) return overboord.stop();
	stap_over(overboord, dt, overboord_boot, beeld.boot, schouw, mensen.wie[0].lijf.get(), zat, lijf, uit ? Stand3{draai_y(GD_PI * 0.5 - loper.koers), Vector3(loper.x, loper.y, loper.z)} : overboord_wal, static_cast<size_t>(mee->zitje + 1));
}

/// Waar je nu in je boot zit, op de kaart: daar stap je het liefst uit.
Vector2 VletSpel::Binnen::mijn_zitplek() const {
	Stand3 plek = stand(beeld.boot);
	const Lijf* zit = mijn_zit();
	if (const int nr = mee->zit() ? mee->motor : aan_stuur; nr >= 0) {
		const MotorBeeld& m = motor_beeld[static_cast<size_t>(nr)];
		plek = stand(m.boot);
		for (const auto& d : m.delen) if (d.man) plek = plek * stand(d.stand);
	}
	if (!zit) return {plek.plek.x, plek.plek.z};
	const std::array<double, 3> h = zit->heup_in(zit->stand_nu());
	const Vector3 p = plek * Vector3(h[0], h[1], h[2]);
	return {p.x, p.z};
}

}  // namespace vletspel
