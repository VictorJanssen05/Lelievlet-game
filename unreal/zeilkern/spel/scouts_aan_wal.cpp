// De scouts bij Maasgroep 18 en Stella Maris die hun eigen gang gaan (scripts/world/shore_scouts.gd).
// Wie waar zit of loopt en waar hij op let, staat in helling/thuis.cpp.
#include <algorithm>
#include <array>

#include "helling.h"
#include "../eigen/zeiler.h"

namespace vletspel {

using namespace helling;

namespace {
constexpr double ZICHT = 130.0;      // m: verder weg zijn ze te klein om te missen
constexpr double KIJKT = 60.0;        // m: verder weg telt een boot niet mee
constexpr double KANT = 9.0, LOS = 14.0;      // m van je boeg tot de kant: dan komt er iemand, en dan mag er weer iemand komen
constexpr double AANLEG_V = 1.7;      // m/s: wie harder gaat, vaart voorbij
constexpr double DRIJFT = 0.7, NAAST_KANT = 3.5;      // m/s, m: wie zo dicht langs de kant vaart, wil aanleggen
constexpr double STAP_IN = 0.42;      // m van de rand waar hij hurkt
constexpr double DEK = 0.16;          // m: zo hoog boven het dek zijn zijn handen, bij de bolder
constexpr double OP_RAND = 0.40, BANK = 0.47;      // m die hij naar voren schuift als hij op de rand gaat zitten, en hoe hoog een bank is
constexpr double KNIPT = 15.0;        // m/s: harder kan niet, dan is hij ergens anders neergezet
constexpr int IK = 0, VLET = 1, ANDER = 10, MOTOR = 100;      // Ziet::id
constexpr LijfStand::Soort DOET[] = {LijfStand::GANG, LijfStand::ZIT, LijfStand::GANG, LijfStand::ZWAAI};      // Helper::Doet
}

Lijf& VletSpel::Binnen::Helling::lijf_van(size_t i) {
	if (!lijven[i]) {
		lijven[i] = std::make_unique<Lijf>(b.lijf);
		lijven[i]->word(200u + static_cast<uint32_t>(i));      // ieder doet uit zichzelf iets anders
	}
	return *lijven[i];
}

void VletSpel::Binnen::Helling::zet_thuis(double dt, std::vector<AndereLoper>& uit) {
	const Vector2 ik = b.mijn_plek();
	// wie een andere speler helpt, is niet ook nog thuis
	for (size_t i = static_cast<size_t>(ander.helpers); i < hulp.wie.size(); i++) {
		const Helper& h = hulp.wie[i];
		if (h.helpt()) continue;
		double x = 0.0, z = 0.0;
		t.naar_kaart(h.p, x, z);
		if (ik.distance_to(Vector2(x, z)) > ZICHT) continue;
		Lijf& l = lijf_van(i);
		l.volg(dt, {h.fase == Helper::THUIS ? DOET[h.doet] : LijfStand::GANG, h.vaart, 0.0, h.praat});
		l.kijk(h.kop, h.op);
		const Grond g = b.kaart.op(x, z);
		const double schuif = h.laag / BANK * h.zit;      // op de rand: vooruit en omlaag, met zijn benen over de kant
		double vx = x, vz = z;
		t.naar_kaart({h.p.a + h.kijk_a * OP_RAND * schuif, h.p.d + h.kijk_d * OP_RAND * schuif}, vx, vz);
		const double y = (g.water ? KADE : g.hoogte) - h.laag * h.zit, koers = t.koers(h.kijk_a, h.kijk_d);
		if (h.buk > 0.0 && hulp.aan_lijn() == &h) {      // met twee handen bij de lijn op de rand
			const double ver = std::fmin(0.5, afstand(h.p, hulp.lijn_plek()));
			l.hurk(smoothstep(0.0, 1.0, h.buk), {ver - 0.05, DEK, -0.07}, {ver + 0.03, DEK, 0.07});
		}
		uit.push_back({{vx, y, vz}, koers, &l, h.zegt, b.boot_nr, eigen::iemand(static_cast<int>(i)), "", {}, true});
	}
}

void VletSpel::Binnen::Helling::kijk_rond(double dt) {
	if (!er) return;
	hulp.ziet.clear();
	for (auto& [id, q] : zag) q.nu = false;
	const Vector2 ik = b.mijn_plek();
	Vector2 hier;
	{
		double x = 0.0, z = 0.0;
		t.naar_kaart({12.0, 0.0}, x, z);
		hier = Vector2(x, z);
	}
	const auto zie = [&](int id, const Vector2& p, double hoog) {
		if (p.distance_to(hier) > KIJKT) return;
		const auto [plek, nieuw] = zag.try_emplace(id, Zag{p, 0.0, true});
		Zag& q = plek->second;
		const double v = dt > 0.0 ? p.distance_to(q.p) / dt : 0.0;
		if (!nieuw && v < KNIPT) q.v += (v - q.v) * minf(1.0, dt * 3.0);
		q.p = p;
		q.nu = true;
		hulp.ziet.push_back({id, t.naar_terrein(p.x, p.y), q.v, hoog, id != IK});
	};
	if (b.te_voet) zie(IK, ik, 1.6);
	else if (b.aan_stuur < 0) zie(VLET, Vector2(b.vlet.pos.x, b.vlet.pos.z), 0.3);
	for (const AndereBoot& a : b.anderen) if (a.bemand && !a.kaal) zie(ANDER + a.vloot, Vector2(a.boot.plek.x, a.boot.plek.z), 0.3);
	for (size_t i = 0; i < b.motorboten.size(); i++) {
		const Motorplek& m = b.motorboten[i];
		if (m.weg || (static_cast<int>(i) != b.aan_stuur && !m.volgt)) continue;
		const Vector3 p = m.boot->plek();
		zie(MOTOR + static_cast<int>(i), Vector2(p.x, p.z), 0.8);
	}
	std::erase_if(zag, [](const auto& q) { return !q.second.nu; });
	vraag_lijn(dt);
}

/// Leg je rustig aan bij Maasgroep 18, dan komt er iemand om je lijn aan te pakken.
void VletSpel::Binnen::Helling::vraag_lijn(double dt) {
	const bool zelf = !b.bezig() && !b.te_voet && b.aan_stuur < 0 && b.sleper < 0 && !droog();
	if (hulp.aan_lijn() && (!zelf || b.vast != 0)) hulp.lijn_klaar(zelf && b.vast == 1);
	lijn_t -= dt;
	if (!zelf || lijn_t > 0.0) return;
	lijn_t = 0.4;
	const Vector3 neus = b.vlet.get_boat_basis() * b.boeg + b.vlet.pos;
	const Vector2 p(neus.x, neus.z);
	const Plek op = t.naar_terrein(p.x, p.y);
	if (op.a < -12.0 || op.a > 45.0 || op.d < -8.0 || op.d > 55.0) {
		lijn_mag = true;
		return hulp.lijn_klaar(false);
	}
	const Vector3 langs = b.vlet.get_boat_basis() * Vector3(1.0, 0.0, 0.0);
	double best = 1e9;
	Vector2 rand;
	for (const Vorm& v : b.vormen) {
		const Vector2 d = v.b - v.a;
		const double lang = d.length();
		if (lang < 1.5 || v.boot) continue;
		const Vector2 q = v.a + d * (clampf((p - v.a).dot(d) / lang, 0.0, lang) / lang), af = p - q;
		const double ver = af.length() - v.r;
		if (ver >= best || af.length() < 0.01) continue;
		best = ver;
		rand = q + af / af.length() * v.r;
	}
	if (b.vast == 1 && !b.landvasten.empty()) return;
	if (best > LOS) lijn_mag = true;
	const double v = std::hypot(b.vlet.u, b.vlet.v);
	if (hulp.aan_lijn() && (best > LOS || v > AANLEG_V * 1.4)) return hulp.lijn_klaar(false);
	if (best > KANT || v > AANLEG_V || (!lijn_mag && !hulp.aan_lijn())) return;
	const Vector2 in = (rand - p).normalized();
	if (!hulp.aan_lijn() && v > DRIJFT && best > NAAST_KANT && in.x * langs.x + in.y * langs.z < 0.25) return;      // hij vaart erlangs, niet erheen
	const Plek r = t.naar_terrein(rand.x, rand.y), hij = t.naar_terrein(rand.x + in.x * STAP_IN, rand.y + in.y * STAP_IN);
	if (!t.vloer(hij) || t.geblokt(hij, 0.3)) return;
	if (hulp.pak_lijn(r, hij)) lijn_mag = false;
}

}  // namespace vletspel
