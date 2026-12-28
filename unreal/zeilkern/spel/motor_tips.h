// In een motorboot: gas geven zonder vooruit te komen is klem liggen, en dan hoort de speler welke kant hij op moet. En of hij planeert, zonder te flikkeren.
// Wie instapt en niets doet, hoort hoe hij gas geeft.
#pragma once
#include <cmath>

namespace vletspel {

class MotorTips {
public:
	/// vrij: hij ligt niet vast en sleept niet; zwaar: een schip dat maar langzaam op gang komt.
	void stap(double gas, double vaart, bool plan, bool vrij, bool zwaar, double dt) {
		const double nodig = zwaar ? 10.0 : 5.0, traag = zwaar ? 0.25 : 1.1;      // s en m/s
		const int kant = gas > 0.25 ? 1 : gas < -0.25 ? -1 : 0;
		if (!vrij || kant == 0 || kant != zelfde || std::fabs(vaart) > (stil > nodig ? traag * 1.5 : traag)) stil = 0.0;
		else stil += dt;
		zelfde = kant;
		vast_zit = stil > nodig ? kant : 0;
		wissel = plan == planeert_ ? 0.0 : wissel + dt;
		if (wissel > 0.7) planeert_ = plan, wissel = 0.0;
	}
	/// kan_weg: gas geven helpt nu; aan de landvasten van een schip niet.
	void begin(double gas, bool kan_weg, double dt) {
		if (std::fabs(gas) > 0.1) gaf_gas = true;
		wacht = gaf_gas || !kan_weg ? 0.0 : wacht + dt;
	}
	bool gas_hoe() const { return wacht > WACHT; }
	void stop() { *this = MotorTips(); }
	/// 1: vooruit gaat niet, -1: achteruit gaat niet, 0: niets aan de hand.
	int klem() const { return vast_zit; }
	bool planeert() const { return planeert_; }

private:
	static constexpr double WACHT = 5.0;      // s
	double wacht = 0.0;
	bool gaf_gas = false;
	double stil = 0.0, wissel = 0.0;      // s
	int zelfde = 0, vast_zit = 0;
	bool planeert_ = false;
};

}  // namespace vletspel
