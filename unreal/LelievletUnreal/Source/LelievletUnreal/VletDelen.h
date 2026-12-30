// Kleine bundels voor de vlet (VletPawn.h): een regel van het startmenu, de verf van een boot, en de losse delen van andere boten, motorboten en de botenloods.
#pragma once

#include "CoreMinimal.h"
#include "Engine/Texture2D.h"
#include "Math/Float16Color.h"
#include "PixelFormat.h"
#include "RHITypes.h"
#include "Tasks/Task.h"
#include <memory>
#include "VletEigen.h"
#include "VletSchade.h"
#include "../../../zeilkern/eigen/eigen_staat.h"
#include "../../../zeilkern/spel/hekbeeld.h"
#include "../../../zeilkern/spel/hemel.h"

#include "VletDelen.generated.h"

namespace vletspel { class Lijf; }
class AActor;
class AVletGroei; class AVletVlaggen;
class AVletZwanen;
class UAudioComponent;
class UCameraComponent;
class UInstancedStaticMeshComponent;
class UMaterialInstanceDynamic;
class UMeshComponent;
class UVolumetricCloudComponent;
class UPointLightComponent;
class UPoseableMeshComponent;
class URectLightComponent;
class UProceduralMeshComponent;
class USceneComponent; class USkeletalMesh;
class USpotLightComponent;
class USoundAttenuation;
class UReverbEffect;
class USoundWave;
class UStaticMesh;
class UStaticMeshComponent;

/// Een plaatje dat een werker vult en de tekendraad daarna leest: drie vellen om de beurt, dan hoeft er geen kopie van gemaakt te worden.
template <typename T>
struct TVletVellen
{
	using FVel = TSharedPtr<TArray<T>, ESPMode::ThreadSafe>;
	FVel Vellen[3], Nu;      // Nu: het vel waar de werker aan bezig is
	FVel Neem(int32 Aantal)
	{
		Nu.Reset();
		int32 Vrij = 0;      // zijn ze alle drie nog in gebruik, dan komt er voor het laatste een nieuw vel; het oude ruimt de tekendraad op
		while (Vrij < 2 && Vellen[Vrij] && !Vellen[Vrij].IsUnique()) Vrij++;
		if (!Vellen[Vrij] || !Vellen[Vrij].IsUnique())
		{
			Vellen[Vrij] = MakeShared<TArray<T>, ESPMode::ThreadSafe>();
			Vellen[Vrij]->SetNumUninitialized(Aantal);
		}
		Nu = Vellen[Vrij];
		return Nu;
	}
	/// Stuurt het vel van nu naar de videokaart: N bij N punten. Het blijft bestaan tot de tekendraad het gelezen heeft.
	void Stuur(UTexture2D* Plaatje, int32 N)
	{
		FUpdateTextureRegion2D* Vak = new FUpdateTextureRegion2D(0, 0, 0, 0, N, N);
		const uint32 PerPunt = Nu->Num() * sizeof(T) / (N * N);
		Plaatje->UpdateTextureRegions(0, 1, Vak, N * PerPunt, PerPunt, reinterpret_cast<uint8*>(Nu->GetData()), [Vel = Nu](uint8*, const FUpdateTextureRegion2D* Vakken) { delete Vakken; });
		Nu.Reset();
	}
};

/// Een regel in het startmenu.
struct FVletKeuze
{
	const TCHAR* Naam;
	const TCHAR* Plaatje;
	TArray<FString> Standen;
};

/// De kleuren en het zeilnummer van een boot van de club (VletVloot.cpp).
USTRUCT()
struct FBootVerf
{
	GENERATED_BODY()
	UPROPERTY() TObjectPtr<UMaterialInstanceDynamic> Beslag;
	UPROPERTY() TArray<TObjectPtr<UMaterialInstanceDynamic>> Doek;      // grootzeil: bakboord- en stuurboordkant, bij een Bootje ook de fok
	UPROPERTY() TObjectPtr<UMaterialInstanceDynamic> Romp;              // de rest alleen bij de Bootjes van de zeilschool
	UPROPERTY() TObjectPtr<UMaterialInstanceDynamic> Roer;
	UPROPERTY() TObjectPtr<UMaterialInstanceDynamic> Binnen;
	UPROPERTY() TObjectPtr<UMaterialInstanceDynamic> Zwaard;
};

/// Een mens: te voet (VletLopers.cpp) of in een boot (VletBemanning.cpp).
USTRUCT()
struct FLoper
{
	GENERATED_BODY()
	UPROPERTY() TObjectPtr<UMeshComponent> Mens;                     // met skelet of als losse huid (VletMens.cpp)
	UPROPERTY() TObjectPtr<UStaticMeshComponent> Vast;               // in zijn rechterhand
	eigen::Zeiler Kleren;              // die hij nu aanheeft
	FString Ding;                      // het model dat Vast nu toont
	double Sinds = 0.0;                // s sinds zijn huid is bijgewerkt
	bool bWasEr = false, bZonderKop = false;
};

namespace vletspel { struct Uiterlijk; }

/// Het doek dat bij een rif om de giek zit, met de losse bindsels erboven (VletRif.cpp).
USTRUCT()
struct FRifDoek
{
	GENERATED_BODY()
	UPROPERTY() TObjectPtr<UProceduralMeshComponent> Doek;
	UPROPERTY() TArray<TObjectPtr<UStaticMeshComponent>> Bindsels;
	double Getekend = -1.0;            // m doek
};

/// De gestreken fok als pakketje tegen de voorstag (VletFokpak.cpp).
USTRUCT()
struct FFokpak
{
	GENERATED_BODY()
	UPROPERTY() TObjectPtr<UProceduralMeshComponent> Doek; bool bSchouw = false;      // het doek, en de schoot eromheen
};

/// De losse delen van een computerboot of de boot van een andere speler (VletAnderen.cpp, VletUiterlijk.cpp).
USTRUCT()
struct FAndereVlet
{
	GENERATED_BODY()
	UPROPERTY() TObjectPtr<USceneComponent> Wortel;
	UPROPERTY() TArray<TObjectPtr<UStaticMeshComponent>> Delen;
	UPROPERTY() TArray<TObjectPtr<UProceduralMeshComponent>> Zeilen;
	UPROPERTY() TObjectPtr<UStaticMeshComponent> Naam;
	UPROPERTY() TArray<FLoper> Mensen;                        // de stuurman en de rest van de bemanning
	UPROPERTY() TArray<TObjectPtr<UStaticMeshComponent>> Sleeplijn;
	UPROPERTY() TArray<TObjectPtr<UStaticMeshComponent>> Stoot;      // stootwillen: buitenboord, binnenboord
	UPROPERTY() FVletVerf Verf;                                      // als hij in zijn eigen vlet vaart
	UPROPERTY() FVletSchade Schade;
	UPROPERTY() FRifDoek Rif; UPROPERTY() FFokpak Fokpak;
	std::shared_ptr<vletspel::Uiterlijk> Van;                        // van wie dit het laatst was
	int32 Vloot = -1;      // welke van Spel->vloot() hij nu is
	bool bSchouw = false;
	bool bKaal = false;    // alleen de romp is te zien
};

/// De losse delen van een motorboot (VletMotorboot.cpp).
USTRUCT()
struct FMotorboot
{
	GENERATED_BODY()
	UPROPERTY() TObjectPtr<USceneComponent> Wortel;
	UPROPERTY() TArray<TObjectPtr<UStaticMeshComponent>> Delen;
	UPROPERTY() TArray<FLoper> Mensen; UPROPERTY() TArray<TObjectPtr<UProceduralMeshComponent>> Doeken;      // wie hem vaart; de zeilen van de Aphrodite, elk met twee kanten
	UPROPERTY() TObjectPtr<UInstancedStaticMeshComponent> Touw; UPROPERTY() TObjectPtr<UInstancedStaticMeshComponent> Ketting;      // landvasten en de ankerketting, alleen bij de Avontuur (VletAvontuur.cpp)
	UPROPERTY() TObjectPtr<UPointLightComponent> Lamp;              // zacht licht in de stuurhut als jij daar staat, ook alleen bij de Avontuur
	TArray<FTransform> TouwWas, KettingWas;
};

/// Wat er om de boten heen beweegt (VletEffect.cpp).
USTRUCT()
struct FVletEffecten
{
	GENERATED_BODY()
	UPROPERTY() TObjectPtr<UTexture2D> HekPlaatje2;                  // het tweede veld met golven achter de boten; het eerste is AVletPawn::HekPlaatje
	UPROPERTY() TObjectPtr<UTexture2D> Schroef;                      // de kaart met schroefwater
	UPROPERTY() TObjectPtr<UTexture2D> Rompen;                      // de boten waar geen water in hoort
	UPROPERTY() TObjectPtr<UProceduralMeshComponent> Spat;           // druppels en windstrepen
	UPROPERTY() TObjectPtr<AVletGroei> Groei;                        // riet, gras en varens (VletGroei.cpp)
	UPROPERTY() TObjectPtr<AVletVlaggen> Vlaggen;                    // VletVlaggen.cpp
	UPROPERTY() TObjectPtr<AVletZwanen> Zwanen;                      // VletZwanen.cpp
	UPROPERTY() TArray<TObjectPtr<AActor>> Liggers;                  // de afgemeerde vletten uit het level
	UPROPERTY() TArray<TObjectPtr<AActor>> Wieken;                   // van de molens in het level
	UE::Tasks::FTask HekWerk;                  // rekent de golf achter de boot uit (VletWater.cpp)
	vletspel::Hekgolf* HekBezig = nullptr;     // van welke boot, zolang het werk loopt
	vletspel::Hekbeeld HekBeeld;               // welk plaatje wanneer, en waar het ligt
	TVletVellen<FFloat16Color> HekVellen;
	UE::Tasks::FTask SchroefWerk;              // tekent de kaart met schroefwater (VletEffect.cpp)
	bool bSchroefBezig = false;
	FVector2D SchroefPlek = FVector2D::ZeroVector, SchroefStraks = FVector2D::ZeroVector;      // waar de kaart ligt en waar de volgende komt, m
	bool bSchroefAan = false;
	TVletVellen<uint8> SchroefVellen;
};

/// Een model met een skelet, van iedereen in het spel of van een zwaan, en waar zijn botten in rust staan (VletMens.cpp). Leeg: de huid gaat elk beeld opnieuw naar de videokaart.
USTRUCT()
struct FVletMens
{
	GENERATED_BODY()
	UPROPERTY() TObjectPtr<USkeletalMesh> Model;
	bool Er() const { return Model != nullptr; }
	int32 Botten = 0;                  // in het model, ook de wortel
	TArray<int32> Bot;                 // per bot van de zeilkern zijn nummer in het model
	TArray<FTransform> Rust;           // idem, zijn stand in rust in de assen van het model
	TArray<FTransform> Terug;          // idem, van de assen van het model naar die van zijn ouder
	void Lees(const TCHAR* Naam, int32 Aantal);      // het model in /Game/Plas/vlet, met de botten bot_0 tot en met Aantal - 1; klopt er iets niet, dan blijft het leeg
	void Buig(UPoseableMeshComponent* Pop, const float* Standen) const;      // per bot drie assen en het nulpunt, vanuit rust (wal/lijf.h)
};

/// De oefenpontons van Harderhaven, met het licht in hun mast (VletPonton.cpp).
/// Wat je om je heen hoort (VletKlanken.cpp). Elke lus speelt twee keer: overal om je heen, en van de kant waar hij vandaan komt.
USTRUCT()
struct FVletKlanken
{
	GENERATED_BODY()
	UPROPERTY() TArray<TObjectPtr<UAudioComponent>> Rond;            // volgorde van vletspel::Lus
	UPROPERTY() TArray<TObjectPtr<UAudioComponent>> Kant;
	UPROPERTY() TMap<FString, TObjectPtr<USoundWave>> Opnames;
	UPROPERTY() TObjectPtr<USoundAttenuation> Eigen;                // je eigen motor: van dichtbij rondom, van een afstand van de boot (VletGeluid.cpp)
	UPROPERTY() TArray<TObjectPtr<UAudioComponent>> Viertakt;        // je eigen Baldur, Whaly of Animal: stationair en op toeren (VletGeluid.cpp)
	UPROPERTY() TObjectPtr<UReverbEffect> Galm;                      // onder een brug en in de kolk
	float GalmNu = 0.0f; bool bDof = false;                          // hoe hard die nu staat, 0..1; je zit binnen
	UPROPERTY() TObjectPtr<USoundAttenuation> Richting;              // alleen links of rechts; hoe hard rekent het spel uit
	UPROPERTY() TObjectPtr<UAudioComponent> Radio;                   // in de botenloods (VletRadio.cpp)
	int32 RadioKeer = 0; bool bRadioAan = true; double Aanloop = 1.0; // zo hard klinkt je eigen motor al na het starten
	double Verslag = 0.0;                                            // s tot de volgende regel in het log (-geluid)
};

/// Losse geluiden: een klap tegen de steiger en voetstappen (VletGeluid.cpp).
USTRUCT()
struct FVletKlappen
{
	GENERATED_BODY()
	UPROPERTY() TArray<TObjectPtr<USoundWave>> Tikken;
	UPROPERTY() TObjectPtr<USoundWave> Dreun;
	UPROPERTY() TArray<TObjectPtr<USoundWave>> Stappen;      // vier op hout, vier op steen, vier op gras
};

USTRUCT()
struct FVletPontons
{
	GENERATED_BODY()
	UPROPERTY() TArray<TObjectPtr<UStaticMeshComponent>> Delen;
	UPROPERTY() TArray<TObjectPtr<UPointLightComponent>> Lampen;     // het schijnsel op dek
	UPROPERTY() TArray<TObjectPtr<UProceduralMeshComponent>> Gloed;  // de lamp zelf, ook van ver een punt
	UPROPERTY() TArray<TObjectPtr<UMaterialInstanceDynamic>> Verf;   // van binnen naar buiten, voor alle drie dezelfde
};

/// De botenhelling en de botenloods (VletHelling.cpp).
USTRUCT()
struct FVletHelling
{
	GENERATED_BODY()
	UPROPERTY() TObjectPtr<UStaticMeshComponent> Kar;
	UPROPERTY() TArray<TObjectPtr<UStaticMeshComponent>> Wielen;
	UPROPERTY() TArray<TObjectPtr<UStaticMeshComponent>> Deuren;
	UPROPERTY() TArray<TObjectPtr<UStaticMeshComponent>> Bokken;     // onder een geparkeerde boot
	UPROPERTY() TArray<TObjectPtr<UStaticMeshComponent>> Nummers;    // op de vloer: per plek het witte en het gele
	UPROPERTY() TArray<TObjectPtr<URectLightComponent>> Lampen;       // de tl-buizen in de loods
	UPROPERTY() TObjectPtr<USceneComponent> TouwPlek;
	UPROPERTY() TArray<TObjectPtr<UStaticMeshComponent>> Touw;
	float Licht = 14.0f;               // candela per tl-lamp overdag (-loodslicht=)
	int32 Kijk = 0;                    // de laatste camerastand die het spel vroeg
	bool bBezig = false;               // het vorige beeld
	bool bFoto = false;                // -loodsfoto
};

/// De twee sluizen van de vaarroute (VletSluis.cpp, geluid in zeilkern/spel/klanken.cpp).
USTRUCT()
struct FVletSluis
{
	GENERATED_BODY()
	UPROPERTY() TArray<TObjectPtr<UStaticMeshComponent>> Delen;      // per kant van een sluis tien
	UPROPERTY() TArray<TObjectPtr<UMaterialInstanceDynamic>> Stof;   // steen en hout, nat tot aan het water
	TArray<int32> StofNr;                                            // welk peil bij die stof hoort
	TArray<FLinearColor> Peil;                                       // van elke kant, en daarna van elke kolk
	UPROPERTY() TArray<TObjectPtr<UPointLightComponent>> Lampen;     // in de lichtmasten, zoveel als een sluis er heeft
	UPROPERTY() TArray<TObjectPtr<UProceduralMeshComponent>> Kappen; // het lichtgevende vlak onder in elke kap
	UPROPERTY() TObjectPtr<UMaterialInstanceDynamic> Schijn;
	UPROPERTY() TObjectPtr<UProceduralMeshComponent> Ramen;          // het licht achter de ramen (VletSluisRamen.cpp)
	UPROPERTY() TArray<TObjectPtr<UMaterialInstanceDynamic>> RaamStof; // een per strook, van onder naar boven
	UPROPERTY() TObjectPtr<UPointLightComponent> RaamLamp;           // wat er door de erker op de kade valt
};

/// De wolken boven de plas (VletWolken.cpp).
USTRUCT()
struct FVletWolken
{
	GENERATED_BODY()
	UPROPERTY() TObjectPtr<UVolumetricCloudComponent> Laag;
	UPROPERTY() TObjectPtr<UMaterialInstanceDynamic> Stof;           // leeg: de gewone wolken van Unreal
	vletspel::Wolkendek Dek;                                         // zoals het er nu uitziet
	vletspel::Punt Drijf;
	UPROPERTY() TArray<TObjectPtr<UMaterialInstanceDynamic>> Planten; // alles met blad, om te laten waaien
	vletspel::Plantenwind Wind;
	double Onder = 0.0, Dik = 0.0;                                   // m, zoals de laag nu staat
	double Zelf = -1.0;                                              // -bedekking= op de opdrachtregel
	bool bVast = false, bKlaar = false;                              // bVast: -belichting= gaat voor; bKlaar: past al een keer bij het weer
};

/// De lantaarns langs het water die dicht genoeg bij staan om echt licht te geven (VletLantaarns.cpp).
USTRUCT()
struct FVletLantaarns
{
	GENERATED_BODY()
	UPROPERTY() TArray<TObjectPtr<USpotLightComponent>> Lampen;
	TArray<bool> Doof;                                               // gaat uit, want er staan er andere dichterbij
	TArray<int32> Bij;                                               // welke lantaarn elke lamp nu is, of -1
	TArray<float> Fel;                                               // 0..1, komt en gaat geleidelijk
	TArray<FVector> Koppen;                                          // waar het licht van elke lantaarn vandaan komt
	double Wacht = 0.0;                                              // s tot er weer gekeken wordt welke het dichtst bij staan
};
