// De dronevlucht voor het laadscherm (tools/laadfilm/maak_laadfilm.gd): de hele club op de plas, en waar de drone dan hangt.
// Opnemen doet Unreal met -laadfilm (Source/VletLaadfilm.cpp).
#pragma once
#include "../boten/motorboot.h"
#include "../boten/schipper.h"
#include "race_spel.h"

namespace vletspel {

using namespace zeil;

class Film {
public:
	static constexpr double DUUR = 31.0, INLOOP = 12.0;      // s; de laatste seconde vloeit bij het coderen over in het begin, en eerst varen ze zonder camera
	static const Vector2 HELD;                               // hier begint de eerste vlet, midden op de plas
	static constexpr double HELD_KOERS = 315.0;              // graden: halve wind, want de wind komt uit 225

	struct Zeiler {
		int vloot;                         // welke van boten::VLOOT
		boten::Schipper schipper;
		BootStand vorig, nieuw;
	};
	struct Motor {
		std::string sleutel;               // welke motorboot: thor, avontuur, rib of baldur
		boten::MotorInvoer in;
		double koers = 0.0, hendel = 0.0;  // rad en 0..1: die houdt hij, als hij geen boeien heeft
		double wiel = 0.0;
		std::vector<Vector2> boeien;       // m verder weg en naar rechts, gezien vanaf de eerste vlet
		bool rond = false;                 // na de laatste boei weer naar de eerste
		size_t nu = 0;
	};

	explicit Film(EnvState& env);
	/// Een rekenstap van de zeilers. held: waar de eerste vlet is, en zijn vaart.
	void stap(double dt, const Vector2& held, const Vector2& vaart, EnvState& env, const LakeData& plas);
	/// Wat de schipper van deze motorboot doet; niets als hij niet meedoet.
	const boten::MotorInvoer* stuur(const std::string& sleutel, const boten::Motorboot& boot, double dt);
	/// Een plek gezien vanaf de eerste vlet, aan het begin.
	static Vector2 plek(double verder, double rechts);

	struct Oog { Vector3 plek; double koers, helling; };      // rad: kompas, en omhoog
	/// De drone klimt langzaam schuin omhoog en naar achteren, zonder te draaien of te hellen.
	Oog oog() const;
	double tijd() const { return t - INLOOP; }      // s in de film, onder nul tijdens het invaren

	std::vector<Zeiler> zeilers;
	struct Begin { std::string sleutel; Vector2 plek; double koers; };      // graden
	static std::vector<Begin> motorboten();

private:
	double t = 0.0;
	Vector2 volg, vaart;      // de eerste vlet zonder het schommelen: daar hangt de drone aan
	std::vector<Motor> motoren;
};

}  // namespace vletspel
