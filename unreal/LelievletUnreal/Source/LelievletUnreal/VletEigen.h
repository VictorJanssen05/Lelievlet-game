// Wat Unreal onthoudt over je eigen vlet en je zeiler (VletEigen.cpp en VletEigenVerf.cpp), en over de verf van de vlet van een ander.
#pragma once

#include "CoreMinimal.h"
#include <memory>
#include <string>
#include "beeld.h"

#include "VletFrituur.h"
#include "VletEigen.generated.h"

class UMaterialInstanceDynamic;
class UProceduralMeshComponent;
class UTexture2D;
struct FEigenBron;

/// Hoe een eigen vlet nu geverfd is: die van jou, en bij samen zeilen die van een ander.
USTRUCT()
struct FVletVerf
{
	GENERATED_BODY()
	UPROPERTY() TObjectPtr<UProceduralMeshComponent> Naam;             // de letters op de boeg
	UPROPERTY() TObjectPtr<UTexture2D> Letters;
	UPROPERTY() TArray<TObjectPtr<UTexture2D>> Nummers;                // grootzeil, bakboord en stuurboord
	UPROPERTY() TArray<TObjectPtr<UMaterialInstanceDynamic>> Doek;
	UPROPERTY() TObjectPtr<UMaterialInstanceDynamic> Beslag;
	vletspel::EigenBeeld Toont;        // zo is de boot nu geverfd
	int32 NaamDeuk = -1;               // de versie van de deuken waarmee de letters gebogen zijn
	bool bOpBoot = false;              // deze boot is nu een eigen vlet
};

USTRUCT()
struct FVletEigen
{
	GENERATED_BODY()
	UPROPERTY() FVletVerf Verf;                                        // van de boot waar je in vaart
	UPROPERTY() TArray<TObjectPtr<UMaterialInstanceDynamic>> Kleren;   // van de stuurman en van de schipper aan wal

	std::shared_ptr<FEigenBron> Bron;  // de letters en cijfers uit Bron (VletEigenVerf.cpp)

	int32 Versie = -1;                 // van het profiel, zoals het laatst bekeken
	int32 Plek = -2;                   // waar je vlet in de lijst met boten staat
	std::string Bewaard;               // zoals het op schijf staat
	double Wacht = -1.0;               // s tot het bewaard wordt, na een verandering
	double Zeker = 0.0;                // s sinds de laatste keer kijken of er iets te bewaren is

	int32 Kijk = -1;                   // waar de camera heen kijkt (vletspel::EigenBeeld::Kijk), -1 = nergens
	double Hoek = 0.0, Hoogte = 0.0, Afstand = 0.0;                    // waar hij heen gaat
	double NuHoek = 0.0, NuHoogte = 0.0, NuAfstand = 0.0;
	FVector NuPunt = FVector::ZeroVector;                              // in de assen van de boot, m
	FVector2D Muis = FVector2D::ZeroVector;
	bool bBakboord = false;            // je zeiler zit aan bakboord
	bool bSleept = false;
	bool bFoto = false;                // -vletfoto
};
