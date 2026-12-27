// Overdag, avondzon, schemering en donker: stand en kleur van de zon of de maan, en de belichting die daarbij hoort.
#include "VletPawn.h"

#include "Camera/CameraComponent.h"
#include "Components/DirectionalLightComponent.h"
#include "Components/SkyLightComponent.h"
#include "Engine/DirectionalLight.h"
#include "Engine/SkyLight.h"
#include "EngineUtils.h"
#include "Misc/CommandLine.h"
#include "Misc/Parse.h"
#include "VletHulp.h"

namespace
{
	struct FDagdeel
	{
		const TCHAR* Naam;
		const TCHAR* Tekst;
		double Hoogte;           // graden boven de horizon (scripts/render/daylight.gd)
		float Sterkte;           // van de zon of de maan
		FLinearColor Kleur;      // laag bij de horizon kleurt de lucht van Unreal de zon zelf al
		float Hemellicht;
		float Belichting;        // stops
	};
	const FDagdeel Dagdelen[] = {
		{ TEXT("overdag"), TEXT("Overdag"), 40.0, 9.0f, FLinearColor::White, 1.6f, -0.45f },
		{ TEXT("avondzon"), TEXT("Avondzon"), 10.0, 9.0f, FLinearColor::White, 1.6f, 0.5f },
		{ TEXT("schemering"), TEXT("Schemering"), 2.5, 6.0f, FLinearColor::White, 1.6f, 2.1f },
		{ TEXT("donker"), TEXT("Donker"), 23.0, 0.12f, FLinearColor(0.61f, 0.76f, 1.0f), 1.6f, 5.0f },
	};
	constexpr double ZonRichting = 218.0;      // graden op het kompas, zuidwest
	constexpr float ZonBreed = 1.3f;           // graden: hoe groter, hoe zachter de rand van een schaduw (de echte zon is 0,5)
	constexpr float Weerkaatst = 2.2f;         // licht dat via water, gras en blad in de schaduw komt
	constexpr float LichtContrast = 0.65f;     // lager dan 1 tempert felle plekken: de lucht bij de horizon, witte zeilen, de zon op het water
	constexpr float Gloed = 0.18f;             // waas om felle plekken
	constexpr float HemelDoor = 0.06f;         // deel van het hemellicht dat ook onder dicht blad komt, anders is de schaduw onder bomen bijna zwart
	constexpr float KleurDoor = 1.8f;          // hoeveel licht donker blad en gras doorgeven aan wat ernaast staat (1 is gewoon, 4 het meest)
	constexpr float SchaduwContrast = 0.45f;   // lager dan 1 haalt donkere plekken op, zoals je oog dat ook doet
}

void AVletPawn::BeginDag()
{
	FString Naam;
	if (FParse::Value(FCommandLine::Get(), TEXT("-tijd="), Naam))
	{
		for (int32 I = 0; I < UE_ARRAY_COUNT(Dagdelen); I++) if (Naam.ToLower() == Dagdelen[I].Naam) { Dag = I; ProefMap = Dagdelen[I].Naam; }
	}
	ZetDag(Dag);
	// om uit te proberen zonder opnieuw te bouwen
	FParse::Value(FCommandLine::Get(), TEXT("-belichting="), Camera->PostProcessSettings.AutoExposureBias);
	FParse::Value(FCommandLine::Get(), TEXT("-hemeldoor="), Camera->PostProcessSettings.LumenSkylightLeaking);
	FParse::Value(FCommandLine::Get(), TEXT("-kleurdoor="), Camera->PostProcessSettings.LumenDiffuseColorBoost);
	FParse::Value(FCommandLine::Get(), TEXT("-schaduwcontrast="), Camera->PostProcessSettings.LocalExposureShadowContrastScale);
	float Proef = 0.0f;
	if (FParse::Value(FCommandLine::Get(), TEXT("-weerkaatst="), Proef))
		for (TActorIterator<ADirectionalLight> Zon(GetWorld()); Zon; ++Zon) Zon->GetLightComponent()->SetIndirectLightingIntensity(Proef);
}

void AVletPawn::ZetDag(int32 Nr)
{
	Dag = Nr % UE_ARRAY_COUNT(Dagdelen);
	const FDagdeel& D = Dagdelen[Dag];
	const double A = FMath::DegreesToRadians(ZonRichting), H = FMath::DegreesToRadians(D.Hoogte);
	const Punt NaarZon{ FMath::Sin(A) * FMath::Cos(H), FMath::Sin(H), -FMath::Cos(A) * FMath::Cos(H) };
	for (TActorIterator<ADirectionalLight> Zon(GetWorld()); Zon; ++Zon)
	{
		Zon->SetActorRotation((-Richting(NaarZon)).Rotation());
		Zon->GetLightComponent()->SetIntensity(D.Sterkte);
		Zon->GetLightComponent()->SetLightColor(D.Kleur);
		Zon->GetLightComponent()->SetIndirectLightingIntensity(Weerkaatst);
		if (UDirectionalLightComponent* Licht = Cast<UDirectionalLightComponent>(Zon->GetLightComponent())) Licht->SetLightSourceAngle(ZonBreed);
	}
	for (TActorIterator<ASkyLight> Hemel(GetWorld()); Hemel; ++Hemel) Hemel->GetLightComponent()->SetIntensity(D.Hemellicht);
	Camera->PostProcessSettings.AutoExposureBias = D.Belichting;
	Camera->PostProcessSettings.bOverride_LocalExposureShadowContrastScale = true;
	Camera->PostProcessSettings.LocalExposureShadowContrastScale = SchaduwContrast;
	Camera->PostProcessSettings.bOverride_LocalExposureHighlightContrastScale = true;
	Camera->PostProcessSettings.LocalExposureHighlightContrastScale = LichtContrast;
	Camera->PostProcessSettings.bOverride_LumenSkylightLeaking = true;
	Camera->PostProcessSettings.LumenSkylightLeaking = HemelDoor;
	Camera->PostProcessSettings.bOverride_LumenDiffuseColorBoost = true;
	Camera->PostProcessSettings.LumenDiffuseColorBoost = KleurDoor;
	Camera->PostProcessSettings.bOverride_BloomIntensity = true;
	Camera->PostProcessSettings.BloomIntensity = Gloed;
}

void AVletPawn::VolgendDagdeel()
{
	ZetDag(Dag + 1);
	BerichtTekst = Dagdelen[Dag].Tekst;
	BerichtTijd = 2.5;
}
