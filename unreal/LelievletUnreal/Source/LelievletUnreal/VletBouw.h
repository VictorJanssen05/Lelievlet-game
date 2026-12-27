// Zelf een parkoers maken in Unreal: muis en controller voor de kaart, en de eigen parkoersen als bestanden op de schijf.
// Het scherm zelf staat in zeilkern/spel/bouw_scherm.cpp.
#pragma once

#include "CoreMinimal.h"
#include "vlet_spel.h"

class APlayerController;

struct FVletBouw
{
	bool bFoto = false;                // -bouwfoto

	/// De bestanden uit Saved/Parkoersen. Zelf bestanden erbij zetten mag, ook die van het Godot-spel.
	void Lees(vletspel::VletSpel& Spel);
	/// Elk beeld dat het scherm open is; schrijft alleen wat veranderd is.
	void Bewaar(const vletspel::VletSpel& Spel);
	/// Slepen, schuiven, zoomen en het kruis van de controller erbij.
	void Invoer(const APlayerController& Speler, vletspel::SchermInvoer& In);
	/// Klikt zich door het scherm; geeft de naam van de foto die nu gemaakt moet worden, of niets. Klaar is TEXT("").
	const TCHAR* Foto(double Toen, double Nu, vletspel::VletSpel& Spel);

private:
	int Versie = 0;
	std::map<std::string, std::string> Bewaard;
	bool bNep = false;                 // voor de foto's: hier wordt dit beeld geklikt
	double NepX = 0.0, NepY = 0.0;
};
