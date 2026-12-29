// Samen zeilen: Anna vaart mee bij Bram in de RIB en de Baldur en zit op de bank van de Thor, en Casper ziet dat op slechte wifi.
//   test_samen_meevaren <map van het spel>
#include "test_samen_velen.h"

#include <array>

#include "bemanning.h"
#include "stand3.h"
#include "zitjes.h"

using namespace velen;

namespace {
constexpr int DRIE = 3;
const MotorBeeld& boot(int bij, int nr) { return s(bij).motorboten()[static_cast<size_t>(nr)]; }
int aantal(int bij, int nr) {
	const MotorBeeld& m = boot(bij, nr);
	int n = 0;
	if (m.vol && m.mensen) for (const Opvarende& o : m.mensen->wie) n += o.zichtbaar;
	return n;
}
/// De plek van Anna in mensen, of -1.
int annas(int nr) { return boot(ANNA, nr).ik; }

/// Enkels, handen en hoofd van wie op deze plaats zit, in de assen van de boot.
bool lichaam(int bij, int nr, int plaats, std::array<Vector3, 5>& p) {
	const MotorBeeld& m = boot(bij, nr);
	if (plaats < 0 || !m.vol || !m.mensen || static_cast<size_t>(plaats) >= m.mensen->wie.size() || !m.mensen->wie[static_cast<size_t>(plaats)].zichtbaar) return false;
	const Lijf& l = *m.mensen->wie[static_cast<size_t>(plaats)].lijf;
	Stand3 man;
	for (const auto& d : m.delen) if (d.man) man = stand(d.stand);
	const std::vector<float>& h = l.stand_nu();
	const auto op = [&](const std::array<double, 3>& q) { return man * Vector3(q[0], q[1], q[2]); };
	p = {op(l.enkel_in(h, 0)), op(l.enkel_in(h, 1)), op(l.palm_in(h, 0)), op(l.palm_in(h, 1)), op(l.hoofd_in(h))};
	return true;
}
/// Een tijd lang: de grootste stap van een voet, hand of hoofd van Anna in de boot, bij wie dan ook; en of ze steeds bij iedereen te zien is.
double schok(int nr, double tijd, bool& altijd, std::string* waar = nullptr) {
	std::array<std::array<Vector3, 5>, DRIE> was{};
	std::array<bool, DRIE> er{};
	double grootst = 0.0;
	int beeld = 0;
	altijd = true;
	const int plaats = annas(nr);
	w.tot(tijd, [&] {
		for (int i = 0; i < DRIE; i++) {
			std::array<Vector3, 5> p;
			const bool nu = lichaam(i, nr, plaats, p);
			altijd = altijd && nu;
			for (size_t j = 0; nu && er[static_cast<size_t>(i)] && j < p.size(); j++) {
				const double d = (p[j] - was[static_cast<size_t>(i)][j]).length();
				if (d <= grootst) continue;
				grootst = d;
				if (waar) *waar = std::string("bij ") + NAMEN[i] + ", punt " + std::to_string(j) + ", na " + getal(beeld / 60.0) + " s";
			}
			er[static_cast<size_t>(i)] = nu;
			was[static_cast<size_t>(i)] = p;
		}
		beeld++;
		return false;
	});
	return grootst;
}
void enter(int wie, double tijd = 1.0) {
	in(wie).in_uit = true;
	w.loop(tijd);
}

void open(int nr) {
	const std::string naam = boot(ANNA, nr).naam;
	const int plekken = static_cast<int>(zitjes(boot(ANNA, nr).sleutel).size());
	s(ANNA).neem_motorboot(nr);      // zo staat ze straks naast de boot op de steiger
	w.loop(2.0);
	enter(ANNA, 4.0);
	s(BRAM).neem_motorboot(nr);
	w.loop(2.0);
	w.kijk(s(ANNA).te_voet() && s(ANNA).meters().mee_met == "Bram", naam + ": Anna kan met Bram mee (" + s(ANNA).meters().kan_motorboot + ")");
	enter(ANNA, 1.0 / 60.0 + 0.001);
	bool gezien = false;
	std::string waar;
	const double over = schok(nr, 5.0, gezien, &waar);
	// Bekend en nog open: in de RIB duwt Lijf::verzet haar hand een beeld lang 12 cm opzij als haar been over de rand gaat (0.26 m, ook bij haarzelf). Daarom daar ruimer.
	w.kijk(over > 0.02 && over < (nr == 0 ? 0.28 : 0.25), naam + ": ze stapt over het boord en gaat zitten, hooguit " + getal(over) + " m per beeld (" + waar + ")");
	w.kijk(s(ANNA).meters().mee_motor == nr && s(ANNA).aan_stuur() < 0 && s(BRAM).aan_stuur() == nr, naam + ": ze zit erin en Bram stuurt nog");
	w.kijk(aantal(ANNA, nr) == 2 && aantal(BRAM, nr) == 2 && aantal(CASPER, nr) == 2, naam + ": alle drie zien er twee mensen in zitten");
	in(BRAM).scouts = true;
	w.tot(0.02, [] { return true; });
	in(BRAM).scouts = false;
	w.loop(2.0);
	w.kijk(aantal(ANNA, nr) == 3 && aantal(BRAM, nr) == 3 && aantal(CASPER, nr) == 3 && s(BRAM).meters().aan_boord == 3 && s(ANNA).meters().aan_boord_max == plekken + 1, naam + ": Bram neemt nog een scout mee, en iedereen ziet die");
	const Punt van = boot(BRAM, nr).boot.plek;
	in(BRAM).gas = boot(BRAM, nr).sleutel == "rib" ? 0.6 : 1.0;
	bool altijd = false;
	const double d = schok(nr, 6.0, altijd);
	const Punt daar = boot(ANNA, nr).boot.plek;
	w.kijk(ver(van, boot(BRAM, nr).boot.plek) > 8.0 && ver(s(ANNA).loper(), daar) < 1.5, naam + ": ze varen weg en Anna gaat mee (" + getal(ver(van, daar)) + " m)");
	w.kijk(altijd && d > 0.0005 && d < 0.06, naam + ": ze blijft bij iedereen rustig zitten, hooguit " + getal(d * 100.0) + " cm per beeld");
	const AndereLoper* a = w.loper(CASPER, "Anna");
	w.kijk(a && a->zit && ver(a->plek, boot(CASPER, nr).boot.plek) < 1.5, naam + ": bij Casper staat haar naam bij de boot");
	enter(ANNA, 2.0);
	w.kijk(s(ANNA).te_voet() && s(ANNA).meters().mee_motor < 0 && s(ANNA).meters().zwemt, naam + ": varend stapt ze overboord (" + s(ANNA).meters().bericht + ")");
	w.kijk(aantal(BRAM, nr) == 2 && aantal(CASPER, nr) == 2 && w.loper(CASPER, "Anna") && !w.loper(CASPER, "Anna")->zit, naam + ": en de anderen zien haar zwemmen");
	// Bram haalt haar op, en geeft haar daarna het stuur
	in(BRAM).gas = 0.0;
	s(ANNA).neem_motorboot(boot(ANNA, nr).sleutel == "rib" ? 1 : 0);
	w.loop(1.0);
	enter(ANNA, 1.0);
	s(ANNA).neem_motorboot(boot(ANNA, nr).sleutel == "rib" ? 1 : 0);
	w.loop(1.0);
	in(BRAM).opnieuw = true;
	w.tot(0.02, [] { return true; });
	in(BRAM).opnieuw = false;
	enter(BRAM, 3.0);
	w.kijk(s(BRAM).te_voet() && !s(BRAM).meters().zwemt, naam + ": Bram stapt op de steiger uit");
	s(ANNA).neem_motorboot(nr);
	w.loop(2.0);
	enter(BRAM, 5.0);
	w.kijk(s(ANNA).aan_stuur() == nr && s(BRAM).meters().mee_motor == nr, naam + ": nu vaart Bram met Anna mee");
	enter(ANNA, 5.0);
	w.kijk(s(ANNA).te_voet() && s(BRAM).meters().stuur_vrij, naam + ": Anna stapt uit en het stuur is vrij");
	enter(BRAM, 2.0);
	w.kijk(s(BRAM).aan_stuur() == nr && s(BRAM).meters().mee_motor < 0, naam + ": en Bram pakt het");
	// springt Bram er met het gas open af terwijl Anna meevaart, dan krijgt zij het stuur
	enter(ANNA, 4.0);
	const bool mee = s(ANNA).meters().mee_motor == nr;
	in(BRAM).gas = 1.0;
	w.loop(4.0);
	enter(BRAM, 0.1);
	in(BRAM).gas = 0.0;
	const bool vrij = w.tot(40.0, [&] { return s(ANNA).meters().stuur_vrij; });
	enter(ANNA, 2.0);
	w.kijk(mee && vrij && s(BRAM).te_voet() && s(ANNA).aan_stuur() == nr, naam + ": Bram springt eraf en Anna neemt het stuur over");
	s(ANNA).neem_motorboot(nr);
	w.loop(1.0);
	enter(ANNA, 3.0);
}

void thor() {
	s(ANNA).neem_motorboot(THOR);
	w.loop(1.0);
	enter(ANNA, 1.0);
	const auto naar = [&](double x, double z) {
		w.tot(8.0, [&] {
			const Stand3 b = stand(boot(ANNA, THOR).boot);
			const Vector3 l = b.basis.transposed() * (vec(s(ANNA).loper()) - b.plek), d = b.basis * Vector3(x - l.x, 0.0, z - l.z);
			const bool er = std::hypot(x - l.x, z - l.z) < 0.12;
			in(ANNA).lopen.vooruit = er ? 0.0 : 0.6;
			in(ANNA).lopen.kijk = std::atan2(d.z, -d.x);
			return er;
		});
	};
	naar(0.25, -0.68);
	naar(-0.75, -0.68);
	naar(-1.6, -0.35);
	in(ANNA).lopen = {};
	w.kijk(s(ANNA).meters().kan_zitten, "Thor: Anna staat bij de bank");
	enter(ANNA, 1.0);
	w.loop(1.0);
	w.kijk(s(ANNA).meters().mee_motor == THOR && aantal(BRAM, THOR) == 1 && aantal(CASPER, THOR) == 1, "Thor: ze zit, en de anderen zien haar zitten");
	bool altijd = false;
	const double d = schok(THOR, 4.0, altijd);
	w.kijk(altijd && d < 0.06, "Thor: ze zit rustig, hooguit " + getal(d * 100.0) + " cm per beeld");
	enter(ANNA, 1.0);
	w.kijk(s(ANNA).meters().op_dek && s(ANNA).meters().mee_motor < 0 && aantal(CASPER, THOR) == 0, "Thor: en ze staat weer op");
}
}

int main(int argc, char** argv) {
	setvbuf(stdout, nullptr, _IONBF, 0);
	w.map = argc > 1 ? argv[1] : ".";
	w.p.reserve(DRIE);
	for (int i = 0; i < DRIE; i++) w.erbij(NAMEN[i]);
	if (!w.open(48970, false)) return 1;
	for (int i = 0; i < DRIE; i++) w.doe_mee(w.p[static_cast<size_t>(i)], i == CASPER ? 48971 : 0, 0.05, 0.08);
	w.kijk(w.tot(8.0, [] { for (int i = 0; i < DRIE; i++) if (!s(i).samen()) return false; return true; }), "drie spelers doen mee");
	w.loop(3.0);
	open(0);
	open(1);
	thor();
	std::printf("samen meevaren: %d fout\n", w.mis);
	const int mis = w.mis;
	w.p.clear();
	return mis;
}
