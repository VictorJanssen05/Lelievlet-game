// Het anker van de Avontuur: de lier laat het zakken en haalt het op, de ketting hangt in een boog en ligt verderop op de bodem, en het anker
// houdt tot er te hard of te steil aan getrokken wordt. Dan krabt het: het schuift over de bodem en graaft zich na een paar meter weer in.
// Het schip merkt er alleen de trek aan zijn boeg van, dus zwaaien op de wind gaat vanzelf.
#pragma once
#include <string>

#include "../bron/wachtschip_physics.h"

namespace boten {

using namespace zeil;

class Anker {
public:
	enum Fase { OP, ZAKT, LIGT, HAALT };
	static constexpr double KLUIS[3] = {11.19, 1.05, -0.49};      // in de assen van het schip: hier gaat de ketting door de huid (model, dekspullen.py)
	static constexpr double MEEST = 40.0;                         // m ketting aan boord, aanname
	static constexpr double WIEL = 0.07;                          // m, straal van het kettingwiel

	Fase fase = OP;
	double ketting = 0.0, doel = 0.0;      // m buiten de kluis, en zoveel laat de lier uitlopen
	bool grond = false;                    // het anker ligt op de bodem; anders hangt het aan de ketting
	Vector2 plek;                          // en daar ligt het, op de kaart
	double bodem = 1.3;                    // m water op die plek
	double trek = 0.0;                     // N aan de boeg
	double krabt = 0.0;                    // m/s dat het anker over de bodem schuift
	double lier = 0.0;                     // rad, stand van het kettingwiel
	/// Tussen de vorige en deze stap, t = 0..1.
	double ketting_op(double t) const { return lerpf(ketting_was, ketting, t); }
	double lier_op(double t) const { return lerpf(lier_was, lier, t); }

	/// De ketting als kettinglijn. trek: N, plat; top: m langs die lijn van het laagste punt tot de kluis; ligt: m op de bodem; hoek: rad waaronder hij aan het anker trekt.
	struct Boog { double trek = 0.0, top = 0.0, ligt = 0.0, hoek = 0.0; };
	/// lang: m ketting, hoog: m van de bodem tot de kluis, ver: m van de kluis tot het anker, plat gemeten.
	static Boog boog(double lang, double hoog, double ver);
	/// Waar de ketting is, zoveel m vanaf de kluis: x plat in de richting van het anker, y omlaag.
	static Vector2 langs(const Boog& b, double m);
	/// Zoveel N houdt het anker, met wat er aan ketting op de bodem ligt.
	double houdt(const Boog& b) const;

	std::string wissel();                  // laten zakken, of ophalen; geeft terug wat er gebeurt
	std::string vier();                    // vijf meter ketting erbij: dan trekt hij vlakker en houdt het anker beter
	bool uit() const { return fase != OP; }
	/// Zoals een ander hem uitrekende (samen zeilen): het ligt dan al goed.
	void neem(const Anker& a);
	/// Een rekenstap. diepte: m water onder de boeg. Geeft de kracht op het schip zoals WachtschipPhysics::lijn_kracht.
	Vector3 stap(WachtschipPhysics& schip, double diepte, double dt);

private:
	double ketting_was = 0.0, lier_was = 0.0;
	double ingraven = 0.0;                 // 0..1
	double hoogte = 0.0;                   // m van de bodem tot de kluis
};

}  // namespace boten
