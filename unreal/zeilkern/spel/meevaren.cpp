// Wie waar zit in een motorboot, in- en uitstappen als passagier, en wat hun gewicht doet. Zie meevaren.h.
#include "meevaren.h"

#include "../eigen/zeiler.h"
#include "eigen.h"
#include "samen.h"
#include "slepen.h"
#include "uiterlijk.h"

namespace vletspel {

namespace {
constexpr double KILO = 75.0 * 9.81;           // N, even zwaar als de stuurman (bron/rib_physics.h)
constexpr double BANK = 1.0;                   // m: zo dicht bij een bank kun je gaan zitten
constexpr double UIT_V = 1.0, UIT_HARD = 2.5;  // m/s, zoals in vlet_motorboot.cpp
constexpr double OOG = 0.76, CAMERA = 0.45;    // m: ogen boven de bank, en wat de camera er zelf bij doet
}

std::vector<int> VletSpel::Binnen::Meevaren::bezet(int nr) const {
	const std::span<const Zitje> p = plekken(nr);
	std::vector<int> uit(p.size(), NIEMAND);
	if (p.empty()) return uit;
	struct Speler { int id, wie, wil; };
	std::vector<Speler> spelers;
	const Samen& s = *b.samen;
	if (motor == nr) spelers.push_back({s.aan() ? s.klant.welkom.id : 0, IK, zitje});
	if (s.aan()) for (const Samen::Ander& a : s.anderen) {
		if (Samen::vaart_mee(a) != nr) continue;
		int wil = 0;
		double ver = 1e9;
		for (size_t k = 0; k < p.size(); k++) {
			const double d = std::hypot(p[k].plek.x - a.toen.loper.x, p[k].plek.z - a.toen.loper.z);
			if (d < ver) ver = d, wil = static_cast<int>(k);
		}
		spelers.push_back({a.id, a.id, wil});
	}
	// kozen er twee tegelijk dezelfde plek, dan is die bij iedereen voor wie er het eerst was, en schuift de ander op
	std::sort(spelers.begin(), spelers.end(), [](const Speler& i, const Speler& j) { return i.id < j.id; });
	for (const Speler& i : spelers) {
		size_t k = static_cast<size_t>(clampi(i.wil, 0, static_cast<int>(p.size()) - 1));
		for (size_t n = 0; n < p.size() && uit[k] != NIEMAND; n++) k = (k + 1) % p.size();
		if (uit[k] == NIEMAND) uit[k] = i.wie;
	}
	int scouts = b.motorboten[static_cast<size_t>(nr)].maten;
	for (size_t k = 0, n = 0; k < p.size() && scouts > 0; k++) if (uit[k] == NIEMAND) uit[k] = SCOUT - static_cast<int>(n++), scouts--;
	return uit;
}

int VletSpel::Binnen::Meevaren::op_plek(int nr, int wie) const {
	const std::vector<int> l = bezet(nr);
	const auto i = std::find(l.begin(), l.end(), wie);
	return i == l.end() ? -1 : static_cast<int>(i - l.begin());
}

bool VletSpel::Binnen::Meevaren::iemand(int nr) const { return aan_boord(nr) > 0; }

int VletSpel::Binnen::Meevaren::aan_boord(int nr) const {
	const std::vector<int> l = bezet(nr);
	return static_cast<int>(l.size() - static_cast<size_t>(std::count(l.begin(), l.end(), NIEMAND)));
}

void VletSpel::Binnen::Meevaren::wissel() {
	Motorplek& m = b.motorboten[static_cast<size_t>(b.aan_stuur)];
	if (plekken(b.aan_stuur).empty()) {
		b.meters.bericht = "Op de " + m.naam + " zijn geen banken";
		return;
	}
	const std::vector<int> l = bezet(b.aan_stuur);
	const auto spelers = std::count_if(l.begin(), l.end(), [](int w) { return w > 0; });
	m.maten = m.maten + spelers >= static_cast<long>(l.size()) ? 0 : m.maten + 1;
	const long samen = m.maten + spelers + 1;
	b.meters.bericht = samen == 1 ? "Je vaart alleen" : "Met " + std::to_string(samen) + " mensen aan boord";
}

int VletSpel::Binnen::Meevaren::kies(int nr, const Vector3& bij) const {
	const std::vector<int> l = bezet(nr);
	const std::span<const Zitje> p = plekken(nr);
	int beste = -1;
	double ver = 1e9;
	for (size_t k = 0; k < p.size(); k++) {
		if (l[k] > 0) continue;
		const double d = std::hypot(p[k].plek.x - bij.x, p[k].plek.z - bij.z) + (l[k] <= SCOUT ? 100.0 : 0.0);
		if (d < ver) ver = d, beste = static_cast<int>(k);
	}
	return beste;
}

bool VletSpel::Binnen::Meevaren::stap_in(int nr) {
	const Motorplek& m = b.motorboten[static_cast<size_t>(nr)];
	const net::Speler* s = b.samen->schipper(nr);
	if (!s || m.dek || plekken(nr).empty()) return false;
	const int k = kies(nr, m.boot->houding().transposed() * (Vector3(b.loper.x, b.loper.y, b.loper.z) - m.boot->plek()));
	if (k < 0) {
		b.meters.bericht = "De " + m.naam + " zit vol";
		return true;
	}
	b.begin_overboord(false, nr);
	motor = nr;
	zitje = k;
	b.meters.bericht = "Je vaart mee met " + s->naam;
	return true;
}

int VletSpel::Binnen::Meevaren::bij_bank() const {
	if (zit() || !b.te_voet) return -1;
	for (int i = 0; i < static_cast<int>(b.motorboten.size()); i++) {
		const Motorplek& m = b.motorboten[static_cast<size_t>(i)];
		if (!m.dek || !m.dek->aan_boord || m.dek->binnen() || plekken(i).empty()) continue;
		const int k = kies(i, m.dek->lok);
		if (k < 0) return -1;
		const Vector3 p = plekken(i)[static_cast<size_t>(k)].plek;
		return std::hypot(p.x - m.dek->lok.x, p.z - m.dek->lok.z) < BANK ? k : -1;
	}
	return -1;
}

bool VletSpel::Binnen::Meevaren::ga_zitten() {
	const int k = bij_bank();
	if (k < 0) return false;
	motor = static_cast<int>(b.schip() - b.motorboten.data());
	zitje = k;
	return true;
}

void VletSpel::Binnen::Meevaren::enter() {
	const int nr = motor;
	Motorplek& m = b.motorboten[static_cast<size_t>(nr)];
	if (m.dek) return los();      // hij staat weer waar hij stond
	if (!b.samen->schipper(nr) && !b.slepen->stuurt(nr)) return b.in_motorboot_stappen(nr);
	double x = 0.0, z = 0.0;
	if (b.uit_motorboot(x, z, UIT_HARD, nr)) {
		const Vector3 p = m.boot->plek();
		b.loper.zet(b.kaart, x, z, std::atan2(x - p.x, -(z - p.z)), 0.0);
		b.lijf.volg(0.0, b.loper.stand());
		if (m.boot->vaart() <= UIT_V) b.begin_overboord(true, nr);
		else b.overboord.stop();
		b.meters.bericht = "Je bent uitgestapt";
	} else if (b.spring_af(nr)) b.meters.bericht = "Overboord!";
	else {
		b.meters.bericht = "Hier kun je niet uitstappen";
		return;
	}
	los();
}

void VletSpel::Binnen::Meevaren::volg() {
	if (!zit()) return;
	const Motorplek& m = b.motorboten[static_cast<size_t>(motor)];
	const int k = op_plek(motor, IK);
	if (!b.te_voet || m.weg || (m.dek && !m.dek->aan_boord) || k < 0) return los();
	zitje = k;
	const Zitje& q = plekken(motor)[static_cast<size_t>(k)];
	const Vector3 p = stand(b.motor_beeld[static_cast<size_t>(motor)].boot) * Vector3(q.plek.x, q.vloer, q.plek.z);
	b.loper.x = p.x;
	b.loper.y = p.y;
	b.loper.z = p.z;
	b.loper.koers = m.boot->koers();
	b.loper.vaart = 0.0;
	b.loper.zwemt = false;
}

double VletSpel::Binnen::Meevaren::oog() const {
	const Zitje& q = plekken(motor)[static_cast<size_t>(zitje)];
	return q.plek.y + OOG - q.vloer - CAMERA;
}

void VletSpel::Binnen::Meevaren::meters() const {
	Meters& m = b.meters;
	m.mee_motor = motor;
	m.mee_met.clear();
	m.kan_zitten = bij_bank() >= 0;
	m.stuur_vrij = false;
	m.aan_boord = m.aan_boord_max = 1;
	const int nr = zit() ? motor : b.aan_stuur;
	if (nr >= 0) {
		m.aan_boord += aan_boord(nr);
		m.aan_boord_max += static_cast<int>(plekken(nr).size());
	}
	if (zit()) {
		m.stuur_vrij = !b.motorboten[static_cast<size_t>(nr)].dek && !b.samen->schipper(nr) && !b.slepen->stuurt(nr);
		m.kan_in = m.bij_wiel = false;
		m.kan_motorboot.clear();
		m.bolder.clear();
		m.dek_sleep.clear();
		m.tros.clear();
	} else if (const int kan = b.kan_motorboot(); kan >= 0 && !m.kan_motorboot.empty() && !b.motorboten[static_cast<size_t>(kan)].dek && !plekken(kan).empty())
		if (const net::Speler* s = b.samen->schipper(kan)) m.mee_met = s->naam;
}

net::LoperStaat VletSpel::Binnen::Meevaren::mijn_staat() const {
	const Zitje& q = plekken(motor)[static_cast<size_t>(zitje)];
	return {q.plek.x, q.vloer, q.plek.z, -deg_to_rad(q.links), 0.0, 0.0, LijfStand::ZIT, eigen::NIETS_VAST, motor};
}

Variant VletSpel::Binnen::Meevaren::lading(int nr) const {
	Variant uit = Variant::lijst({});
	const std::vector<int> l = bezet(nr);
	for (size_t k = 0; k < l.size(); k++) if (l[k] != NIEMAND) uit.append(Variant::lijst({plekken(nr)[k].plek, Vector3(0.0, -KILO, 0.0)}));
	return uit;
}

void VletSpel::Binnen::Meevaren::teken(int nr, double dt, Bemanning& mensen, const Stand3& van_man, const Gevoel& g) {
	const std::vector<int> l = bezet(nr);
	const std::span<const Zitje> p = plekken(nr);
	for (size_t k = 0; k < l.size(); k++) {
		if (l[k] == NIEMAND) {
			mensen.verberg(k + 1);
			continue;
		}
		AanBoord::Stand& zo = houding[{b.motorboten[static_cast<size_t>(nr)].sleutel, static_cast<int>(k)}];
		if (zo.empty()) zo = zit_op(b.lijf, b.houdingen.boot[0].maat[k == 3 ? 2 : 1][p[k].plek.z < 0.0 ? 0 : 1], p[k]);
		const uint32_t scout = 4000u + static_cast<uint32_t>(nr * 10 + SCOUT - l[k]);
		eigen::Zeiler kleren = l[k] <= SCOUT ? eigen::iemand(static_cast<int>(scout)) : l[k] == IK ? b.eigen->p.zeiler : eigen::Zeiler();
		if (l[k] > 0) for (const Samen::Ander& a : b.samen->anderen) if (a.id == l[k] && a.uiterlijk) kleren = a.uiterlijk->zeiler;
		mensen.mee(dt, k + 1, zo, van_man, b.lijf, g, signf(p[k].plek.z), l[k] <= SCOUT ? scout : 5000u + static_cast<uint32_t>(l[k] + 1), kleren);
	}
}

}  // namespace vletspel
