// Een schip waar je op rondloopt terwijl het vaart: wat voor elk schip gelijk is. De Thor staat in scheepsdek.h, de Avontuur in avontuurdek.h.
#pragma once
#include "../bron/gd.h"
#include "dek.h"

namespace vletspel {

class Schipdek : public Dek {
public:
	/// Waar het schip nu is.
	void zet(const zeil::Basis& stand, const zeil::Vector3& plek);
	/// Een beeld verder: een deur gaat open voor wie ervoor staat.
	virtual void verder(double dt) = 0;

	double vloer(double x, double z, double y, bool zwemt) const override;
	bool loop(double px, double y, double pz, double& x, double& z, bool zwemt) const override;

	zeil::Vector3 naar_schip(const zeil::Vector3& p) const { return terug * (p - nul); }
	zeil::Vector3 naar_kaart(const zeil::Vector3& p) const { return as * p + nul; }
	/// Na het lopen: staat hij met zijn voeten op het schip? Dan onthouden we waar.
	bool onthoud(double x, double y, double z, bool zwemt);
	virtual bool bij_wiel() const = 0;
	virtual bool binnen() const = 0;             // in de kajuit of de stuurhut

	bool aan_boord = false;
	zeil::Vector3 lok;                           // waar hij staat, in de assen van het schip
	zeil::Vector3 stuurplek;
	double deur[2] = {};                         // 0 dicht .. 1 open; de Avontuur heeft er een aan bakboord en een aan stuurboord

protected:
	static constexpr double TREDE = 0.55, TREDE_ZWEM = 0.75;      // m: zo hoog stap of klim je
	zeil::Vector3 nul;
	/// Hoogte in het schip waar je staat als je voeten op voet zijn; NAN is een muur of overboord.
	virtual double sta(double x, double z, double voet, double stap) const = 0;
	virtual bool mag(const zeil::Vector3& van, const zeil::Vector3& naar, bool zwemt) const = 0;
	virtual double dichtbij() const = 0;         // m van het midden van het schip
	virtual bool hoort_erbij(const zeil::Vector3&) const { return true; }      // nee: hier vaar je niet mee

private:
	zeil::Basis as, terug;
};

}  // namespace vletspel
