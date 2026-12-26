// Hoe hard wind, water en een klap klinken (scripts/audio/sailing_audio.gd). Het afspelen gebeurt in VletGeluid.cpp.
#pragma once

namespace vletspel {

class Geluid {
public:
	double wind = 0.0, water = 0.0;      // sterkte van de twee lussen nu, 0..1
	double tik = 0.0, dreun = 0.0;       // dit beeld af te spelen: doffe tik op de romp en zware klap; 0 = niets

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
