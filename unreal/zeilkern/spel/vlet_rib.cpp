// De RIB van Maasgroep 18: instappen vanaf de wal, varen en weer uitstappen (scripts/gameplay/tender_mode.gd). Varen zelf: boten/motorboot.cpp.
#include "vlet_binnen.h"

namespace vletspel {

namespace {
constexpr double INSTAP = 2.6, UIT_V = 1.5;                       // m tot de boot, en m/s waarbij je er nog uit kunt
constexpr double VLET_HALF = 2.2, VLET_R = 0.9, RIB_HALF = 0.75;  // m: de rompen als langwerpige vorm
constexpr double RUIM = 12.0, STUK = 3.0;                         // m: zo ver zoeken we steigers, en zo ver mag hij varen voor we opnieuw zoeken

Vector2 paar(const Variant& v) { return Vector2(getal(v[0]), getal(v[1])); }
}

/// rib.json uit gereedschap/export/rib.gd.
bool VletSpel::Binnen::lees_rib(const Variant& d) {
	if (!d.has("motor") || !d.has("haventje")) return false;
	rib_motor = vec(d["motor"]);
	rib_schroef = vec(d["schroef"]);
	rib_plek = paar(d["plek"]);
	rib_koers = getal(d["koers"]);
	const Variant& h = d["haventje"];
	rib.haventje = {paar(h["nul"]), paar(h["langs"]), paar(h["uit"]), paar(h["van"]), paar(h["tot"])};
	rib_schaal = getal(d["schroef_maat"]);
	leg_rib();
	return true;
}

/// Terug op zijn plek in het haventje.
void VletSpel::Binnen::leg_rib() {
	rib.leg(rib_plek.x, rib_plek.y, rib_koers);
	rib_vormen_bij = Vector2(1e9, 1e9);
	rib_hek.vergeet();
}

double VletSpel::Binnen::tot_rib() const { return std::hypot(loper.x - rib.rib.pos.x, loper.z - rib.rib.pos.z); }
bool VletSpel::Binnen::kan_rib() const { return te_voet && absf(loper.y - rib.rib.pos.y) < 2.6 && tot_rib() < INSTAP; }

void VletSpel::Binnen::in_rib_stappen() {
	te_voet = false;
	in_rib = true;
	meters.bericht = "Je vaart de RIB";
}

/// De dichtstbijzijnde droge plek naast de RIB.
bool VletSpel::Binnen::uit_rib(double& x, double& z) const {
	if (rib.rib.speed > UIT_V) return false;
	for (const double r : {1.4, 2.0, 2.8}) {
		for (int a = 0; a < 24; a++) {
			x = rib.rib.pos.x + std::cos(a * GD_TAU / 24.0) * r;
			z = rib.rib.pos.z + std::sin(a * GD_TAU / 24.0) * r;
			if (kaart.droog(x, z)) return true;
		}
	}
	return false;
}

void VletSpel::Binnen::uit_rib_stappen() {
	double x = 0.0, z = 0.0;
	if (!uit_rib(x, z)) {
		meters.bericht = rib.rib.speed > UIT_V ? "Eerst bijna stilliggen" : "Vaar eerst naar de kant";
		return;
	}
	in_rib = false;
	te_voet = true;
	loper.zet(kaart, x, z, std::atan2(x - rib.rib.pos.x, -(z - rib.rib.pos.z)), 0.0);
	lijf.volg(0.0, loper.stand());
	meters.bericht = "De RIB blijft hier liggen";
}

/// Vanaf elke plek: de RIB komt naast je op open water liggen en je zit er meteen in. Nog een keer: weer in de vlet.
void VletSpel::Binnen::roep_rib() {
	if (in_rib) {
		in_rib = false;
		leg_rib();
		meters.bericht = "Weer in de vlet";
		return;
	}
	const double mx = te_voet ? loper.x : vlet.pos.x, mz = te_voet ? loper.z : vlet.pos.z;
	for (const double r : {5.0, 8.0, 12.0, 16.0, 22.0, 30.0, 42.0, 60.0}) {
		for (int a = 0; a < 16; a++) {
			const Vector2 p(mx + std::cos(a * GD_TAU / 16.0) * r, mz + std::sin(a * GD_TAU / 16.0) * r);
			if (plas.land_sdf(p.x, p.y) > -3.0 || p.distance_to(Vector2(vlet.pos.x, vlet.pos.z)) < 4.9 || vormen_rond(p, 2.2).size() > 0) continue;
			const Vector2 g = plas.land_grad(p.x, p.y);
			rib.leg(p.x, p.y, g.length() < 1e-4 ? vlet.get_compass_heading() : std::atan2(-g.x, g.y));      // boeg van de kant af
			rib_vormen_bij = Vector2(1e9, 1e9);
			rib_hek.vergeet();
			in_rib_stappen();
			return;
		}
	}
	meters.bericht = "Hier is geen plek voor de RIB";
}

/// Een beeld aan het stuur van de RIB. De vlet ligt onbemand.
void VletSpel::Binnen::vaar_rib(const Invoer& in) {
	meters.bericht.clear();
	laat_vlet_los();
	rib_in.gas = in.gas;
	rib_in.stuur = in.roer + in.stick;
	rib_in.trim = in.motortrim;
	if (rib.rechtgezet) meters.bericht = "Omgeslagen! De RIB ligt weer rechtop";
	rib.rechtgezet = false;
}

void VletSpel::Binnen::stap_rib() {
	const Vector2 p(rib.rib.pos.x, rib.rib.pos.z);
	if (p.distance_to(rib_vormen_bij) > STUK) {
		rib_vormen_bij = p;
		rib_vormen = vormen_rond(p, RUIM);
	}
	Variant bij = rib_vormen.duplicate();
	const Vector3 f = vlet.get_boat_basis() * Vector3(VLET_HALF, 0.0, 0.0);
	bij.append(Variant::boek({{"a", Vector2(vlet.pos.x - f.x, vlet.pos.z - f.z)}, {"b", Vector2(vlet.pos.x + f.x, vlet.pos.z + f.z)}, {"r", VLET_R}}));
	rib.stap(rib_in, in_rib, env, &plas, bij);
}

/// Zijn romp, voor wie erlangs loopt of zwemt.
Loper::Romp VletSpel::Binnen::rib_romp() const {
	const Vector3 f = rib.rib.basis.kolom(0) * RIB_HALF, p = rib.rib.pos;
	return {p.x - f.x, p.z - f.z, p.x + f.x, p.z + f.z, RIB_HALF};
}

void VletSpel::Binnen::meng_rib(double t) {
	const boten::Motorboot::Stand s = rib.stand(t);
	const Stand3 motor{draai_y(rib.motorhoek()) * draai_z(rib.motortrim()), rib_motor};
	rib_beeld.boot = houding({s.basis, s.plek});
	rib_beeld.motor = houding(motor);
	Stand3 schroef = motor * Stand3{Basis(Vector3(1.0, 0.0, 0.0), s.draai), rib_schroef};
	schroef.basis = schroef.basis * basis_schaal(Vector3(rib_schaal, rib_schaal, rib_schaal));
	rib_beeld.schroef = houding(schroef);
	rib_beeld.bemand = in_rib;
}

void VletSpel::Binnen::meters_rib() {
	RibPhysics& r = rib.rib;
	double x = 0.0, z = 0.0;
	meters.in_rib = in_rib;
	meters.kan_rib = kan_rib();
	meters.toeren = in_rib ? rib.toeren : 0.0;
	if (!in_rib) return;
	meters.vaart_kn = r.speed * 1.943844;
	meters.vaart_ms = r.speed;
	meters.koers = fposmod(rad_to_deg(r.get_compass_heading()), 360.0);
	meters.gas = rib.gas;
	meters.motortrim = r.trim;
	meters.vliegt_s = r.airborne ? r.air_time : 0.0;
	meters.planeert = r.planing;
	meters.slaat_om = r.is_capsized();
	meters.kan_uit = uit_rib(x, z);
	meters.klap_ms = rib.klap_ms;
	const Vector3 w = Vector3(r.vel.x, 0.0, r.vel.z);
	const Vector2 wind = env.wind_vec();
	meters.schijn_ms = std::hypot(wind.x * env.wind_speed - w.x, wind.y * env.wind_speed - w.z);
}

bool VletSpel::in_rib() const { return b->in_rib; }
const RibBeeld& VletSpel::rib() const { return b->rib_beeld; }
Houding VletSpel::vaartuig() const { return b->in_rib ? b->rib_beeld.boot : b->beeld.boot; }

}  // namespace vletspel
