// Wat de schipper van een schip moet weten om erop te lopen: waar de vloer is en waar een wand staat. Zie scheepsdek.h.
#pragma once

namespace vletspel {

class Dek {
public:
	virtual ~Dek() = default;
	/// Vloer op deze plek van de kaart voor iemand met zijn voeten op y, of NAN als hier geen dek is.
	virtual double vloer(double x, double z, double y, bool zwemt) const = 0;
	/// Mag hij van (px, y, pz) naar (x, z)? Zo niet, dan schuift hij langs de wand: x en z worden waar hij uitkomt.
	virtual bool loop(double px, double y, double pz, double& x, double& z, bool zwemt) const = 0;
};

}  // namespace vletspel
