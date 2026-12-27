// Hoe hard wind, water en een klap klinken (scripts/audio/sailing_audio.gd).
#include "geluid.h"

#include <algorithm>
#include <cmath>

namespace vletspel {

static constexpr double WIND_MAX = 0.18, WATER_MAX = 0.42;
static constexpr double MOTOR_LAAG = 900.0, MOTOR_HOOG = 4500.0, MOTOR_MAX = 0.5, DIESEL = 1100.0;      // toeren van de opnames
static constexpr double SCHIP_LAAG = 575.0, SCHIP_HOOG = 1800.0, SCHIP_MAX = 0.55;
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

/// Stationair en op toeren vloeien in elkaar over; de toon stijgt minder dan evenredig, anders klinkt een opname onecht.
void Geluid::motor(double toeren, double gas, Klank klank) {
	motor_laag = motor_hoog = diesel = 0.0;
	if (toeren < 1.0) return;
	const auto toon = [&](double opname) { return std::clamp(std::pow(toeren / opname, 0.7), 0.5, 2.0); };
	if (klank == Klank::DIESEL) {
		toon_diesel = toon(DIESEL);
		diesel = MOTOR_MAX * (0.6 + 0.4 * std::clamp(gas, 0.0, 1.0));
		return;
	}
	const bool schip = klank == Klank::SCHIP;
	const double laag = schip ? SCHIP_LAAG : MOTOR_LAAG, hoog = schip ? SCHIP_HOOG : MOTOR_HOOG;
	toon_laag = toon(laag);
	toon_hoog = toon(hoog);
	const double hoek = zacht(laag + 0.15 * (hoog - laag), laag + 0.75 * (hoog - laag), toeren) * std::acos(-1.0) * 0.5;
	const double g = std::clamp(gas, 0.0, 1.0), sterkte = schip ? SCHIP_MAX * (0.6 + 0.4 * g) : MOTOR_MAX * (0.55 + 0.45 * g);
	motor_laag = sterkte * std::cos(hoek);
	motor_hoog = sterkte * std::sin(hoek);
}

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
