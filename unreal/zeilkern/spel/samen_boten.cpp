// Samen zeilen: de zeilboten van de club en de wind zijn van iedereen (net/server_vloot.cpp). Van de kant stap je ook in een boot die een ander achterliet; hij
// heeft dan de jouwe. En je kunt de boot van een ander vastmaken of losgooien. Alleen zijn eigen vlet blijft van hem.
#include "helling.h"
#include "ligplaatsen.h"
#include "samen.h"
#include "slepen.h"
#include "uiterlijk.h"

namespace vletspel {

namespace {
constexpr double IN_BOX = 1.2;         // m van het midden van zijn box: dan ligt hij daar gewoon
constexpr double BEREIK_LIJN = 4.0;    // m tot de hartlijn, zoals bij je eigen boot
constexpr double WACHT_VAST = 2.0;     // s op de ander
}

/// De boot die deze speler achterliet: er zit niemand in, en het is niet zijn eigen vlet.
bool VletSpel::Binnen::Samen::leeg(const Ander& a) const { return a.er && !race() && a.nu.boot.onbemand && !a.nu.droog && a.nu.loods < 0 && !(a.uiterlijk && a.uiterlijk->boot.er); }

bool VletSpel::Binnen::Ligplaatsen::leeg(int nr, Ligt& uit) const {
	if (te_zien(nr)) return uit = ligt[static_cast<size_t>(nr)], uit.vaart = vaart[static_cast<size_t>(nr)], true;
	if (!b.samen->aan() || is_eigen(nr)) return false;
	for (const Samen::Ander& a : b.samen->anderen) {
		const net::BootStaat& q = a.nu.boot;
		if (q.nr != nr || !b.samen->leeg(a)) continue;
		uit = {Vector2(q.x, q.z), q.yaw, ligt[static_cast<size_t>(nr)].diep, {}, q.vast ? 1 : 0, Vector2(q.vx, q.vz)};
		return true;
	}
	return false;
}

/// Een lege boot zoals de server hem kent. In zijn box ligt hij met zijn eigen lijnen.
VletSpel::Binnen::Ligplaatsen::Ligt VletSpel::Binnen::Ligplaatsen::van_server(int nr, const BootStand& s, bool vast_) const {
	const Ligt thuis = box(nr);
	if (vast_ && thuis.p.distance_to(s.plek) < IN_BOX) return thuis;
	return {s.plek, s.yaw, thuis.diep, {}, vast_ ? 1 : 0};
}

/// Een ander nam de boot die jij achterliet. Jij hebt nu die van hem, waar die ligt.
void VletSpel::Binnen::Ligplaatsen::krijg(int nr) {
	if (!b.te_voet && b.aan_stuur < 0) b.spring_af(-1);      // je stapte er net weer in
	b.slepen->vergeet_eigen();      // wat er aan de andere boot vastzit, legt volg_lijnen zo vast
	b.neem_tuig(nr);
	net::MotorStaat s;
	if (b.samen->ligt_op(net::MOTORBOTEN + nr, s)) zet_neer(van_server(nr, boot_stand(s), s.vast));
	else if (kan()) zet_neer(box(nr));
	else b.op_nieuwe_plek();
}

/// De server zegt in welke boot je vaart: jouw keuze, een vrije als iemand die al heeft, of die van wie de jouwe nam.
void VletSpel::Binnen::Samen::neem_boot() {
	const net::Speler* ik = klant.ik();
	if (!ik || ik->boot >= b.vloot->aantal) return;
	const int was = b.boot_nr;
	const bool begin = boot_server < 0;
	boot_server = b.gekozen = ik->boot;
	if (race() || ik->boot == was) return;
	if (b.ligplaatsen->wacht_op(ik->boot)) {      // Ligplaatsen::verder zet je erin
		b.neem_tuig(ik->boot);
		return;
	}
	if (begin || beeld_nu < boot_vraag_tot) return b.neem_boot(ik->boot);
	met_eigen = false;
	b.ligplaatsen->krijg(ik->boot);
	for (const net::Speler& s : klant.spelers) if (s.boot == was) melding = s.naam + " vaart nu met de " + (*b.vloot)[was].naam;
}

/// Vanaf de kant: de speler van wie de dichtstbijzijnde boot is, of 0 als je eigen boot dichterbij is.
int VletSpel::Binnen::Samen::boot_bij_lijn() const {
	if (!aan() || race() || !b.te_voet) return 0;
	double best = minf(BEREIK_LIJN, b.helling->droog() ? BEREIK_LIJN : b.tot_boot());
	int uit = 0;
	for (const Ander& a : anderen) {
		if (!a.er || a.nu.droog) continue;
		const net::BootStaat& q = a.nu.boot;
		const Tuig& t = b.tuigen[q.nr < b.vloot->aantal && (*b.vloot)[q.nr].schouw ? 1 : 0];
		const Vector2 p(q.x, q.z), h = Vector2(std::cos(q.yaw), -std::sin(q.yaw)) * (t.half_lang - t.half_breed);
		if (const double ver = wedstrijd::afstand_lijnstuk(Vector2(b.loper.x, b.loper.z), p - h, p + h); ver < best) best = ver, uit = a.id;
	}
	return uit;
}

bool VletSpel::Binnen::Samen::wissel_ander() {
	const int id = boot_bij_lijn();
	const auto a = std::find_if(anderen.begin(), anderen.end(), [&](const Ander& q) { return q.id == id; });
	if (a == anderen.end()) return false;
	vast_vraag = {id, a->nu.boot.vast, beeld_nu + WACHT_VAST};
	klant.wens({net::Wens::LANDVAST, id, 0.0, 0.0, 0});
	return true;
}

/// Wat een ander met jouw boot deed, en of het bij die van een ander lukte.
void VletSpel::Binnen::Samen::volg_landvasten() {
	for (; !klant.landvasten.empty(); klant.landvasten.pop_front()) {
		const net::Speler* s = klant.zoek(klant.landvasten.front());
		std::vector<Landvast> l;
		const bool was = b.vast != 0;
		if (!s || race() || in_eigen() || b.ponton.bezig() || b.sleper >= 0 || (!was && b.zoek_wal(l) == 0)) continue;
		b.wissel_vast();
		if ((b.vast != 0) != was) melding = s->naam + (b.vast != 0 ? " maakte je boot vast" : " gooide je boot los");
	}
	if (vast_vraag.id == 0) return;
	const auto a = std::find_if(anderen.begin(), anderen.end(), [&](const Ander& q) { return q.id == vast_vraag.id; });
	const net::Speler* s = klant.zoek(vast_vraag.id);
	const bool om = a != anderen.end() && a->er && a->nu.boot.vast != vast_vraag.was;
	if (!om && s && beeld_nu < vast_vraag.tot) return;
	if (om && s) melding = "De boot van " + s->naam + (vast_vraag.was ? " is los" : " ligt vast");
	else if (s && melding.empty() && !(a != anderen.end() && a->uiterlijk && a->uiterlijk->boot.er)) melding = "Dat lukt hier niet";
	vast_vraag = {};
}

/// De wind is van iedereen, net als de boten. De server geeft hem door (Server::waai).
void VletSpel::Binnen::Samen::kies_wind(double bft, double van) {
	if (race() && !beheerder()) melding = "In een wedstrijd ligt de wind vast";
	else klant.wens({net::Wens::WIND, 0, clampf(bft, 0.0, net::HARDSTE_WIND), van, 0});
}

}  // namespace vletspel
