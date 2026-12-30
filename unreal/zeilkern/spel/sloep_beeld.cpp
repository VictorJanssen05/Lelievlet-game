// Hoe een sloep eruitziet: waar hij ligt, wie erin zit, zijn kielzog en zijn motor. De plekken aan boord horen bij gereedschap/jachten/maak_sloepen.py.
#include "../eigen/zeiler.h"
#include "samen.h"
#include "sloepen.h"
#include "zitjes.h"

namespace vletspel {

namespace {
constexpr double VLOER = 0.10, ZIT = 0.54;                                 // m
const Vector3 STUURWIEL(-0.777, 1.022, 0.34), GASHENDEL(-0.746, 0.998, 0.578);     // zo ver van de stuurman als in de Baldur, want zo staat hij
const Vector3 MAN(-1.10, VLOER, 0.34), AS(-0.6548, 0.7558, 0.0);
constexpr double DRAAIT = 4.0, HENDEL_OM = -0.85, VOL = 4.0;               // rad van het wiel bij vol roer, rad van de hendel bij vol gas, en m/s bij vol gas
const Zitje GAST[SloepBeeld::MENSEN - 1] = {{{0.55, ZIT, -0.88}, -72.0, 0.42, VLOER}, {{-0.35, ZIT, -0.90}, -84.0, 0.40, VLOER}};
constexpr double HOOFD = 1.95, HOOFD_ZIT = 1.13;                           // m boven zijn voeten of de bank
const RompVak SLOEPROMP = {-3.40, -0.44, 6.80, 1.60, 1.30};                     // VAK in maak_sloepen.py
constexpr double STATIONAIR = 850.0, PER_MS = 420.0;                       // toeren van de diesel, een schatting

Stand3 terug(const Stand3& s) {
	const Basis t = s.basis.transposed();
	return {t, t * (s.plek * -1.0)};
}
}

Punt SloepBeeld::mond(int wie) const {
	const Vector3 p = wie < 1 || wie >= MENSEN ? MAN + Vector3(0.0, HOOFD, 0.0) : GAST[wie - 1].plek + Vector3(0.0, HOOFD_ZIT, 0.0);
	return punt(stand(boot) * p);
}

/// t: hoe ver tussen de vorige rekenstap en deze.
void VletSpel::Binnen::Sloepen::teken(double t, double dt) {
	std::vector<SloepBeeld> was;
	was.swap(beeld);
	const auto pose = b.houdingen.motor.find("baldur");
	if (pose == b.houdingen.motor.end()) return;
	for (const Sloep& s : lijst) {
		const auto oud = std::find_if(was.begin(), was.end(), [&](const SloepBeeld& q) { return q.mensen && q.mensen.get() == s.mensen.get(); });
		SloepBeeld uit = oud != was.end() ? *oud : SloepBeeld();
		if (!uit.mensen) uit.mensen = s.mensen;
		uit.kleur = s.nr % SloepBeeld::KLEUREN;
		const BootStand &v = s.vorig, &n = s.nu;
		const Vector2 p = v.plek + (n.plek - v.plek) * t;
		const double yaw = v.yaw + wrapf(n.yaw - v.yaw, -GD_PI, GD_PI) * t;
		const Basis stand_ = draai_y(yaw) * Basis(Vector3(0.0, 0.0, 1.0), lerpf(v.duik, n.duik, t)) * Basis(Vector3(1.0, 0.0, 0.0), lerpf(v.helling, n.helling, t));
		uit.boot = houding({stand_, Vector3(p.x, lerpf(v.hoogte, n.hoogte, t), p.y)});
		Stuurwerk w;
		w.soort = Stuurwerk::WIEL;
		w.as = AS;
		w.hoek = -DRAAIT * lerpf(v.roer, n.roer, t);
		w.gas = clampf(s.vaart / VOL, -1.0, 1.0);
		const Stand3 hendel{Basis(Vector3(0.0, 0.0, 1.0), HENDEL_OM * w.gas), GASHENDEL}, van_man = terug({Basis(), MAN});
		uit.wiel = houding({Basis(AS.normalized(), w.hoek), STUURWIEL});
		uit.hendel = houding(hendel);
		uit.man = houding({Basis(), MAN});
		w.rust = w.nu = van_man * Stand3{Basis(), STUURWIEL};
		if (const Hendel* q = hendel_van("baldur")) {
			w.hendel = true;
			w.hendel_vast = q->vast;
			w.opzij = q->opzij;
			w.draai = q->draai;
			w.knop = van_man * (hendel * q->knop);
		}
		w.hoog = uit.boot.plek.y;
		Gevoel g = uit.mensen->voel(dt, uit.boot.x.x, uit.boot.x.y, uit.boot.x.z, uit.boot.z.y);
		w.helling = g.helling;
		b.zoek_buur(g, uit.boot);      // ze kijken naar jullie
		const int nummer = 6000 + s.nr * 10;
		uit.mensen->stuur_motor(dt, pose->second, b.lijf, g, nummer, w);
		uit.mensen->kleed(eigen::iemand(nummer));
		for (int k = 0; k < SloepBeeld::MENSEN - 1; k++) {
			if (zit[k].empty()) zit[k] = zit_op(b.lijf, b.houdingen.boot[0].maat[k == 0 ? 1 : 2][0], GAST[k]);
			uit.mensen->mee(dt, static_cast<size_t>(k) + 1, zit[k], van_man, b.lijf, g, -1.0, static_cast<uint32_t>(nummer + k + 1), eigen::iemand(nummer + k + 1));
		}
		beeld.push_back(std::move(uit));
	}
}

/// Schuim bij de boeg en woelig water achter hem.
void VletSpel::Binnen::Sloepen::zog(double dt) const {
	for (int k = 0; k < Schroefwater::SLOEPEN; k++) {
		if (k < static_cast<int>(beeld.size())) b.volg_kielzog(Schroefwater::ZEILERS + k, beeld[static_cast<size_t>(k)].boot, LANG * 0.5, BREED * 0.5, dt);
		else b.zog[Schroefwater::ZEILERS + k].er = false;
	}
}

void VletSpel::Binnen::Sloepen::romp(Rompen& uit) const {
	static const int SLOEP = Rompen::vorm("sloep");
	for (const SloepBeeld& s : beeld) uit.erbij(SLOEP, s.boot, SLOEPROMP);
}

/// Een rustige diesel; hoor je er meer van die soort, dan telt de dichtstbijzijnde.
void VletSpel::Binnen::Sloepen::luister(KlankStand& uit) const {
	KlankStand::Motor& luidst = uit.motor[static_cast<int>(motorklank("thor"))];
	for (size_t k = 0; k < beeld.size() && k < lijst.size(); k++) {
		const Punt p{beeld[k].boot.plek.x, beeld[k].boot.plek.y + 0.3, beeld[k].boot.plek.z};
		const double ver = std::hypot(p.x - uit.oor.x, p.y - uit.oor.y, p.z - uit.oor.z), vaart = absf(lijst[k].vaart);
		if (luidst.toeren < 1.0 || ver < luidst.ver) luidst = {STATIONAIR + PER_MS * vaart, clampf(vaart / VOL, 0.0, 1.0), ver, p};
	}
}

const std::vector<SloepBeeld>& VletSpel::sloepen() const { return b->sloepen->beeld; }

/// -sloepfoto: 0 je vlet vlakbij een sloep op de plas, 1 een sloep die net bij het Kralingseverlaat aankomt.
void VletSpel::sloep_foto(int keer) {
	Binnen::Sloepen& q = *b->sloepen;
	if (!b->plas.route) return;
	q.lijst.clear();
	q.beeld.clear();
	const Binnen::Sloepen::Sloep& s = q.zet(keer, keer == 0 ? 2300.0 : 0.0);
	Vector2 r = s.boeg(), daar = s.nu.plek + r * 14.0 + Vector2(-r.y, r.x) * 11.0;
	if (keer != 0) {
		const std::shared_ptr<const SloepWeg> w = s.weg;
		const double m = w->sluis[0].wacht - 20.0;
		q.lijst.clear();
		q.zet(keer, m);
		daar = w->op(m - 45.0);
		r = w->langs(m - 45.0);
	}
	zet_start(getal(daar.x), getal(daar.y), std::atan2(getal(r.x), -getal(r.y)) * 180.0 / GD_PI);
}

}  // namespace vletspel
