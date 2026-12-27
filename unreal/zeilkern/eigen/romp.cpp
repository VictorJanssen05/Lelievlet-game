// Het glb-bestand van de romp lezen, en erin zoeken.
#include "romp.h"

#include <cstring>

#include "../bron/gd.h"
#include "plaats.h"

namespace eigen {

namespace {
struct Glb {
	const std::string& ruw;
	zeil::Variant kop;
	size_t begin = 0;      // van de getallen

	bool open() {
		uint32_t lang = 0;
		if (ruw.size() < 28 || ruw.compare(0, 4, "glTF") != 0) return false;
		std::memcpy(&lang, ruw.data() + 12, 4);
		if (static_cast<size_t>(lang) + 28 > ruw.size()) return false;
		bool goed = false;
		kop = zeil::Variant::lees_json(ruw.substr(20, lang), &goed);
		begin = 28 + lang;
		return goed && kop.has("accessors") && kop.has("bufferViews") && kop.has("meshes") && kop.has("materials");
	}
	/// Een rij getallen, breed per punt; leeg als hij niet klopt.
	template <class T> std::vector<T> rij(int64_t nummer, size_t breed) const {
		const zeil::Variant& a = kop["accessors"][nummer];
		const zeil::Variant& w = kop["bufferViews"][zeil::geheel(a["bufferView"])];
		const int64_t soort = zeil::geheel(a["componentType"]);      // 5126 float, 5123 en 5125 gehele getallen van 2 en 4 bytes
		const size_t maat = soort == 5123 ? 2 : 4, n = static_cast<size_t>(zeil::geheel(a["count"]));
		const size_t stap = w.has("byteStride") ? static_cast<size_t>(zeil::geheel(w["byteStride"])) : maat * breed;
		const size_t van = begin + static_cast<size_t>(zeil::geheel(a.get("byteOffset", 0)) + zeil::geheel(w.get("byteOffset", 0)));
		std::vector<T> uit;
		if (n == 0 || van + (n - 1) * stap + maat * breed > ruw.size()) return uit;
		uit.resize(n * breed);
		for (size_t i = 0; i < n; i++) {
			for (size_t c = 0; c < breed; c++) {
				const char* q = ruw.data() + van + i * stap + c * maat;
				if (maat == 2) {
					uint16_t g;
					std::memcpy(&g, q, 2);
					uit[i * breed + c] = static_cast<T>(g);
				} else std::memcpy(&uit[i * breed + c], q, 4);
			}
		}
		return uit;
	}
};
bool begint(const std::string& t, const char* met) { return t.rfind(met, 0) == 0; }
}

int Romp::welk(double x) { return std::clamp(static_cast<int>(std::floor(x / VAK)) + VAKKEN / 2, 0, VAKKEN - 1); }

bool Romp::lees_glb(const std::string& ruw) {
	Glb g{ruw, {}};
	if (!g.open()) return false;
	std::vector<RompDeel> nieuw;
	for (const zeil::Variant& mesh : g.kop["meshes"]) {
		for (const zeil::Variant& p : mesh["primitives"]) {
			RompDeel d;
			d.stof = g.kop["materials"][zeil::geheel(p["material"])]["name"].tekst();
			const zeil::Variant& a = p["attributes"];
			d.mesh.p = g.rij<float>(zeil::geheel(a["POSITION"]), 3);
			d.mesh.n = g.rij<float>(zeil::geheel(a["NORMAL"]), 3);
			if (a.has("TANGENT")) d.mesh.raak = g.rij<float>(zeil::geheel(a["TANGENT"]), 4);
			if (a.has("TEXCOORD_0")) d.mesh.uv = g.rij<float>(zeil::geheel(a["TEXCOORD_0"]), 2);
			d.mesh.hoek = g.rij<uint32_t>(zeil::geheel(p["indices"]), 1);
			if (d.mesh.p.empty() || d.mesh.n.size() != d.mesh.p.size() || d.mesh.hoek.empty()) return false;
			for (const uint32_t h : d.mesh.hoek) if (h >= d.mesh.punten()) return false;
			d.fijn = begint(d.stof, "lak") || begint(d.stof, "casco") || begint(d.stof, "berghout") || begint(d.stof, "mat_");
			nieuw.push_back(std::move(d));
		}
	}
	for (auto& z : vak) for (Vel& v : z) v = Vel();
	const RompDeel* dolboord = nullptr;      // van de twee onderdelen in de kleur van het casco is dat de grootste
	for (const RompDeel& d : nieuw) {
		if (begint(d.stof, "lak")) lees_buiten(ROOD, d.mesh);
		else if (begint(d.stof, "berghout")) lees_buiten(GEEL, d.mesh);
		else if (begint(d.stof, "mat_") && (!dolboord || d.mesh.hoek.size() > dolboord->mesh.hoek.size())) dolboord = &d;
	}
	if (dolboord) lees_buiten(BEIGE, dolboord->mesh);
	stukken = std::move(nieuw);
	leeg = false;
	return true;
}

void Romp::lees_buiten(Zone zone, const Mesh& m) {
	const auto p = [&](uint32_t i) { return Plaats{m.p[i * 3], m.p[i * 3 + 1], m.p[i * 3 + 2]}; };
	const auto n = [&](uint32_t i) { return Plaats{m.n[i * 3], m.n[i * 3 + 1], m.n[i * 3 + 2]}; };
	for (size_t t = 0; t + 2 < m.hoek.size(); t += 3) {
		const Plaats p0 = p(m.hoek[t]), n0 = n(m.hoek[t]);
		const bool spiegel = n0.x < -0.6 && p0.x < -2.2;
		if ((n0.z * p0.z <= 0.0 && n0.x < 0.35 && !spiegel) || std::max({p0.y, p(m.hoek[t + 1]).y, p(m.hoek[t + 2]).y}) < 0.0) continue;      // naar binnen gekeerd of onder water
		Vel& v = vak[zone][welk(p0.x)];
		for (size_t j = 0; j < 3; j++) {
			v.p.push_back(p(m.hoek[t + j]));
			v.n.push_back(n(m.hoek[t + j]));
		}
	}
}

void Romp::zet(Zone zone, const Vel& vel) {
	for (auto& z : vak) for (Vel& v : z) v = Vel();
	for (size_t t = 0; t + 2 < vel.p.size(); t += 3) {
		Vel& v = vak[zone][welk(vel.p[t].x)];
		v.p.insert(v.p.end(), vel.p.begin() + static_cast<long>(t), vel.p.begin() + static_cast<long>(t + 3));
		v.n.insert(v.n.end(), vel.n.begin() + static_cast<long>(t), vel.n.begin() + static_cast<long>(t + 3));
	}
	leeg = vel.p.empty();
}

Vel Romp::onder(Zone zone, const Plaats& p, const Plaats& n, double r) const {
	Vel uit;
	const double ver_ = r * 1.45;
	for (int i = std::max(0, welk(p.x - ver_) - 1); i < std::min(VAKKEN, welk(p.x + ver_) + 2); i++) {
		const Vel& v = vak[zone][i];
		for (size_t j = 0; j < v.p.size(); j += 3) {
			if (punt(v.n[j], n) < 0.4) continue;
			const Plaats c = (v.p[j] + v.p[j + 1] + v.p[j + 2]) * (1.0 / 3.0);
			const double groot = std::max({ver(c, v.p[j]), ver(c, v.p[j + 1]), ver(c, v.p[j + 2])});
			if (ver(op_stuk(p, v.p[j], v.p[j + 1]), p) > ver_ && ver(c, p) > ver_ + groot) continue;
			for (size_t q = 0; q < 3; q++) {
				uit.p.push_back(v.p[j + q]);
				uit.n.push_back(v.n[j + q]);
			}
		}
	}
	return uit;
}

Vel Romp::buitenkant(Zone zone) const {
	Vel uit;
	for (const Vel& v : vak[zone]) {
		uit.p.insert(uit.p.end(), v.p.begin(), v.p.end());
		uit.n.insert(uit.n.end(), v.n.begin(), v.n.end());
	}
	return uit;
}

Romp::Raak Romp::raak(const Plaats& van, const Plaats& richting, double ver_) const {
	Raak uit;
	double best = ver_;
	const double x0 = std::min(van.x, van.x + richting.x * ver_), x1 = std::max(van.x, van.x + richting.x * ver_);
	for (int z = 0; z < ZONES; z++) {
		for (int i = std::max(0, welk(x0) - 2); i < std::min(VAKKEN, welk(x1) + 3); i++) {
			const Vel& v = vak[z][i];
			for (size_t j = 0; j < v.p.size(); j += 3) {      // Möller en Trumbore
				const Plaats e1 = v.p[j + 1] - v.p[j], e2 = v.p[j + 2] - v.p[j], h = kruis(richting, e2);
				const double a = punt(e1, h);
				if (std::fabs(a) < 1e-14) continue;
				const Plaats s = van - v.p[j], q = kruis(s, e1);
				const double u = punt(s, h) / a, w = punt(richting, q) / a, d = punt(e2, q) / a;
				if (u < 0.0 || w < 0.0 || u + w > 1.0 || d < 0.0 || d >= best) continue;
				best = d;
				Plaats n = een_lang(v.n[j] + v.n[j + 1] + v.n[j + 2]);
				if (punt(n, richting) > 0.0) n = n * -1.0;
				uit = {true, static_cast<Zone>(z), van + richting * d, n};
			}
		}
	}
	return uit;
}

}  // namespace eigen
