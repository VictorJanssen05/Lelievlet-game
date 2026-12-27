// De Godot-typen en rekenregels die niet in gd.h passen: Variant, json, toeval.
#include "gd.h"

#include <cctype>
#include <cstdio>
#include <cstdlib>
#include <cstring>

namespace zeil {

const Vector2 Vector2::ZERO(0.0, 0.0);
const Vector3 Vector3::ZERO(0.0, 0.0, 0.0);
const Vector3 Vector3::UP(0.0, 1.0, 0.0);
const Vector3 Vector3::RIGHT(1.0, 0.0, 0.0);
const Vector3 Vector3::BACK(0.0, 0.0, 1.0);
const Basis Basis::IDENTITY;

Basis::Basis(const Vector3& a, const Vector3& b, const Vector3& c) {
	const Vector3* k[3] = {&a, &b, &c};
	for (int j = 0; j < 3; j++) {
		m[0][j] = k[j]->x.v; m[1][j] = k[j]->y.v; m[2][j] = k[j]->z.v;
	}
}

Basis::Basis(const Vector3& as, double hoek) {
	const float h = static_cast<float>(hoek);
	const float ax = as.x.v, ay = as.y.v, az = as.z.v;
	const float qx = ax * ax, qy = ay * ay, qz = az * az;
	const float c = std::cos(h);
	m[0][0] = qx + c * (1.0f - qx);
	m[1][1] = qy + c * (1.0f - qy);
	m[2][2] = qz + c * (1.0f - qz);
	const float s = std::sin(h);
	const float t = 1 - c;
	float xyzt = ax * ay * t, zyxs = az * s;
	m[0][1] = xyzt - zyxs;
	m[1][0] = xyzt + zyxs;
	xyzt = ax * az * t; zyxs = ay * s;
	m[0][2] = xyzt + zyxs;
	m[2][0] = xyzt - zyxs;
	xyzt = ay * az * t; zyxs = ax * s;
	m[1][2] = xyzt - zyxs;
	m[2][1] = xyzt + zyxs;
}

Basis Basis::operator*(const Basis& o) const {
	Basis r;
	for (int i = 0; i < 3; i++)
		for (int j = 0; j < 3; j++)
			r.m[i][j] = m[0 + i][0] * o.m[0][j] + m[i][1] * o.m[1][j] + m[i][2] * o.m[2][j];
	return r;
}

Basis Basis::transposed() const {
	Basis r;
	for (int i = 0; i < 3; i++)
		for (int j = 0; j < 3; j++) r.m[i][j] = m[j][i];
	return r;
}

/// Gram-Schmidt, in dezelfde volgorde als Godot.
Basis Basis::orthonormalized() const {
	const Vector3 kx = kolom(0).normalized();
	Vector3 ky = kolom(1), kz = kolom(2);
	ky = (ky - kx * kx.dot(ky)).normalized();
	kz = (kz - kx * kx.dot(kz) - ky * ky.dot(kz)).normalized();
	return Basis(kx, ky, kz);
}

double Basis::determinant() const {
	return m[0][0] * (m[1][1] * m[2][2] - m[2][1] * m[1][2]) - m[1][0] * (m[0][1] * m[2][2] - m[2][1] * m[0][2]) +
			m[2][0] * (m[0][1] * m[1][2] - m[1][1] * m[0][2]);
}

Basis Basis::inverse() const {
	const auto cof = [this](int r1, int c1, int r2, int c2) { return m[r1][c1] * m[r2][c2] - m[r1][c2] * m[r2][c1]; };
	const float co[3] = {cof(1, 1, 2, 2), cof(1, 2, 2, 0), cof(1, 0, 2, 1)};
	const float det = m[0][0] * co[0] + m[0][1] * co[1] + m[0][2] * co[2];
	const float s = 1.0f / det;
	Basis r;
	r.m[0][0] = co[0] * s; r.m[0][1] = cof(0, 2, 2, 1) * s; r.m[0][2] = cof(0, 1, 1, 2) * s;
	r.m[1][0] = co[1] * s; r.m[1][1] = cof(0, 0, 2, 2) * s; r.m[1][2] = cof(0, 2, 1, 0) * s;
	r.m[2][0] = co[2] * s; r.m[2][1] = cof(0, 1, 2, 0) * s; r.m[2][2] = cof(0, 0, 1, 1) * s;
	return r;
}

Vector3 Vector3::rotated(const Vector3& as, double hoek) const { return Basis(as, hoek) * *this; }

double Vector3::signed_angle_to(const Vector3& naar, const Vector3& as) const {
	const Vector3 k = cross(naar);
	const float a = std::atan2(static_cast<float>(k.length()), static_cast<float>(dot(naar)));
	return k.dot(as) < 0.0 ? -a : a;
}

double fposmod(double a, double b) {
	double v = std::fmod(a, b);
	if ((v < 0 && b > 0) || (v > 0 && b < 0)) v += b;
	return v + 0.0;
}

double wrapf(double v, double lo, double hi) {
	const double r = hi - lo;
	if (std::fabs(r) < 1e-5) return lo;
	double uit = v - r * std::floor((v - lo) / r);
	if (std::fabs(uit - hi) < 1e-5 * std::max(1.0, std::fabs(uit))) return lo;
	return uit;
}

double move_toward(double van, double naar, double stap) {
	return std::fabs(naar - van) <= stap ? naar : van + signf(naar - van) * stap;
}

bool is_equal_approx(double a, double b) {
	if (a == b) return true;
	return std::fabs(a - b) < std::max(1e-5 * std::fabs(a), 1e-5);
}

std::string tekst_met(const std::string& vorm, double a, double b, double c) {
	const double g[3] = {a, b, c};
	std::string uit;
	int n = 0;
	for (size_t i = 0; i < vorm.size(); i++) {
		if (vorm[i] != '%') { uit += vorm[i]; continue; }
		while (i < vorm.size() && !std::isalpha(static_cast<unsigned char>(vorm[i]))) i++;
		char buf[32];
		std::snprintf(buf, sizeof buf, "%g", n < 3 ? g[n] : 0.0);
		n++;
		uit += buf;
	}
	return uit;
}

double smoothstep(double a, double b, double x) {
	const double s = clampf((x - a) / (b - a), 0.0, 1.0);
	return s * s * (3.0 - 2.0 * s);
}

bool punt_in_veelhoek(const Vector2& p, const PackedVector2Array& v) {
	bool in = false;
	for (int64_t i = 0, j = v.size() - 1; i < v.size(); j = i++)
		if ((v[i].y.v > p.y.v) != (v[j].y.v > p.y.v) && p.x < (v[j].x - v[i].x) * (p.y - v[i].y) / (v[j].y - v[i].y) + v[i].x) in = !in;
	return in;
}

void RandomNumberGenerator::zet_seed(uint64_t seed) {
	inc = (1442695040888963407ULL << 1u) | 1u;
	staat = 0;
	rand();
	staat += seed;
	rand();
}

uint32_t RandomNumberGenerator::rand() {
	const uint64_t oud = staat;
	staat = oud * 6364136223846793005ULL + inc;
	const uint32_t x = static_cast<uint32_t>(((oud >> 18u) ^ oud) >> 27u);
	const uint32_t rot = static_cast<uint32_t>(oud >> 59u);
	return (x >> rot) | (x << ((32u - rot) & 31u));
}

double RandomNumberGenerator::randf() {
	const uint32_t e = rand();
	if (e == 0) return 0.0;
	int nul = 0;
	for (uint32_t b = 0x80000000u; !(e & b); b >>= 1) nul++;
	return std::ldexp(static_cast<float>(rand() | 0x80000001u), -32 - nul);
}

// ---- Variant ----

Variant Variant::boek(std::initializer_list<std::pair<const char*, Variant>> l) {
	Variant v;
	v.soort = BOEK;
	v.bk = std::make_shared<Boek>();
	for (const auto& e : l) (*v.bk)[e.first] = e.second;
	return v;
}

bool Variant::ja() const {
	switch (soort) {
		case WAAR: case HEEL: return i != 0;
		case GETAL: return d != 0.0;
		case TEKST: return !t->empty();
		case VEC2: case VEC3: return p3 != Vector3();
		case LIJST: case BOEK: return size() > 0;
		default: return false;
	}
}

Variant& Variant::operator[](const char* k) {
	auto it = bk->find(k);
	return it != bk->end() ? it->second : (*bk)[k];
}

const Variant& Variant::operator[](const char* k) const {
	static const Variant niets;
	auto it = bk->find(k);
	return it != bk->end() ? it->second : niets;
}

Variant Variant::get(const char* k, const Variant& anders) const {
	if (soort != BOEK) return anders;
	auto it = bk->find(k);
	return it != bk->end() ? it->second : anders;
}

Variant Variant::duplicate() const {
	Variant v = *this;
	if (rij) v.rij = std::make_shared<Rij>(*rij);
	if (bk) v.bk = std::make_shared<Boek>(*bk);
	return v;
}

namespace {
struct JsonLezer {
	const char* p;
	const char* eind;
	bool goed = true;
	void wit() { while (p < eind && std::strchr(" \t\r\n", *p)) p++; }
	bool is(char c) { wit(); if (p < eind && *p == c) { p++; return true; } return false; }
	std::string str() {
		std::string s;
		while (p < eind && *p != '"') {
			if (*p != '\\') { s += *p++; continue; }
			if (++p >= eind) break;
			const char c = *p++;
			if (c == 'n') s += '\n';
			else if (c == 't') s += '\t';
			else if (c == 'r') s += '\r';
			else if (c == 'b') s += '\b';
			else if (c == 'f') s += '\f';
			else if (c == 'u' && eind - p >= 4) {
				const unsigned u = static_cast<unsigned>(std::strtoul(std::string(p, 4).c_str(), nullptr, 16));
				p += 4;
				if (u < 0x80) s += static_cast<char>(u);
				else if (u < 0x800) { s += static_cast<char>(0xC0 | (u >> 6)); s += static_cast<char>(0x80 | (u & 63)); }
				else { s += static_cast<char>(0xE0 | (u >> 12)); s += static_cast<char>(0x80 | ((u >> 6) & 63)); s += static_cast<char>(0x80 | (u & 63)); }
			} else s += c;
		}
		if (p < eind) p++; else goed = false;
		return s;
	}
	Variant waarde() {
		wit();
		if (p >= eind) { goed = false; return Variant(); }
		if (is('{')) {
			Variant v = Variant::boek({});
			if (is('}')) return v;
			do {
				if (!is('"')) { goed = false; return v; }
				const std::string k = str();
				if (!is(':')) { goed = false; return v; }
				(*v.bk)[k] = waarde();
			} while (goed && is(','));
			if (!is('}')) goed = false;
			return v;
		}
		if (is('[')) {
			Variant v = Variant::lijst({});
			if (is(']')) return v;
			do v.rij->push_back(waarde()); while (goed && is(','));
			if (!is(']')) goed = false;
			return v;
		}
		if (is('"')) return Variant(str());
		const auto woord = [this](const char* w) { const size_t n = std::strlen(w); if (static_cast<size_t>(eind - p) >= n && !std::strncmp(p, w, n)) { p += n; return true; } return false; };
		if (woord("true")) return Variant(true);
		if (woord("false")) return Variant(false);
		if (woord("null")) return Variant();
		char* na = nullptr;
		const double g = std::strtod(p, &na);
		if (na == p) { goed = false; return Variant(); }
		p = na;
		return Variant(g);
	}
};
}  // namespace

Variant Variant::lees_json(const std::string& s, bool* gelukt) {
	JsonLezer l{s.data(), s.data() + s.size()};
	Variant v = l.waarde();
	if (gelukt) *gelukt = l.goed;
	return v;
}

}  // namespace zeil
