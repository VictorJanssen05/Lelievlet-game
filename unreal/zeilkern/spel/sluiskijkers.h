// Wandelaars die bij de sluizen blijven staan kijken als jij schut: twee aan de leuning van de Langepadbrug, twee die langs de Bergsluis met je meelopen.
#pragma once
#include <memory>
#include <vector>

#include "../route/sluizen.h"
#include "../wal/lijf.h"
#include "beeld.h"

namespace vletspel {

/// Een hoofd dat jou volgt en soms even ergens anders kijkt.
struct KijktMee {
	double kop = 0.0, kop_v = 0.0, op = 0.0, op_v = 0.0, let_t = 0.0;      // hoe zijn hoofd staat, en s tot hij even ergens anders kijkt
	bool let_op = true;
	/// naar: van hem naar jou (m op de kaart); hoger: hoeveel m jij hoger bent.
	void stap(double dt, double t, double koers, const zeil::Vector2& naar, Lijf& lijf, double hoger = -1.6);
};

/// Een keer zwaaien, na Lijf::volg.
struct Zwaait {
	double t = -1.0, f = 0.0;      // s dat hij al zwaait (onder nul: niet), en hoe ver zijn arm mee is
	void begin() { if (t < 0.0) t = 0.0, f = 1.0; }
	/// kan: anders laat hij zijn arm zakken. wie: hoe hij het doet.
	void stap(double dt, bool kan, uint32_t wie, Lijf& lijf);
};

class SluisKijkers {
public:
	/// Een beeld verder. ik: waar jij bent; wie dichtbij genoeg is om te zien komt erbij in uit.
	void stap(double dt, const route::Sluizen& s, const zeil::Vector2& ik, double t, const Lijf& model, std::vector<AndereLoper>& uit);

private:
	struct Kijker {
		double langs = -1.0, vaart = 0.0, koers = 0.0, sinds = 0.0;      // m van deur a (-1: nog niet neergezet), m/s, rad, s dat je dichtbij bent
		bool loopt = false, dichtbij = false;
		KijktMee kijkt;
		Zwaait zwaait;
		std::unique_ptr<Lijf> lijf;
	} wie[2][2];
};

}  // namespace vletspel
