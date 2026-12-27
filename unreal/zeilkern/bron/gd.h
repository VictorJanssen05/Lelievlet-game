// Klein beetje Godot in gewone C++: de vectoren, lijsten en rekenregels waar de zeilberekening op gebouwd is.
// Alles rekent precies zoals Godot 4.8: losse getallen in 64 bits, vectoren en Packed-lijsten in 32 bits.
// Geen Unreal nodig, zodat de kern ook zonder Unreal te bouwen en te testen is.
#pragma once
#include <algorithm>
#include <cfloat>
#include <cmath>
#include <cstdint>
#include <functional>
#include <initializer_list>
#include <limits>
#include <map>
#include <memory>
#include <string>
#include <vector>

namespace zeil {

constexpr double GD_PI = 3.14159265358979323846;
constexpr double GD_TAU = 6.28318530717958647692;
constexpr double GD_INF = std::numeric_limits<double>::infinity();

/// Een getal dat in 32 bits bewaard wordt, maar waar in 64 bits mee gerekend wordt (zoals Vector3.x in GDScript).
struct R32 {
	float v = 0.0f;
	constexpr R32() = default;
	constexpr explicit R32(double d) : v(static_cast<float>(d)) {}
	constexpr operator double() const { return static_cast<double>(v); }
	R32& operator=(double d) { v = static_cast<float>(d); return *this; }
	R32& operator+=(double d) { return *this = static_cast<double>(v) + d; }
	R32& operator-=(double d) { return *this = static_cast<double>(v) - d; }
	R32& operator*=(double d) { return *this = static_cast<double>(v) * d; }
	R32& operator/=(double d) { return *this = static_cast<double>(v) / d; }
};

struct Vector2 {
	R32 x, y;
	Vector2() = default;
	Vector2(double px, double py) : x(px), y(py) {}
	static const Vector2 ZERO;
	Vector2 operator+(const Vector2& o) const { return f(x.v + o.x.v, y.v + o.y.v); }
	Vector2 operator-(const Vector2& o) const { return f(x.v - o.x.v, y.v - o.y.v); }
	Vector2 operator-() const { return f(-x.v, -y.v); }
	Vector2 operator*(double s) const { const float k = static_cast<float>(s); return f(x.v * k, y.v * k); }
	Vector2 operator/(double s) const { const float k = static_cast<float>(s); return f(x.v / k, y.v / k); }
	Vector2& operator+=(const Vector2& o) { return *this = *this + o; }
	bool operator==(const Vector2& o) const { return x.v == o.x.v && y.v == o.y.v; }
	bool operator!=(const Vector2& o) const { return !(*this == o); }
	double dot(const Vector2& o) const { return x.v * o.x.v + y.v * o.y.v; }
	double length_squared() const { return x.v * x.v + y.v * y.v; }
	double length() const { return std::sqrt(x.v * x.v + y.v * y.v); }
	double distance_to(const Vector2& o) const { return (*this - o).length(); }
	double distance_squared_to(const Vector2& o) const { return (*this - o).length_squared(); }
	Vector2 normalized() const {
		float l = x.v * x.v + y.v * y.v;
		if (l == 0.0f) return *this;
		l = std::sqrt(l);
		return f(x.v / l, y.v / l);
	}
	static Vector2 f(float a, float b) { Vector2 r; r.x.v = a; r.y.v = b; return r; }
};

struct Vector3 {
	R32 x, y, z;
	Vector3() = default;
	Vector3(double px, double py, double pz) : x(px), y(py), z(pz) {}
	static const Vector3 ZERO, UP, RIGHT, BACK;
	Vector3 operator+(const Vector3& o) const { return f(x.v + o.x.v, y.v + o.y.v, z.v + o.z.v); }
	Vector3 operator-(const Vector3& o) const { return f(x.v - o.x.v, y.v - o.y.v, z.v - o.z.v); }
	Vector3 operator-() const { return f(-x.v, -y.v, -z.v); }
	Vector3 operator*(double s) const { const float k = static_cast<float>(s); return f(x.v * k, y.v * k, z.v * k); }
	Vector3 operator/(double s) const { const float k = static_cast<float>(s); return f(x.v / k, y.v / k, z.v / k); }
	Vector3& operator+=(const Vector3& o) { return *this = *this + o; }
	Vector3& operator-=(const Vector3& o) { return *this = *this - o; }
	Vector3& operator*=(double s) { return *this = *this * s; }
	Vector3& operator/=(double s) { return *this = *this / s; }
	bool operator==(const Vector3& o) const { return x.v == o.x.v && y.v == o.y.v && z.v == o.z.v; }
	bool operator!=(const Vector3& o) const { return !(*this == o); }
	double dot(const Vector3& o) const { return x.v * o.x.v + y.v * o.y.v + z.v * o.z.v; }
	Vector3 cross(const Vector3& o) const {
		return f((y.v * o.z.v) - (z.v * o.y.v), (z.v * o.x.v) - (x.v * o.z.v), (x.v * o.y.v) - (y.v * o.x.v));
	}
	double length_squared() const { return x.v * x.v + y.v * y.v + z.v * z.v; }
	double length() const { return std::sqrt(x.v * x.v + y.v * y.v + z.v * z.v); }
	double distance_to(const Vector3& o) const { return (o - *this).length(); }
	double distance_squared_to(const Vector3& o) const { return (o - *this).length_squared(); }
	Vector3 normalized() const {
		float l = x.v * x.v + y.v * y.v + z.v * z.v;
		if (l == 0.0f) return Vector3();
		l = std::sqrt(l);
		return f(x.v / l, y.v / l, z.v / l);
	}
	Vector3 direction_to(const Vector3& o) const { return (o - *this).normalized(); }
	Vector3 lerp(const Vector3& o, double w) const {
		const float k = static_cast<float>(w);
		return f(x.v + (o.x.v - x.v) * k, y.v + (o.y.v - y.v) * k, z.v + (o.z.v - z.v) * k);
	}
	Vector3 rotated(const Vector3& as, double hoek) const;
	double signed_angle_to(const Vector3& naar, const Vector3& as) const;
	static Vector3 f(float a, float b, float c) { Vector3 r; r.x.v = a; r.y.v = b; r.z.v = c; return r; }
};
inline Vector3 operator*(double s, const Vector3& a) { return a * s; }

/// 3x3-matrix, per rij bewaard zoals in Godot. De constructor met drie vectoren neemt de kolommen.
struct Basis {
	float m[3][3] = {{1, 0, 0}, {0, 1, 0}, {0, 0, 1}};
	Basis() = default;
	Basis(const Vector3& kx, const Vector3& ky, const Vector3& kz);
	Basis(const Vector3& as, double hoek);
	static const Basis IDENTITY;
	Vector3 operator*(const Vector3& p) const {
		return Vector3::f(m[0][0] * p.x.v + m[0][1] * p.y.v + m[0][2] * p.z.v, m[1][0] * p.x.v + m[1][1] * p.y.v + m[1][2] * p.z.v,
				m[2][0] * p.x.v + m[2][1] * p.y.v + m[2][2] * p.z.v);
	}
	Vector3 kolom(int k) const { return Vector3::f(m[0][k], m[1][k], m[2][k]); }
	Basis operator*(const Basis& o) const;
	Basis transposed() const;
	Basis inverse() const;
	Basis orthonormalized() const;
	double determinant() const;
};

inline Basis basis_schaal(const Vector3& s) { return Basis(Vector3(s.x, 0.0, 0.0), Vector3(0.0, s.y, 0.0), Vector3(0.0, 0.0, s.z)); }

/// Lijst met een vast soort inhoud (PackedFloat32Array en familie).
template <class T>
struct Lijst : std::vector<T> {
	using std::vector<T>::vector;
	int64_t size() const { return static_cast<int64_t>(std::vector<T>::size()); }
	bool is_empty() const { return this->empty(); }
	template <class A> void append(const A& a) { this->push_back(static_cast<T>(a)); }
	template <class A> void fill(const A& a) { std::fill(this->begin(), this->end(), static_cast<T>(a)); }
	Lijst duplicate() const { return *this; }
	void sort() { std::sort(this->begin(), this->end(), [](const T& a, const T& b) { return static_cast<double>(a) < static_cast<double>(b); }); }
	T& operator[](int64_t i) { return this->data()[i]; }
	const T& operator[](int64_t i) const { return this->data()[i]; }
};
using PackedFloat32Array = Lijst<R32>;
using PackedFloat64Array = Lijst<double>;
using PackedInt32Array = Lijst<int32_t>;
using PackedByteArray = Lijst<uint8_t>;
using PackedVector2Array = Lijst<Vector2>;
using PackedVector3Array = Lijst<Vector3>;

/// Waarde van een nog onbekend soort: instellingen uit JSON, invoer van de speler, telemetrie.
/// Lijsten en woordenboeken worden gedeeld, niet gekopieerd (net als in GDScript).
class Variant {
public:
	enum Soort { NIETS, WAAR, HEEL, GETAL, TEKST, VEC2, VEC3, LIJST, BOEK };
	using Rij = std::vector<Variant>;
	using Boek = std::map<std::string, Variant, std::less<>>;
	Variant() = default;
	Variant(bool b) : soort(WAAR), i(b) {}
	Variant(int n) : soort(HEEL), i(n) {}
	Variant(int64_t n) : soort(HEEL), i(n) {}
	Variant(double g) : soort(GETAL), d(g) {}
	Variant(R32 g) : soort(GETAL), d(g) {}
	Variant(const char* t) : soort(TEKST), t(std::make_shared<std::string>(t)) {}
	Variant(const std::string& s) : soort(TEKST), t(std::make_shared<std::string>(s)) {}
	Variant(const Vector2& p) : soort(VEC2), p3(p.x, p.y, 0.0) {}
	Variant(const Vector3& p) : soort(VEC3), p3(p) {}
	template <class T> Variant(const Lijst<T>& l) : soort(LIJST), rij(std::make_shared<Rij>()) { for (const T& e : l) rij->push_back(Variant(e)); }
	static Variant lijst(std::initializer_list<Variant> l) { Variant v; v.soort = LIJST; v.rij = std::make_shared<Rij>(l); return v; }
	static Variant boek(std::initializer_list<std::pair<const char*, Variant>> l);
	Soort soort = NIETS;
	int64_t i = 0;
	double d = 0.0;
	std::shared_ptr<std::string> t;
	Vector3 p3;
	std::shared_ptr<Rij> rij;
	std::shared_ptr<Boek> bk;

	double getal() const { return soort == GETAL ? d : soort == HEEL || soort == WAAR ? static_cast<double>(i) : 0.0; }
	bool ja() const;
	std::string tekst() const { return soort == TEKST ? *t : std::string(); }
	operator double() const { return getal(); }
	operator Vector2() const { return Vector2(p3.x, p3.y); }
	operator Vector3() const { return p3; }
	operator std::string() const { return tekst(); }

	Variant& operator[](int n) { return (*rij)[static_cast<size_t>(n)]; }
	const Variant& operator[](int n) const { return (*rij)[static_cast<size_t>(n)]; }
	Variant& operator[](int64_t n) { return (*rij)[static_cast<size_t>(n)]; }
	const Variant& operator[](int64_t n) const { return (*rij)[static_cast<size_t>(n)]; }
	Variant& operator[](const Variant& n) { return (*this)[n.i]; }
	Variant& operator[](const char* k);
	const Variant& operator[](const char* k) const;
	Variant get(const char* k) const { return get(k, Variant()); }
	Variant get(const char* k, const Variant& anders) const;
	bool has(const char* k) const { return soort == BOEK && bk->find(k) != bk->end(); }
	int64_t size() const { return soort == LIJST ? static_cast<int64_t>(rij->size()) : soort == BOEK ? static_cast<int64_t>(bk->size()) : 0; }
	bool is_empty() const { return size() == 0; }
	void append(const Variant& v) { rij->push_back(v); }
	void clear() { if (rij) rij->clear(); if (bk) bk->clear(); }
	Variant duplicate() const;
	Rij::iterator begin() const { return rij->begin(); }
	Rij::iterator end() const { return rij->end(); }
	static Variant lees_json(const std::string& tekst, bool* gelukt = nullptr);
};

inline double getal(const Variant& v) { return v.getal(); }
template <class T, class = std::enable_if_t<std::is_arithmetic<T>::value>> constexpr double getal(T v) { return static_cast<double>(v); }
constexpr double getal(R32 v) { return v; }
inline int64_t geheel(const Variant& v) { return v.soort == Variant::GETAL ? static_cast<int64_t>(v.d) : v.i; }
template <class T, class = std::enable_if_t<std::is_arithmetic<T>::value>> constexpr int64_t geheel(T v) { return static_cast<int64_t>(v); }
constexpr int64_t geheel(R32 v) { return static_cast<int64_t>(v.v); }
inline bool ja(const Variant& v) { return v.ja(); }
constexpr bool ja(bool v) { return v; }
constexpr bool ja(double v) { return v != 0.0; }
inline std::string tekst(const Variant& v) { return v.tekst(); }

inline PackedFloat64Array naar_PackedFloat64Array(const Variant& v) {
	PackedFloat64Array uit;
	for (const Variant& e : v) uit.append(e.getal());
	return uit;
}

// Rekenregels met dezelfde namen als in GDScript.
inline double absf(double a) { return std::fabs(a); }
inline double minf(double a, double b) { return a < b ? a : b; }
inline double maxf(double a, double b) { return a > b ? a : b; }
inline int64_t mini(int64_t a, int64_t b) { return a < b ? a : b; }
inline int64_t maxi(int64_t a, int64_t b) { return a > b ? a : b; }
inline double clampf(double a, double lo, double hi) { return a < lo ? lo : (a > hi ? hi : a); }
inline int64_t clampi(int64_t a, int64_t lo, int64_t hi) { return a < lo ? lo : (a > hi ? hi : a); }
inline double lerpf(double a, double b, double t) { return a + (b - a) * t; }
inline double signf(double a) { return a > 0.0 ? 1.0 : (a < 0.0 ? -1.0 : 0.0); }
constexpr double deg_to_rad(double a) { return a * (GD_PI / 180.0); }
constexpr double rad_to_deg(double a) { return a * (180.0 / GD_PI); }
double fposmod(double a, double b);
double wrapf(double v, double lo, double hi);
double move_toward(double van, double naar, double stap);
bool is_equal_approx(double a, double b);
/// "... %d ... %s" % [a, b]
std::string tekst_met(const std::string& vorm, double a, double b = 0.0, double c = 0.0);
double smoothstep(double a, double b, double x);
bool punt_in_veelhoek(const Vector2& p, const PackedVector2Array& veelhoek);

/// De toevalsgenerator van Godot (PCG32), zodat dezelfde seed dezelfde golven geeft.
struct RandomNumberGenerator {
	void zet_seed(uint64_t seed);
	uint32_t rand();
	double randf();
	uint64_t staat = 0, inc = 0;
};

}  // namespace zeil
