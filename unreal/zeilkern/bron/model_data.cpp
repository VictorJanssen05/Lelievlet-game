// Het model van de vlet uit data/lelievlet.json lezen.
#include "model_data.h"

namespace zeil {

static std::string base64(const std::string& s) {
	std::string uit;
	uit.reserve(s.size() * 3 / 4);
	uint32_t buf = 0;
	int bits = 0;
	for (const char c : s) {
		int w;
		if (c >= 'A' && c <= 'Z') w = c - 'A';
		else if (c >= 'a' && c <= 'z') w = c - 'a' + 26;
		else if (c >= '0' && c <= '9') w = c - '0' + 52;
		else if (c == '+') w = 62;
		else if (c == '/') w = 63;
		else continue;
		buf = buf << 6 | static_cast<uint32_t>(w);
		if ((bits += 6) >= 8) uit += static_cast<char>((buf >> (bits -= 8)) & 255);
	}
	return uit;
}

bool ModelData::lees(const std::string& json) {
	bool goed = false;
	const Variant v = Variant::lees_json(json, &goed);
	if (!goed || !v.has("b64")) return false;
	ruw = base64(v["b64"].tekst());
	if (ruw.size() < 8) return false;
	begin = 4 + u32(0);
	if (begin > ruw.size()) return false;
	meta = Variant::lees_json(ruw.substr(4, begin - 4), &goed);
	loaded = goed && meta.soort == Variant::BOEK;
	return loaded;
}

double ModelData::st_at(double x, int64_t k) const {
	if (!loaded) return 0.0;
	const Variant& a = meta["stations"];
	if (x <= getal(a[0][0])) return a[0][k];
	const int64_t laatste = a.size() - 1;
	if (x >= getal(a[laatste][0])) return a[laatste][k];
	int64_t i = 0;
	while (i < laatste - 1 && getal(a[i + 1][0]) < x) i++;
	const double u = (x - getal(a[i][0])) / (getal(a[i + 1][0]) - getal(a[i][0]));
	return lerpf(a[i][k], a[i + 1][k], u);
}

bool ModelData::lees_onderdeel(const char* naam, PackedVector3Array& punten, PackedInt32Array& driehoeken) const {
	if (!loaded) return false;
	for (const Variant& p : meta["parts"]) {
		if (p["name"].tekst() != naam) continue;
		const int64_t n = geheel(p["n"]), f = geheel(p["f"]);
		const Variant &lo = p["lo"], &hi = p["hi"], &off = p["off"];
		const size_t po = begin + static_cast<size_t>(geheel(off[0])), io = begin + static_cast<size_t>(geheel(off[3]));
		double s[3], l[3];
		for (int k = 0; k < 3; k++) {
			s[k] = (getal(hi[k]) - getal(lo[k])) / 65535.0;
			l[k] = lo[k];
		}
		punten.resize(static_cast<size_t>(n));
		for (int64_t i = 0; i < n; i++) {
			const size_t q = po + static_cast<size_t>(i) * 6;
			punten[i] = Vector3(l[0] + u16(q) * s[0], l[1] + u16(q + 2) * s[1], l[2] + u16(q + 4) * s[2]);
		}
		driehoeken.resize(static_cast<size_t>(f) * 3);
		const bool groot = p.get("big", false).ja();
		const size_t b = groot ? 4 : 2;
		const size_t volgorde[3] = {0, 2, 1};      // Godot kijkt met de klok mee
		for (size_t t = 0; t < static_cast<size_t>(f); t++)
			for (size_t k = 0; k < 3; k++) {
				const size_t q = io + (t * 3 + volgorde[k]) * b;
				driehoeken[static_cast<int64_t>(t * 3 + k)] = static_cast<int32_t>(groot ? u32(q) : u16(q));
			}
		return true;
	}
	return false;
}

Lijst<Vector3> ModelData::jib_geometry(const Variant& hp, bool vast) {
	Lijst<Vector3> hoeken;
	if (hp.size() != 3) return hoeken;
	for (const Variant& p : hp) hoeken.append(Vector3(getal(p[0]) - 2.85, getal(p[1]) - 0.291, 0.0));
	if (vast) return hoeken;
	const Vector3 oog(2.78917, 0.73555, 0.0);
	const Vector3 top = hoeken[0].lerp(hoeken[1], JIB_TOP);
	const double draai = (hoeken[0] - top).signed_angle_to(oog - top, Vector3::BACK);
	for (int64_t i = 0; i < 3; i++) hoeken[i] = top + (hoeken[i] - top).rotated(Vector3::BACK, draai);
	return hoeken;
}

}  // namespace zeil
