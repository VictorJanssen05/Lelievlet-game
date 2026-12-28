// De bemanning leeft mee: juichen als er iets gelukt is, en naar voren schieten bij een botsing. Ieder op zijn eigen moment.
#pragma once
#include <cstdint>

namespace vletspel {

/// Wat er tot nu toe gebeurd is; elke keer dat een getal omhoog gaat, reageren ze.
struct Beleefd {
	int gelukt = 0;             // een opdracht van een les
	int gehaald = 0;            // een hele les, of over de finish
	double klap = 0.0;          // m/s van een botsing in dit beeld, of 0
};

class Meeleven {
public:
	static constexpr int MENSEN = 4;
	void stap(double dt, const Beleefd& b, int aantal, int nummer);
	/// s dat hij al juicht; 0 als hij dat niet doet.
	double juicht(int i) const { return wie[i].t > 0.0 ? wie[i].t : 0.0; }
	void klaar(int i) { wie[i].t = 0.0; wie[i].wacht = -1.0; }
	uint32_t manier(int i) const { return wie[i].manier; }
	/// rad die hij door de klap naar de boeg schiet.
	double schiet(int i) const { return wie[i].schiet; }

private:
	struct Een {
		double wacht = -1.0, t = 0.0;                     // s tot hij begint
		uint32_t manier = 0;
		double stoot = 0.0, schiet = 0.0, snel = 0.0;      // m/s die hij nog moet voelen; rad, rad/s
		double schrik = 0.0;                              // s tot hij hem voelt
	} wie[MENSEN];
	Beleefd was;
	bool begonnen = false;
	uint32_t lot = 0;
	double kans();
};

}  // namespace vletspel
