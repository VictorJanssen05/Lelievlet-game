// Een bericht in- en uitpakken: getallen achter elkaar, laagste byte eerst. Wat een ander stuurt is nooit te vertrouwen, dus de lezer leest
// nooit voorbij het eind en laat geen getallen door die geen getal zijn.
#pragma once
#include <algorithm>
#include <cmath>
#include <cstdint>
#include <cstring>
#include <string>
#include <vector>

namespace net {

using Bytes = std::vector<uint8_t>;

class Schrijver {
public:
	Bytes b;
	template <class T> Schrijver& ruw(T v) {
		uint8_t h[sizeof(T)];
		std::memcpy(h, &v, sizeof(T));
		b.insert(b.end(), h, h + sizeof(T));
		return *this;
	}
	Schrijver& u8(int v) { return ruw(static_cast<uint8_t>(v)); }
	Schrijver& u16(int v) { return ruw(static_cast<uint16_t>(v)); }
	Schrijver& f32(double v) { return ruw(static_cast<float>(v)); }
	Schrijver& f64(double v) { return ruw(v); }
	/// Een getal tussen -grens en grens in twee bytes.
	Schrijver& klein(double v, double grens) { return ruw(static_cast<int16_t>(std::lround(std::clamp(std::isfinite(v) ? v / grens : 0.0, -1.0, 1.0) * 32767.0))); }
	Schrijver& hoek(double rad) { return klein(std::remainder(rad, 2.0 * PI_), PI_); }
	Schrijver& tekst(const std::string& t) {
		const size_t n = std::min<size_t>(t.size(), 65535);
		u16(static_cast<int>(n));
		b.insert(b.end(), t.begin(), t.begin() + static_cast<std::ptrdiff_t>(n));
		return *this;
	}
	static constexpr double PI_ = 3.14159265358979323846;
};

class Lezer {
public:
	explicit Lezer(const Bytes& bron) : p(bron.data()), n(bron.size()) {}
	bool goed = true;            // nee: het bericht was te kort of klopte niet
	bool op() const { return o == n; }

	template <class T> T ruw() {
		T v{};
		if (n - o < sizeof(T)) {
			goed = false;
			o = n;
			return v;
		}
		std::memcpy(&v, p + o, sizeof(T));
		o += sizeof(T);
		return v;
	}
	int u8() { return ruw<uint8_t>(); }
	int u16() { return ruw<uint16_t>(); }
	double f32() { return echt(static_cast<double>(ruw<float>())); }
	double f64() { return echt(ruw<double>()); }
	double klein(double grens) { return std::max(-1.0, ruw<int16_t>() / 32767.0) * grens; }
	double hoek() { return klein(Schrijver::PI_); }
	std::string tekst(size_t hooguit) {
		const size_t lang = static_cast<size_t>(u16());
		if (lang > hooguit || n - o < lang) {
			goed = false;
			o = n;
			return "";
		}
		std::string t(reinterpret_cast<const char*>(p + o), lang);
		o += lang;
		return t;
	}

private:
	const uint8_t* p;
	size_t n, o = 0;
	double echt(double v) {
		if (std::isfinite(v)) return v;
		goed = false;
		return 0.0;
	}
};

}  // namespace net
