// De boten die rondvaren bij vrij zeilen: hun rondje over de plas, uitwijken, en wat de scheidsrechter ervan vindt.
#include "botser.h"
#include "vrij.h"

#include "../boten/vuile_wind.h"
#include "../wedstrijd/uitwijken.h"
#include "langszij.h"
#include "ligplaatsen.h"
#include "samen.h"
#include "slepen.h"
#include "sloepen.h"
#include "sluisgast.h"
#include "voorkeuren.h"

namespace vletspel {

using namespace wedstrijd;

static constexpr double KIJK = 0.1;                               // s tussen twee keer kijken
static constexpr double BLIJFT = 6.0, NABOTSEN = 10.0;            // s: zo lang staat een oordeel er, en zo lang hoort een tik nog bij dezelfde botsing
static constexpr double RAAK = 1.9;                               // m tussen de kielen
static constexpr double HALF_LANG = 2.75, HALF_BREED = 0.90, HINDER = 20.0;      // m, een vlet als hindernis, en zover kijkt een ander
static constexpr double HIJSTIJD = 5.0;                           // s
static constexpr int PUNTEN = 6;                                  // van een rondje

/// Midden, halve breedte en halve hoogte van een rondje (m), en of het rechtsom gaat.
struct Rondje { double x, z, rx, rz; int kant; };
static constexpr Rondje OP_DE_PLAS[] = {{0.0, -80.0, 260.0, 160.0, 1}, {100.0, 150.0, 170.0, 110.0, -1}, {-60.0, -250.0, 140.0, 170.0, 1}};
static constexpr Rondje HARDERHAVEN[] = {{60.0, -120.0, 230.0, 170.0, 1}, {250.0, -420.0, 190.0, 130.0, -1}, {30.0, -330.0, 100.0, 100.0, 1}};

/// Kleiner tot het hele rondje ruim van de kant blijft.
static Rondje pas(Rondje r, const LakeData& plas) {
	for (int k = 0; k < 12; k++) {
		bool goed = plas.land_sdf(r.x, r.z) < -40.0;
		for (double a = 0.0; a < GD_TAU && goed; a += 0.2) goed = plas.land_sdf(r.x + std::cos(a) * r.rx, r.z + std::sin(a) * r.rz) < -35.0;
		if (goed) return r;
		r.rx *= 0.8;
		r.rz *= 0.8;
	}
	return {r.x, r.z, 30.0, 30.0, r.kant};
}

std::vector<Vector2> rondvaart(bool op_de_plas, size_t nr, int punten, const LakeData& plas) {
	const Rondje r = pas((op_de_plas ? OP_DE_PLAS : HARDERHAVEN)[nr], plas);
	std::vector<Vector2> uit;
	for (int k = 0; k < punten; k++) uit.push_back({r.x + std::cos(r.kant * GD_TAU * k / punten) * r.rx, r.z + std::sin(r.kant * GD_TAU * k / punten) * r.rz});
	return uit;
}

/// Een zeilboot die nog niemand heeft; nooit een schouw.
int VletSpel::Binnen::Vrij::vrije_boot() const {
	for (int nr = boten::GAST; b.ligplaatsen->kan() && b.ligplaatsen->plas() && nr < boten::GAST + boten::GASTEN; nr++) {
		bool bezet = nr == b.gast->vloot;
		for (const Boot& a : boten) bezet |= a.vloot == nr;
		if (!bezet) return nr;
	}
	for (int n = 1; n <= b.vloot->aantal; n++) {
		const int nr = (b.boot_nr + n) % b.vloot->aantal;
		bool bezet = nr == b.boot_nr || nr == b.gekozen || (*b.vloot)[nr].schouw || nr == b.gast->vloot;
		for (const Boot& a : boten) bezet |= a.vloot == nr;
		if (!bezet) return nr;
	}
	return 0;
}

void VletSpel::Binnen::Vrij::erbij() {
	std::vector<Vector2> route = rondvaart(b.vloot == &boten::DE_PLAS, boten.size(), PUNTEN, b.plas);
	size_t ver = 0;      // hij begint zo ver mogelijk van de speler: je ziet hem niet verschijnen
	for (size_t k = 1; k < route.size(); k++) if (route[k].distance_to(b.mijn_plek()) > route[ver].distance_to(b.mijn_plek())) ver = k;
	std::rotate(route.begin(), route.begin() + static_cast<std::ptrdiff_t>((ver + 1) % route.size()), route.end());
	Boot a;
	a.vloot = vrije_boot();
	const Vector2 hier = route.back(), langs = route.front() - hier;
	a.schipper.boot.rekenstap = STAP;
	a.schipper.boot.leg(hier.x, hier.y, std::atan2(getal(langs.x), -getal(langs.y)));
	a.schipper.boot.u = 1.0;
	a.schipper.kijkt_uit = 2.5 * KIJK;
	a.schipper.route(route);
	a.vorig = a.nieuw = stand_van(a.schipper);
	boten.push_back(std::move(a));
}

void VletSpel::Binnen::Vrij::verder(double dt) {
	const size_t aantal = mag && !b.bezig() && !b.samen->doet_mee() && !b.film ? static_cast<size_t>(wil(ANDERE_BOTEN)) : 0;
	oordeel_t = maxf(0.0, oordeel_t - dt);
	if (boten.size() > aantal) boten.resize(aantal);
	if (aantal == 0) {      // vuile_wind_cb is dan van de wedstrijd of van samen zeilen, of vindt hier geen boten meer
		oordeel_t = 0.0;
		return scheids.vergeet();
	}
	while (boten.size() < aantal) erbij();
	for (Boot& a : boten) {
		if (a.vloot != b.boot_nr) continue;
		a.vloot = -1;      // jij vaart nu in deze boot
		a.vloot = vrije_boot();
	}
	b.vlet.vuile_wind_cb = [this](double wx, double wz) { return vuile_wind(wx, wz); };
}

Vector2 VletSpel::Binnen::Vrij::vuile_wind(double wx, double wz) const {      // de kern van de boten rekent met noord en oost
	std::vector<boten::Buur> buren;
	for (const Boot& a : boten) buren.push_back({a.schipper.boot.plek().x, a.schipper.boot.plek().y, a.schipper.boot.yaw()});
	const Vector2 w = boten::vuile_wind(-wz, wx, -b.vlet.pos.z, b.vlet.pos.x, b.vlet.get_compass_heading(), buren);
	return Vector2(w.y, -w.x);
}

std::vector<Vaartuig> VletSpel::Binnen::Vrij::vaartuigen() const {
	std::vector<Vaartuig> uit;
	for (const Boot& a : boten) uit.push_back({(*b.vloot)[a.vloot].naam, a.schipper.boot.plek(), a.schipper.boot.snelheid(), a.schipper.boot.yaw()});
	return uit;
}

Vaartuig VletSpel::Binnen::Vrij::jij(bool& telt) const {
	if (b.aan_stuur >= 0) {
		const Motorplek& m = b.motorboten[b.aan_stuur];
		const Vector3 p = m.boot->plek(), v = m.boot->snelheid();
		telt = !m.dek && !m.boot->vast;      // met een dek om op te lopen is het een groot schip
		return {"Jij", Vector2(p.x, p.z), Vector2(v.x, v.z), GD_PI * 0.5 - m.boot->koers(), Vaartuig::MOTOR, m.voor - m.achter};
	}
	const Vector3 v = b.vlet.get_world_velocity(), f = b.vlet.get_forward_xz();
	telt = !b.te_voet && b.vast == 0 && b.sleper < 0 && !b.ponton.bezig();
	const bool zeilt = getal(b.invoer["main_hoist"]) > 0.5 || getal(b.invoer["jib_hoist"]) > 0.5;
	return {"Jij", Vector2(b.vlet.pos.x, b.vlet.pos.z), Vector2(v.x, v.z), std::atan2(-getal(f.z), getal(f.x)), zeilt ? Vaartuig::ZEIL : Vaartuig::SPIER};
}

/// Afstand tussen de kielen van twee boten.
static double tussen(const Vaartuig& a, const Vaartuig& b) {
	constexpr double KIEL = 1.6;
	double d = 1e9;
	for (int i = -2; i <= 2; i++) for (int j = -2; j <= 2; j++) d = minf(d, (a.plek + a.boeg() * (KIEL * 0.5 * i)).distance_to(b.plek + b.boeg() * (KIEL * 0.5 * j)));
	return d;
}

void VletSpel::Binnen::Vrij::kijk() {
	bool telt = false;
	const Vaartuig ik = jij(telt);
	std::vector<Vaartuig> anderen = vaartuigen();
	b.sloepen->vaartuigen(anderen);
	std::vector<Vaartuig> alle = anderen;
	alle.push_back(ik);
	if (const int h = b.slepen->hulp.doet != Slepen::Hulp::WEG ? b.slepen->hulp.motor : -1; h >= 0) {      // voor de sleepboot van de computer wijken ze ook
		const Motorplek& m = b.motorboten[static_cast<size_t>(h)];
		const Vector3 p = m.boot->plek(), v = m.boot->snelheid();
		alle.push_back({m.naam, Vector2(p.x, p.z), Vector2(v.x, v.z), GD_PI * 0.5 - m.boot->koers(), Vaartuig::MOTOR, m.voor - m.achter});
	}
	const Vector2 wind = b.env.wind_vec();
	std::vector<double> sturen;
	for (const Boot& a : boten) sturen.push_back(a.schipper.stuurt);
	for (size_t i = 0; i < boten.size(); i++) {
		boten::Schipper& s = boten[i].schipper;
		s.wijk_koers = ruim_uitwijken(alle, i, {s.gewenst, s.wijk_koers, b.env.wind_from, sturen, &b.plas});
	}
	if (!telt || !wil_aan(VAARREGELS)) {
		scheids.raad.clear();
		return scheids.vergeet();
	}
	std::vector<std::string> geraakt;
	for (const Vaartuig& a : anderen) if (tussen(ik, a) < RAAK) geraakt.push_back(a.naam);
	for (const Oordeel& o : scheids.kijk(ik, anderen, wind, geraakt)) {
		if (o.soort == Oordeel::AANVARING) {
			const auto vorige = botste.find(o.met);
			const bool zelfde = vorige != botste.end() && b.env.sim_time - vorige->second < NABOTSEN;
			botste[o.met] = b.env.sim_time;
			if (zelfde) continue;
		}
		oordeel = o.zin;
		oordeel_goed = o.soort == Oordeel::GOED;
		oordeel_t = BLIJFT;
	}
}

void VletSpel::Binnen::Vrij::stap() {
	if (boten.empty()) return;
	kijk_t -= STAP;
	if (kijk_t <= 0.0) {
		kijk_t = KIJK;
		kijk();
	}
	bool telt = false;
	const Vaartuig ik = jij(telt);
	std::vector<boten::Buur> alle;
	if (ik.soort == Vaartuig::ZEIL) alle.push_back({ik.plek.x, ik.plek.y, ik.yaw});      // alleen zeilen houden de wind tegen
	const size_t eerst = alle.size();
	for (const Boot& a : boten) alle.push_back({a.schipper.boot.plek().x, a.schipper.boot.plek().y, a.schipper.boot.yaw()});
	for (size_t i = 0; i < boten.size(); i++) {
		std::vector<boten::Buur> anderen = alle;
		anderen.erase(anderen.begin() + static_cast<std::ptrdiff_t>(eerst + i));
		sleep_of_zeil(static_cast<int>(i), anderen);
		boten[i].vorig = boten[i].nieuw;
		boten[i].nieuw = stand_van(boten[i].schipper);
	}
}

void VletSpel::Binnen::Vrij::hinder(Botser& bij) {
	for (Boot& a : boten) bij.computerboot(a.schipper, a.vorig, a.nieuw);
}

/// Hangt hij achter een motorboot, dan zijn de zeilen neer en stuurt hij erachteraan; anders zeilt hij zijn rondje.
void VletSpel::Binnen::Vrij::sleep_of_zeil(int i, const std::vector<boten::Buur>& anderen) {
	Boot& a = boten[static_cast<size_t>(i)];
	boten::Schipper& s = a.schipper;
	const int id = Slepen::VRIJ + i;
	const bool hangt = b.slepen->achter_wie(id) >= 0 || b.langszij->vast(id), neer = hangt || a.strijkt > 0.0;
	a.strijkt = maxf(0.0, a.strijkt - STAP);
	a.hijs = move_toward(a.hijs, neer ? 0.0 : 1.0, STAP / HIJSTIJD);
	s.boot.gestreken = a.hijs < 0.5;
	if (!s.boot.gestreken) return s.stap(b.env, &b.plas, anderen, STAP);
	b.slepen->volg(id, s.boot, s.stand.roer, STAP);
	s.stand.zwaard = hangt ? 0.3 : 1.0;
	s.boot.stap(s.stand, b.env, &b.plas, anderen, STAP);
}

void VletSpel::Binnen::Vrij::in_de_weg(const Vector2& bij, Variant& uit) const {
	for (const Vaartuig& v : vaartuigen()) {
		if (v.plek.distance_to(bij) > HINDER) continue;
		const Vector2 half = v.boeg() * (HALF_LANG - HALF_BREED);
		uit.append(Variant::boek({{"a", v.plek - half}, {"b", v.plek + half}, {"r", HALF_BREED}, {"v", v.vaart}, {"boot", true}}));
	}
}

void VletSpel::Binnen::Vrij::maak(std::vector<AndereBoot>& uit, double t, double dt) const {
	for (size_t i = 0; i < boten.size(); i++) {
		uit[i].sleeplijn.clear();
		uit[i].vloot = boten[i].vloot;
		uit[i].naam.clear();
		uit[i].bemand = true;
		uit[i].scouts = 3;
		const BootStand s = meng(boten[i].vorig, boten[i].nieuw, t);
		b.maak_ander(uit[i], s, b.tuigen[0], {{boten[i].hijs, boten[i].hijs}});
		b.stuur_ander(uit[i], s.roer, dt);
		b.slepen->teken_zelf(Slepen::VRIJ + static_cast<int>(i), stand(uit[i].boot), t, uit[i].sleeplijn);
	}
}

void VletSpel::Binnen::Vrij::vul(Meters& m) const {
	m.voorrang = boten.empty() ? "" : oordeel_t > 0.0 ? oordeel : scheids.raad;
	m.voorrang_goed = oordeel_t > 0.0 ? oordeel_goed : !scheids.raad_wijken;
}

void VletSpel::laat_rondvaren(bool aan) { b->vrij->mag = aan; }

}  // namespace vletspel
