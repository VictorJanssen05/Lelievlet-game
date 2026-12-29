// De boot op de botenkar: vangen, omhoog, over het erf en in de loods (scripts/gameplay/helling_mode.gd en loods_mode.gd). De regels staan in helling/.
#include "helling.h"
#include "loods.h"
#include "samen.h"

namespace vletspel {

using namespace helling;

namespace { constexpr double ZAKT = 1.5; }      // m/s

void VletSpel::Binnen::Helling::begin(const Variant& g) {
	beeld.er = er = b.vloot == &boten::DE_PLAS && g.has("nul") && g.has("langs") && g.has("uit");      // Unreal maakt de kar en de deuren al voor het eerste beeld
	b.kaart.anders = nullptr;
	b.vlet.water_override = nullptr;
	if (!er) return;
	for (int i = 0; i < 2; i++) {
		t.nul[i] = getal(g["nul"][i]);
		t.langs[i] = getal(g["langs"][i]);
		t.uit[i] = getal(g["uit"][i]);
	}
	t.kaart = &b.kaart;
	b.kaart.anders = [this](double x, double z) { return t.muur(x, z); };
	b.kaart.hoger = [this](double x, double z) { return t.hoger(x, z); };
	b.vlet.water_override = [this](double x, double z) { return t.geul(x, z); };
	werk_los();
}

/// +1 = de boeg recht de kant op, -1 = recht het water op.
double VletSpel::Binnen::Helling::recht() const {
	const Vector3 f = b.vlet.get_forward_xz();
	return -(f.x * t.uit[0] + f.z * t.uit[1]);
}

void VletSpel::Binnen::Helling::zet_droog(bool ja) {
	if (ja == kar.droog) return;
	kar.droog = ja;
	BoatPhysics& v = b.vlet;
	v.u = v.v = v.r = v.vy = v.p_roll = v.q_pitch = 0.0;
	if (!ja) return;
	b.invoer["main_hoist"] = b.invoer["jib_hoist"] = 0.0;
	v.main_hoist = v.jib_hoist = 0.0;
	b.meters.vaart_ms = 0.0;
}

/// De boot is van de kar af, en die staat weer klaar onder water.
void VletSpel::Binnen::Helling::laat_vrij() {
	kar.vast = mag_vast = false;
	zet_droog(false);
	kar.d = D_ONDER;
	laat_los();
}

/// Vaar je goed boven de kar, dan hoort de boot bij de kar.
void VletSpel::Binnen::Helling::probeer_vast() {
	const Plek p = boot_plek();
	const BoatPhysics& v = b.vlet;
	if (!boven_de_kar(p, recht(), std::hypot(v.u, v.v))) {
		mag_vast = mag_vast || p.d > 0.8 || afstand(p, {SLIP_A, 0.0}) > 9.0;
		return;
	}
	if (ander.er || !mag_vast || kar.d < D_ONDER - 0.01 || b.te_voet || b.aan_stuur >= 0 || b.sleper >= 0) return;
	b.invoer["board"] = 0.0;      // het zwaard gaat vanzelf op, anders raakt het de kar
	if (v.board > 0.3) return;
	kar.vast = true;
	kar.boeg_land = recht() > 0.0;
	b.vast = 1;
	b.landvasten.clear();
	uit_loods = -1;
	zeg("Je ligt boven de kar!");
}

/// De boot op de balken: voor- en achterkant rusten op de kar of drijven nog. Drijft hij, dan houdt de kar hem alleen op zijn plek.
void VletSpel::Binnen::Helling::draag(double dt) {
	BoatPhysics& v = b.vlet;
	double x = 0.0, z = 0.0, schuin = 0.0;
	t.naar_kaart({SLIP_A, kar.d}, x, z);
	const double yaw = GD_PI * 0.5 - t.koers(0.0, kar.boeg_land ? -1.0 : 1.0);
	zet_droog(kar.rust(boot()));
	const double k = minf(1.0, dt * (kar.droog ? 8.0 : 1.5));
	v.pos.x = lerpf(v.pos.x, x, k);
	v.pos.z = lerpf(v.pos.z, z, k);
	v.yaw += wrapf(yaw - v.yaw, -GD_PI, GD_PI) * k;
	if (!kar.droog) {
		v.u *= 1.0 - k;
		v.v *= 1.0 - k;
		v.r *= 1.0 - k;
		return;
	}
	v.pos.y = lerpf(v.pos.y, kar.boot_y(boot(), schuin), k);
	v.pitch = lerpf(v.pitch, kar.boeg_land ? schuin : -schuin, k);
	v.phi = lerpf(v.phi, 0.0, k);
}

void VletSpel::Binnen::Helling::stap_rails(double dt) {
	if (kar.vast && afstand(boot_plek(), {SLIP_A, kar.d}) > 6.0) laat_vrij();      // opnieuw begonnen, of een andere boot genomen
	if (kar.vast && b.vast == 0) {
		// losgegooid: de scouts aan de kant geven je een duw het water op
		b.vlet.u = kar.boeg_land ? -0.9 : 0.9;
		const bool achteruit = kar.boeg_land;
		laat_vrij();
		zeg(achteruit ? "Los! Je glijdt achteruit de helling af" : "Los! Je glijdt de helling af");
	} else if (!kar.vast) probeer_vast();
	if (!kar.vast && !kar.trekt && !b.te_voet && b.aan_stuur < 0 && bij_helling(boot_plek())) kar.d = minf(D_ONDER, kar.d + ZAKT * dt);      // je komt eraan: ze laten hem zakken
	const Kar::Klaar klaar = kar.rij(dt, wil_rij, 1 + hulp.bezig(), boot());
	touw_kracht = kar.kracht;
	if (klaar == Kar::BOVEN) {
		zeg(kar.vast ? "De boot staat op de kant!" : "De lege kar staat op de kant");
		laat_los(true);
	} else if (klaar == Kar::ONDER) {
		zeg(kar.vast ? "De boot drijft weer" : "De kar staat klaar onder water");
		laat_los();
	}
	if (kar.vast) draag(dt);
}

double VletSpel::Binnen::Helling::kar_op(const Stand& s) const {
	const Plek f = voorkant(s.hoek);
	return 0.5 * (t.hoogte({s.a + f.a * AS, s.d + f.d * AS}) + t.hoogte({s.a - f.a * AS, s.d - f.d * AS}));
}

/// De boot op de kar over het erf, of op zijn plek in de loods. k: hoe snel hij goed gaat staan, 1 = meteen.
void VletSpel::Binnen::Helling::zet_boot(double k) {
	BoatPhysics& v = b.vlet;
	const Plek f = voorkant(erf.kar.hoek);
	const double kant = kar.boeg_land ? 1.0 : -1.0;
	double x = 0.0, z = 0.0;
	t.naar_kaart({erf.kar.a, erf.kar.d}, x, z);
	v.pos = Vector3(x, lerpf(v.pos.y, boot_hoogte(boot()) + (erf.plek < 0 ? kar_op(erf.kar) - KADE : 0.0), k), z);
	v.yaw = GD_PI * 0.5 - t.koers(f.a * kant, f.d * kant);
	v.pitch = lerpf(v.pitch, 0.0, k);
	v.phi = lerpf(v.phi, 0.0, k);
}

void VletSpel::Binnen::Helling::stap_erf(double dt) {
	if (erf.plek >= 0 && afstand(boot_plek(), {LOODS_PLEK[erf.plek].a, LOODS_PLEK[erf.plek].d}) > 3.0) {
		erf.plek = -1;      // opnieuw begonnen: de boot ligt weer in het water
		zet_droog(false);
	}
	if (!erf.vrij) return;
	if (afstand(boot_plek(), {erf.kar.a, erf.kar.d}) > 6.0) {
		erf.stop();
		laat_vrij();
		return;
	}
	if (erf.schuift()) {
		const Erf::Klaar klaar = erf.schuif(dt);
		if (klaar == Erf::GEPARKEERD) {
			zet_boot(1.0);
			kar.vast = false;
			kar.d = D_ONDER;
			laat_los(true);
			zeg("De boot staat op plek " + std::to_string(erf.plek + 1));
		} else if (klaar == Erf::OP_RAILS) {
			if (erf.omgedraaid) kar.boeg_land = !kar.boeg_land;
			kar.d = D_BOVEN;
			laat_los();
			zeg("Op de rails, met mast en roer");
		}
	} else if (erf.duwt) erf.rij(dt, wil_rij, wil_stuur, hulp.bezig(), t, boot());
	if (erf.vrij) zet_boot(minf(1.0, dt * 10.0));
}

void VletSpel::Binnen::Helling::draai_om() {
	if (erf.plek < 0) return;
	kar.boeg_land = !kar.boeg_land;
	erf.kar = LOODS_PLEK[erf.plek];
	zet_boot(1.0);
}

/// Waar je nu niet doorheen loopt: de boot in de loods, en de kar als hij stilstaat.
void VletSpel::Binnen::Helling::werk_los() {
	t.los.clear();
	t.wijk.clear();
	if (erf.vrij && erf.duwt) t.wijk.push_back(kiellijn(erf.kar, boot()));
	for (const Buur& q : buren) t.los.push_back(kiellijn(LOODS_PLEK[q.plek], q.schouw ? SCHOUW : VLET));
	if (const int plek = b.loods->tweede.plek; plek >= 0) t.los.push_back(kiellijn(LOODS_PLEK[plek], b.loods->maat()));
	if (erf.plek >= 0) t.los.push_back(kiellijn(LOODS_PLEK[erf.plek], boot()));
	else if (erf.vrij) {
		if (!erf.duwt) t.los.push_back(kiellijn(erf.kar, boot()));
	} else if (ander.vrij) t.los.push_back(kiellijn(ander.kar, VLET));
	else if (kar.d < -8.0) {
		const double half = (kar.vast || ander.vol ? boot().half_lang : 1.4) - 1.0;
		t.los.push_back({SLIP_A, kar.d - half, SLIP_A, kar.d + half, 1.0});
	}
}

/// De RIB heeft zijn ligplaats boven de kar. Kom je met je zeilboot naar de helling, dan ligt hij zo lang ergens anders.
void VletSpel::Binnen::Helling::ruim_rib() {
	const Plek p = boot_plek();
	const bool aanvaren = !b.te_voet && b.aan_stuur < 0 && bij_helling(p);
	bool nodig = aanvaren || ander.er || kar.vast || erf.vrij || kar.trekt || kar.d < D_ONDER;
	for (const Samen::Ander& a : b.samen->anderen) nodig = nodig || (a.er && !a.toen.boot.onbemand && bij_helling(t.naar_terrein(a.toen.boot.x, a.toen.boot.z)));
	if (rib >= 0 && !b.motorboten[rib].weg) rib = -1;      // iemand riep hem op
	if (nodig && rib < 0) {
		for (int i = 0; i < static_cast<int>(b.motorboten.size()); i++) {
			Motorplek& m = b.motorboten[i];
			const Plek q = t.naar_terrein(m.boot->plek().x, m.boot->plek().z);
			if (m.weg || m.volgt || i == b.aan_stuur || q.a < GEUL_A0 - 1.0 || q.a > GEUL_A1 + 1.0 || q.d < GEUL_D0 - 1.0 || q.d > 1.0 || m.sleutel != "rib") continue;
			m.weg = true;
			rib = i;
			if (aanvaren) zeg("De RIB is even opzij gelegd");
		}
	} else if (!nodig && rib >= 0 && (erf.plek >= 0 || afstand(p, {SLIP_A, D_ONDER}) > 20.0)) rib_terug();
}

void VletSpel::Binnen::Helling::rib_terug() {
	if (rib >= 0 && b.motorboten[rib].weg) b.leg_motorboot(b.motorboten[rib]);
	rib = -1;
}

void VletSpel::Binnen::Helling::los() {
	if (!kar.vast && !kar.droog && !erf.vrij && erf.plek < 0 && !kar.trekt) return;
	erf.stop();
	erf.plek = -1;
	laat_vrij();
}

void VletSpel::Binnen::Helling::zet_kar(double d) {
	kar.d = vorig.kar_d = nu.kar_d = d;
	kar.v = 0.0;
}

void VletSpel::Binnen::Helling::te_laat() {
	const int plek = erf.vrij ? uit_loods : erf.plek;
	los();
	if (plek < 0) return;
	erf.plek = plek;
	erf.kar = LOODS_PLEK[plek];
	zet_droog(true);
	zet_boot(1.0);
}

void VletSpel::Binnen::Helling::alleen() {
	const bool stond_er = ander.er;
	ander = {};
	buren.clear();
	if (stond_er) zet_kar(D_ONDER);
	if (erf.plek <= VRIJE_PLEK) return;      // vooraan staat hij de reservevlet in de weg
	erf.plek = VRIJE_PLEK;
	erf.kar = LOODS_PLEK[VRIJE_PLEK];
	zet_boot(1.0);
}

bool VletSpel::Binnen::Helling::stap(double dt) {
	if (!er) return false;
	if (b.bezig() || b.samen->race()) {      // in een les en een wedstrijd doet de helling niet mee
		los();
		rib_terug();
		werk_los();
		return false;
	}
	if (bezig() && !b.te_voet) laat_los();
	vorig = nu;
	ruim_rib();
	stap_erf(dt);
	if (!erf.vrij && !ander.er) stap_rails(dt);
	werk_los();
	nu = {kar.d, erf.gereden, erf.kar};
	if (std::fabs(nu.kar_d - vorig.kar_d) > 1.0) vorig = nu;      // de lege kar staat ineens weer onder water
	wil_rij = bezig() ? wil_rij : 0.0;
	return kar.droog;
}

/// Van een boot op het droge blijft alleen de romp over als hij van de helling af is; bemanning zit er nooit in.
void VletSpel::Binnen::Helling::kleed(Beeld& uit) const {
	uit.zeil[0].zichtbaar = uit.zeil[1].zichtbaar = !kaal();
	if (!droog()) return;
	uit.aan_boord = 0;
	if (!kaal()) return;
	for (int i = 0; i < DELEN; i++) if (i != ROMP) uit.deel[i].zichtbaar = false;
	for (Houding& l : uit.lijnen) l.zichtbaar = false;
}

}  // namespace vletspel
