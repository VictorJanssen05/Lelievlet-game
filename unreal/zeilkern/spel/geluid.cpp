// Hoe hard wind, water en een klap klinken (scripts/audio/sailing_audio.gd).
#include "geluid.h"

#include <algorithm>
#include <cmath>

namespace vletspel {

static constexpr double WIND_MAX = 0.18, WATER_MAX = 0.42;
static constexpr double BOTS_MIN = 0.15;      // m/s: zachter aanleggen maakt geen geluid
static constexpr double BOTS_RUST = 0.25;     // s tussen twee klappen, anders ratelt het langs een steiger

static double zacht(double van, double tot, double x) {
	const double t = std::clamp((x - van) / (tot - van), 0.0, 1.0);
	return t * t * (3.0 - 2.0 * t);
}

double Geluid::wind_doel(double wind_ms) { return WIND_MAX * zacht(0.0, 12.0, wind_ms); }
double Geluid::water_doel(double vaart_ms) { return WATER_MAX * std::clamp(0.12 + std::fabs(vaart_ms) / 3.5, 0.0, 1.0); }
double Geluid::klap_sterkte(double snelheid) { return snelheid < BOTS_MIN ? 0.0 : std::clamp(0.2 + snelheid * 0.4, 0.0, 1.0); }
double Geluid::dreun_deel(double snelheid) { return zacht(0.5, 1.4, snelheid); }

void Geluid::volg(double dt, double wind_ms, double vaart_ms, double klap_ms) {
	const double k = std::min(1.0, dt * 1.5);
	wind += (wind_doel(wind_ms) - wind) * k;
	water += (water_doel(vaart_ms) - water) * k;
	rust = std::max(0.0, rust - dt);
	tik = dreun = 0.0;
	const double s = klap_sterkte(klap_ms);
	if (s <= 0.0 || rust > 0.0) return;
	rust = BOTS_RUST;
	const double hoek = dreun_deel(klap_ms) * std::acos(-1.0) * 0.5;
	if (std::cos(hoek) > 0.05) tik = s * std::cos(hoek);
	if (std::sin(hoek) > 0.05) dreun = s * std::sin(hoek);
}

}  // namespace vletspel
