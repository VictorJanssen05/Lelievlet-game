// Lucht langs de zeilen: de druk als kleur, de wolletjes en de stroomlijnen (scripts/render/boat_builder.gd).
#include "vlet_binnen.h"

namespace vletspel {

namespace {

struct Kleur {
	double r = 0.0, g = 0.0, b = 0.0;
	Kleur naar(const Kleur& o, double t) const { return {lerpf(r, o.r, t), lerpf(g, o.g, t), lerpf(b, o.b, t)}; }
	uint32_t code(uint32_t dek = 255) const {
		const auto vak = [](double w) { return static_cast<uint32_t>(std::lround(clampf(w, 0.0, 1.0) * 255.0)); };
		return vak(r) << 24 | vak(g) << 16 | vak(b) << 8 | dek;
	}
};

/// Paars: de wind duwt alleen (ruim). Blauw: bak. Geel: klappert. Rood: te strak. Groen: trekt goed (_panel_pressure_color).
Kleur drukkleur(double druk, double klapper, double bak, double los, bool ruim) {
	if (ruim && los > 0.30) return Kleur{0.42, 0.30, 0.78}.naar({0.86, 0.52, 1.0}, clampf(absf(druk) / 20.0, 0.0, 1.0));
	if (bak > 0.12 || druk < -0.5) return Kleur{0.25, 0.80, 1.0}.naar({0.08, 0.30, 1.0}, clampf(maxf(bak, -druk / 18.0), 0.0, 1.0));
	if (klapper > 0.42) return Kleur{0.60, 0.92, 0.40}.naar({1.0, 0.95, 0.55}, clampf((klapper - 0.42) / 0.58, 0.0, 1.0));
	if (los > 0.30) return Kleur{1.0, 0.68, 0.14}.naar({1.0, 0.18, 0.12}, clampf((los - 0.30) / 0.55, 0.0, 1.0));
	return Kleur{0.10, 0.52, 0.35}.naar({0.18, 0.96, 0.45}, clampf(druk / 28.0, 0.0, 1.0));
}

constexpr double HOOGTE[] = {1.8, 3.0};      // m, van de stroomlijnen
constexpr size_t BANEN = 5, LIJNEN = 2 * BANEN;

}  // namespace

void VletSpel::Binnen::maak_druk() {
	const Vector3 wind = vlet.eval_wind_at_local(Vector3(vlet.mast_x_local, 2.5, 0.0));
	const bool ruim = wind.length() > 0.3 && -wind.x / wind.length() < std::cos(deg_to_rad(110.0));
	const SailVLM& lucht = vlet.vlm;
	for (int z = 0; z < 2; z++) {
		const SailCloth& doek = z == 0 ? vlet.main_cloth : vlet.jib_cloth;
		const int64_t cu = doek.nu, cv = doek.nv, begin_ = z == 0 ? 0 : lucht.n_main;
		std::vector<Kleur> vak(static_cast<size_t>(cu * cv));
		for (size_t k = 0; k < vak.size(); k++) {
			const int64_t p = begin_ + static_cast<int64_t>(k);
			vak[k] = drukkleur(lucht.panel_dp_lee[p], lucht.panel_luff[p], lucht.panel_backwind[p], lucht.panel_stall[p], ruim);
		}
		std::vector<uint32_t>& uit = beeld.zeil[z].kleuren;
		for (int j = 0; j <= nv; j++) {
			const double fv = clampf(static_cast<double>(j) / nv * static_cast<double>(cv) - 0.5, 0.0, static_cast<double>(cv - 1));
			const int64_t j0 = static_cast<int64_t>(fv), j1 = mini(j0 + 1, cv - 1);
			for (int i = 0; i <= nu; i++) {
				const double fu = clampf(static_cast<double>(i) / nu * static_cast<double>(cu) - 0.5, 0.0, static_cast<double>(cu - 1));
				const int64_t i0 = static_cast<int64_t>(fu), i1 = mini(i0 + 1, cu - 1);
				const auto rij = [&](int64_t r) { return vak[static_cast<size_t>(r * cu + i0)].naar(vak[static_cast<size_t>(r * cu + i1)], fu - static_cast<double>(i0)); };
				uit.push_back(rij(j0).naar(rij(j1), fv - static_cast<double>(j0)).code());
			}
		}
	}
}

/// Houdt een punt van een wolletje aan zijn kant van het doek dat je ziet: de panelen van de berekening liggen er soms een paar centimeter naast. vast: hier zit hij aan het zeil.
static Vector3 naast_doek(const Zeil& doek, const Vector3& p, int kant, bool vast) {
	constexpr double VRIJ = 0.012;      // m
	size_t dichtst = 0;
	double ver = 1e9;
	for (size_t i = 0; i < doek.punten.size(); i++) {
		const double d = (vec(doek.punten[i]) - p).length_squared();
		if (d < ver) ver = d, dichtst = i;
	}
	if (doek.punten.empty()) return p;
	const Vector3 uit = vec(doek.normalen[dichtst]) * (kant == 1 ? -1.0 : 1.0);
	const double af = (p - vec(doek.punten[dichtst])).dot(uit);
	return vast || af < VRIJ ? p + uit * (VRIJ - af) : p;
}

/// Twee wolletjes per gehesen zeil, een laag en een hoog, aan elke kant. Ze hangen rustig als de lucht langs het zeil stroomt en dansen als dat niet zo is.
void VletSpel::Binnen::maak_wol() {
	const SailVLM& lucht = vlet.vlm;
	for (int z = 0; z < 2; z++) {
		if ((z == 0 ? vlet.main_hoist : vlet.jib_hoist) <= 0.9) continue;
		const int64_t rij = z == 0 ? lucht.n_main_u : lucht.n_jib_u, hoog = z == 0 ? lucht.n_main_v : lucht.n_jib_v;
		const bool lij_sb = (z == 0 ? vlet.side : vlet.jside) > 0.0;
		for (const int64_t j : {hoog / 4, hoog * 3 / 4}) {
			const int64_t k = (z == 0 ? 0 : lucht.n_main) + j * rij;
			const Vector3 n = lucht.panel_normal[k], sb = n.z >= 0.0 ? n : n * -1.0;
			for (int kant = 0; kant < 2; kant++) {
				const Vector3 uit = kant == 1 ? sb : sb * -1.0;
				const double onrust = (kant == 1) == lij_sb ? lucht.panel_tt_leeward[k] : lucht.panel_tt_windward[k];
				const double fase = beeld.tijd * (z == 0 ? 18.0 : 19.5) + static_cast<double>(k) * (z == 0 ? 1.9 : 2.3) + (kant == 0 ? 1.1 : 0.0);
				Vector3 p = naast_doek(beeld.zeil[z], lucht.panel_center[k], kant, true);
				std::vector<Punt> draad{punt(p)};
				for (int s = 1; s <= 4; s++) {
					const double deel = s / 4.0, op = onrust * (0.55 + 0.45 * std::sin(fase + deel * 5.0)), zwiep = (0.04 + 0.55 * onrust) * std::sin(fase * 1.35 + deel * 6.5);
					p += (lucht.panel_chord_dir[k] * (1.0 - 0.55 * onrust) + Vector3(0.0, op, 0.0) + uit * zwiep).normalized() * 0.06;
					p = naast_doek(beeld.zeil[z], p, kant, false);
					draad.push_back(punt(p));
				}
				uitleg.wol[kant].push_back(std::move(draad));
			}
		}
	}
}

/// Elk beeld wordt een van de tien lijnen opnieuw getrokken: alles tegelijk kost te veel tijd.
void VletSpel::Binnen::maak_stroom(const Stand3& mee) {
	Vector3 wind = vlet.eval_wind_at_local(Vector3(vlet.mast_x_local, 2.5, 0.0));
	wind.y = 0.0;
	wind = wind.length() < 0.1 ? Vector3(-1.0, 0.0, 0.0) : wind.normalized();
	const bool nieuw_ = stroom.empty();
	if (nieuw_) stroom.resize(LIJNEN);
	stroom_wind = nieuw_ ? wind : stroom_wind.lerp(wind, 0.03).normalized();      // een vlaag laat de lijnen niet verspringen
	trek_stroom(static_cast<size_t>(stroom_beurt));
	stroom_beurt = (stroom_beurt + 3) % static_cast<int>(LIJNEN);
	for (const Stroomlijn& l : stroom) {      // zelfde kleur achter elkaar wordt een stuk
		for (size_t i = 0; i + 1 < l.punten.size(); i++) {
			std::vector<Merk>& uit = uitleg.merken;
			if (i == 0 || uit.back().kleur != l.kleuren[i]) uit.push_back({Merk::LIJN, {punt(mee * l.punten[i])}, l.kleuren[i], 0.0, "", {}});
			uit.back().punten.push_back(punt(mee * l.punten[i + 1]));
		}
	}
}

/// Volgt de lucht van voor de zeilen tot erachter. De banen liggen verdeeld over beide zeilen zoals de wind ze ziet: voor de wind staat het grootzeil ver opzij.
void VletSpel::Binnen::trek_stroom(size_t nr) {
	const double hoog = HOOGTE[nr / BANEN];
	const Vector3 begin_(vlet.mast_x_local, hoog, 0.0), dwars = Vector3(-stroom_wind.z, 0.0, stroom_wind.x) * vlet.side;      // + is naar lij
	double laag = 1e9, veel = -1e9, voor = 1e9;
	for (const SailCloth* doek : {&vlet.main_cloth, &vlet.jib_cloth}) {
		for (int64_t i = 0; i < doek->pos.size(); i++) {
			const Vector3 d = doek->pos[i] - begin_;
			if (absf(d.y) > 0.7) continue;
			laag = minf(laag, d.dot(dwars));
			veel = maxf(veel, d.dot(dwars));
			voor = minf(voor, d.dot(stroom_wind));
		}
	}
	if (laag > veel) laag = -0.45, veel = 0.72, voor = 0.0;
	Vector3 p = begin_ + dwars * lerpf(laag - 0.35, veel + 0.35, static_cast<double>(nr % BANEN) / (BANEN - 1)) + stroom_wind * (voor - 1.2);
	Vector3 kant = stroom_wind;
	Stroomlijn& l = stroom[nr];
	l.punten = {p};
	l.kleuren.clear();
	for (int s = 0; s < 30; s++) {
		const Vector3 vrij = vlet.eval_wind_at_local(p), lucht = vlet.vlm.eval_velocity_at(p, vrij);
		const double snel = lucht.length();
		if (snel < 0.08) break;
		kant = kant.lerp(lucht / snel, 0.64).normalized();      // geen knik als de lijn vlak langs het zeil gaat
		p += kant * 0.25;
		l.punten.push_back(p);
		const double maal = snel / maxf(vrij.length(), 0.4);      // blauw is langzamer dan de wind, geel sneller
		const double t = std::round(clampf(maal < 1.0 ? (maal - 0.65) / 0.35 : (maal - 1.0) / 0.35, 0.0, 1.0) * 4.0) / 4.0;
		const Kleur wind_{0.45, 0.85, 0.95};
		l.kleuren.push_back((maal < 1.0 ? Kleur{0.30, 0.50, 0.95}.naar(wind_, t) : wind_.naar({0.95, 0.88, 0.45}, t)).code(215));
	}
}

}  // namespace vletspel
