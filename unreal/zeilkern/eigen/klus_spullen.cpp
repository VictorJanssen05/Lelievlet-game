// De lijst van spullen in de verfhoek.
#include "klus_spullen.h"

namespace eigen {

const SpulInfo SPUL[SPULLEN] = {
	{"p80", SCHUURPAPIER, "Schuurpapier korrel 80 (grof)", "K80", 0.42f, 0.20f, 0.11f, 80},
	{"p120", SCHUURPAPIER, "Schuurpapier korrel 120", "K120", 0.58f, 0.29f, 0.14f, 120},
	{"p150", SCHUURPAPIER, "Schuurpapier korrel 150", "K150", 0.70f, 0.42f, 0.20f, 150},
	{"p240", SCHUURPAPIER, "Schuurpapier korrel 240 (fijn)", "K240", 0.80f, 0.62f, 0.36f, 240},
	{"ammonia", SOP, "Fles ammonia", "Ammonia", 0.55f, 0.78f, 0.62f, 0},
	{"water", SPONS, "Emmer schoon water met spons", "Water", 0.30f, 0.58f, 0.85f, 0},
	{"rood", VERF, "Rode verf (romp)", "Rood", 0.36f, 0.045f, 0.075f, 0},
	{"geel", VERF, "Gele verf (berghout)", "Geel", 0.855f, 0.627f, 0.086f, 0},      // zoals "geel" in Python/plas/bootverf.py, iets doffer dan in Godot
	{"beige", VERF, "Beige verf (dolboord)", "Beige", 0.74f, 0.54f, 0.30f, 0},
	{"lak", VERF, "Blanke lak (houtwerk)", "Lak", 0.62f, 0.36f, 0.12f, 0},
	{"grond", VERF, "Grondverf (op blank staal)", "Grond", 0.55f, 0.56f, 0.55f, 0},
	{"brander", VLAM, "Gasbrander (maakt staal zacht)", "Brander", 0.10f, 0.30f, 0.62f, 0},
	{"hamer", KLOP, "Uitdeukhamer", "Hamer", 0.25f, 0.27f, 0.30f, 0},
};

const char* korrel_tip(int spul) {
	switch (spul) {
	case K80: return "Korrel 80: snel, maar er gaat ook goede verf af. Prima op staal.";
	case K120: return "Korrel 120: vlot, met wat minder schade eromheen.";
	case K150: return "Korrel 150: rustiger en netjes. Ook goed voor hout.";
	case K240: return "Korrel 240: langzaam, maar er gaat niets extra stuk.";
	default: return "";
	}
}

}  // namespace eigen
