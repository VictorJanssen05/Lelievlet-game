// Wie er hoost: met zijn drieen of vieren aan boord degene op de middelste bank, met de puts die in de boot staat (hozer.h).
#include "helling.h"

namespace vletspel {

namespace {
constexpr double NAT = 1.0;          // kg water: minder krijg je niet in een puts
constexpr double DRUPPELS = 260.0;      // per s, zolang hij gooit
}

Houding puts_rust(bool schouw) { return houding(Hozer::rust(schouw)); }

void VletSpel::giet(double kg) { b->vlet.hydro.water_in_boat_kg = kg; }

void VletSpel::Binnen::teken_hozen(double dt) {
	const int aantal = nieuw.aan_boord, midden = schouw ? 1 : 2, vierde = aantal == Bemanning::PLEKKEN && beeld.kant == 0 ? 3 : midden;      // met zijn vieren zit er steeds een ander in het midden
	if (!hozer.bezig()) hozer.wie = vierde;
	const Overstap& gang = mensen.gang(hozer.wie);
	const bool aan = !film && aan_stuur < 0 && !te_voet && !helling->droog() && ja(invoer["bailing"]) && vlet.hydro.water_in_boat_kg > NAT && aantal > 2 && hozer.wie == vierde && !gang.onderweg() && gang.rustig() <= 0.0 && !overboord.bezig() && !wrikker.bezig();
	hozer.volg(dt, schouw, aan, beeld.kant == 1 ? -1.0 : 1.0);
	beeld.deel[PUTS] = houding(hozer.puts());
	if (!hozer.bezig() || !mensen.wie[static_cast<size_t>(hozer.wie)].zichtbaar) return;
	const auto& maat = houdingen.boot[schouw ? 1 : 0].maat[0];
	Lijf& wie = *mensen.wie[static_cast<size_t>(hozer.wie)].lijf;
	wie.zet(hozer.schep(lijf, wie.stand_nu(), {&maat[1], &maat[0]}));
	if (!hozer.gooit() || dt <= 0.0 || !wil_aan(SPETTERS)) return;
	const Vector3 p(beeld.boot.plek.x, beeld.boot.plek.y, beeld.boot.plek.z);
	const Basis b(vec(beeld.boot.x), vec(beeld.boot.y), vec(beeld.boot.z));
	const Vector3 vaart = vlet.get_boat_basis() * Vector3(vlet.u, 0.0, vlet.v);
	spetters.gooi(p + b * (hozer.puts() * Vector3(0.0, 0.22, 0.0)), b * hozer.worp() + vaart, DRUPPELS * dt);
}

}  // namespace vletspel
