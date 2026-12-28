// Hoe hard wind, water en een klap klinken (scripts/audio/sailing_audio.gd). Het afspelen gebeurt in VletGeluid.cpp.
#pragma once
#include <string>

namespace vletspel {

/// Welke opnames bij deze boot horen: de tweetakt van de RIB (twee lussen), de diesel van de Thor, de DAF van de Avontuur (weer twee),
/// of de viertakt van Baldur, Whaly en Animal (ook twee).
enum class Klank { BUITENBOORD, DIESEL, SCHIP, VIERTAKT };
constexpr int KLANKEN = 4;
/// Welke motor hoort bij de boot met deze sleutel?
Klank motorklank(const std::string& sleutel);

/// Hoe hard de lus van stationair en die van op toeren klinken, en zoveel sneller afgespeeld. De diesel heeft alleen laag.
struct MotorMix { double laag = 0.0, hoog = 0.0, toon_laag = 1.0, toon_hoog = 1.0; };
MotorMix motormix(double toeren, double gas, Klank klank);

class Geluid {
public:
	double wind = 0.0, water = 0.0;      // sterkte van de twee lussen nu, 0..1
	double tik = 0.0, dreun = 0.0;       // dit beeld af te spelen: doffe tik op de romp en zware klap; 0 = niets

	double motor_laag = 0.0, motor_hoog = 0.0;                // sterkte van de twee lussen van een buitenboordmotor of de DAF
	double diesel = 0.0, toon_diesel = 1.0;                   // en van de Thor, die maar een lus heeft
	double toon_laag = 1.0, toon_hoog = 1.0;                  // zoveel sneller afspelen

	/// Elk beeld: het toerental van de motor, 0 = uit, en hoeveel gas (0..1). Uit scripts/audio/motor_klank.gd.
	void motor(double toeren, double gas, Klank klank = Klank::BUITENBOORD);
	/// Elk beeld. wind_ms: schijnbare wind, vaart_ms: vaart door het water, klap_ms: snelheid van een nieuwe botsing of 0.
	void volg(double dt, double wind_ms, double vaart_ms, double klap_ms);

	static double wind_doel(double wind_ms);
	static double water_doel(double vaart_ms);
	static double klap_sterkte(double snelheid);
	static double dreun_deel(double snelheid);

private:
	double rust = 0.0;
};

}  // namespace vletspel
