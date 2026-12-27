// Wat Unreal onthoudt over de schade aan je eigen vlet (VletSchade.cpp) en over het klussen in de botenloods (VletKlus.cpp).
#pragma once

#include "CoreMinimal.h"
#include <vector>

#include "VletSchade.generated.h"

class UAudioComponent;
class UMaterialInstanceDynamic;
class UPointLightComponent;
class UProceduralMeshComponent;
class USoundWave;
class UStaticMesh;
class UStaticMeshComponent;
class UTexture2D;
class USceneComponent;
struct FRompWerk;
namespace eigen { struct Kuil; struct SchadeBeeld; }

/// Van welke boot: wat AVletPawn::WerkSchade ervan moet weten.
struct FSchadeVan
{
	const eigen::SchadeBeeld* Beeld = nullptr;      // leeg: er is geen schade te tekenen op deze boot
	const std::vector<eigen::Kuil>* Kuil = nullptr;
	int32 Versie = 0;                               // van de deuken
	float Vuil = 0.0f;
	USceneComponent* Wortel = nullptr;
	const UStaticMeshComponent* Romp = nullptr;     // het gewone model
	bool bRompTeZien = true;
};

/// Een vel met krassen over de romp of over een stuk hout (eigen::SchadeBeeld).
USTRUCT()
struct FSchadeLaag
{
	GENERATED_BODY()
	UPROPERTY() TObjectPtr<UProceduralMeshComponent> Vel;
	UPROPERTY() TArray<TObjectPtr<UTexture2D>> Platen;                 // A, B en Eig van M_schade
	UPROPERTY() TObjectPtr<UMaterialInstanceDynamic> Verf;
	int32 Vorm = -1, Plaat = -1;                                       // de versies die er nu staan
};

/// Van je eigen vlet, en van die van elke andere speler.
USTRUCT()
struct FVletSchade
{
	GENERATED_BODY()
	UPROPERTY() FSchadeLaag Krassen;
	UPROPERTY() TObjectPtr<UProceduralMeshComponent> Romp;             // de romp met deuken, in plaats van het gewone model
	UPROPERTY() TObjectPtr<UProceduralMeshComponent> Vuil;
	UPROPERTY() TObjectPtr<UMaterialInstanceDynamic> VuilVerf;
	TSharedPtr<FRompWerk> Werk;        // de romp die op de achtergrond gebogen wordt
	bool bRomp = false;                // vlet_romp.glb is ingelezen
	bool bToont = false;               // het vorige beeld: er was schade te tekenen
	bool bDeuken = false;
	int32 Deuken = -1;                 // de versie van de deuken die er nu staat
	bool bFoto = false;                // -schadefoto
};

USTRUCT()
struct FVletKlus
{
	GENERATED_BODY()
	UPROPERTY() TObjectPtr<UStaticMeshComponent> Verfhoek;
	UPROPERTY() TArray<TObjectPtr<UStaticMeshComponent>> Spullen;      // eigen::Spul
	UPROPERTY() TArray<TObjectPtr<UStaticMeshComponent>> Hout;         // de giek en de riem
	UPROPERTY() TArray<FSchadeLaag> Krassen;                           // daarop
	UPROPERTY() TObjectPtr<UStaticMeshComponent> Reserve;              // de reservevlet, alleen de romp
	UPROPERTY() FSchadeLaag ReserveKrassen;
	UPROPERTY() TArray<TObjectPtr<UStaticMeshComponent>> Handen;       // twee handen en twee armen
	UPROPERTY() TObjectPtr<UStaticMeshComponent> Vast;                 // rechts
	UPROPERTY() TObjectPtr<UStaticMeshComponent> Pot;                  // links
	UPROPERTY() TObjectPtr<UStaticMeshComponent> Schuim;
	UPROPERTY() TObjectPtr<UStaticMeshComponent> Vlam;
	UPROPERTY() TObjectPtr<UProceduralMeshComponent> Stof;
	UPROPERTY() TObjectPtr<UMaterialInstanceDynamic> Oplicht;
	UPROPERTY() TObjectPtr<UPointLightComponent> Lamp;
	UPROPERTY() TMap<FString, TObjectPtr<UStaticMesh>> Modellen;       // blijven geladen, dan hapert het wisselen niet
	UPROPERTY() TMap<FString, TObjectPtr<USoundWave>> Opnames;
	UPROPERTY() TObjectPtr<UAudioComponent> Lus;
	FString LusNaam;
	int32 Kijkt = -1, Hamer = 0, Bel = 0;
	bool bBezig = false;               // het vorige beeld
	bool bFoto = false;                // -klusfoto
};
