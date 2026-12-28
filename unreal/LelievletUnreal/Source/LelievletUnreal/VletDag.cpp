// Overdag, avondzon, schemering en donker: stand en kleur van de zon of de maan, en de belichting die daarbij hoort.
#include "VletPawn.h"

#include "Camera/CameraComponent.h"
#include "Components/DirectionalLightComponent.h"
#include "Components/SkyAtmosphereComponent.h"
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
		int32 Soort;             // Dag: 0 overdag, 1 avondzon, 2 schemering, 3 donker; vanaf 2 branden de lampen
		double Uur;              // op de klok, half juli: daaruit volgt waar de zon staat (zeilkern/spel/hemel.cpp)
		float Sterkte;           // van de zon of de maan
		FLinearColor Kleur;      // laag bij de horizon kleurt de lucht van Unreal de zon zelf al
		float Hemellicht;
		float Belichting;        // stops
	};
	// Zelfde volgorde als de regel Tijd in VletKeuzes.cpp. De eerste vier staan vast in bewaarde instellingen, nieuwe horen dus achteraan.
	const FDagdeel Dagdelen[] = {
		{ TEXT("overdag"), TEXT("Overdag"), 0, 17.2, 9.0f, FLinearColor::White, 1.6f, -0.45f },
		{ TEXT("avondzon"), TEXT("Avondzon"), 1, 20.55, 9.0f, FLinearColor::White, 1.6f, 0.5f },
		{ TEXT("schemering"), TEXT("Schemering"), 2, 21.48, 6.0f, FLinearColor::White, 1.6f, 2.1f },
		{ TEXT("donker"), TEXT("Donker"), 3, -1.0, 0.12f, FLinearColor(0.61f, 0.76f, 1.0f), 1.6f, 3.2f },
		{ TEXT("zonsopkomst"), TEXT("Zonsopkomst"), 0, 6.35, 8.0f, FLinearColor::White, 1.6f, 1.4f },
		{ TEXT("ochtend"), TEXT("Ochtend"), 0, 8.5, 9.0f, FLinearColor::White, 1.6f, -0.1f },
	};
	const vletspel::ZonStand MAAN{ 23.0, 218.0 };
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
		for (int32 I = 0; I < UE_ARRAY_COUNT(Dagdelen); I++) if (Naam.ToLower() == Dagdelen[I].Naam) { DagKeuze = I; ProefMap = Dagdelen[I].Naam; }
	}
	ZetDag(DagKeuze);
	// om uit te proberen zonder opnieuw te bouwen
	Wolken.bVast = FParse::Value(FCommandLine::Get(), TEXT("-belichting="), Camera->PostProcessSettings.AutoExposureBias);
	FParse::Value(FCommandLine::Get(), TEXT("-hemeldoor="), Camera->PostProcessSettings.LumenSkylightLeaking);
	FParse::Value(FCommandLine::Get(), TEXT("-kleurdoor="), Camera->PostProcessSettings.LumenDiffuseColorBoost);
	FParse::Value(FCommandLine::Get(), TEXT("-schaduwcontrast="), Camera->PostProcessSettings.LocalExposureShadowContrastScale);
	float Proef = 0.0f;
	if (FParse::Value(FCommandLine::Get(), TEXT("-weerkaatst="), Proef))
		for (TActorIterator<ADirectionalLight> Zon(GetWorld()); Zon; ++Zon) Zon->GetLightComponent()->SetIndirectLightingIntensity(Proef);
}

void AVletPawn::ZetDag(int32 Nr)
{
	DagKeuze = Nr % UE_ARRAY_COUNT(Dagdelen);
	const FDagdeel& D = Dagdelen[DagKeuze];
	Dag = D.Soort;
	double Uur = D.Uur;
	FParse::Value(FCommandLine::Get(), TEXT("-uur="), Uur);      // om uit te proberen: elk ander uur, bijvoorbeeld 19.5
	const vletspel::ZonStand Zonnetje = Uur < 0.0 ? MAAN : vletspel::zonstand(Uur);
	const double A = FMath::DegreesToRadians(Zonnetje.kant), H = FMath::DegreesToRadians(Zonnetje.hoogte);
	const Punt NaarZon{ FMath::Sin(A) * FMath::Cos(H), FMath::Sin(H), -FMath::Cos(A) * FMath::Cos(H) };
	vletspel::Wolkkleur Wolk = D.Soort == 3 ? vletspel::Wolkkleur() : vletspel::wolkkleur(Zonnetje.hoogte);
	double Wit = 0.0;      // om te vergelijken: -wolkenwit=0 laat de wolken de kleur van de zon, 1 maakt ze helemaal wit
	if (FParse::Value(FCommandLine::Get(), TEXT("-wolkenwit="), Wit)) Wolk = vletspel::wolkkleur(Zonnetje.hoogte, Wit);
	for (TActorIterator<ADirectionalLight> Zon(GetWorld()); Zon; ++Zon)
	{
		Zon->SetActorRotation((-Richting(NaarZon)).Rotation());
		Zon->GetLightComponent()->SetIntensity(D.Sterkte);
		Zon->GetLightComponent()->SetLightColor(D.Kleur);
		Zon->GetLightComponent()->SetIndirectLightingIntensity(Weerkaatst);
		if (UDirectionalLightComponent* Licht = Cast<UDirectionalLightComponent>(Zon->GetLightComponent()))
		{
			Licht->SetLightSourceAngle(ZonBreed);
			Licht->CloudScatteredLuminanceScale = FLinearColor(static_cast<float>(Wolk.r), static_cast<float>(Wolk.g), static_cast<float>(Wolk.b));
			Licht->MarkRenderStateDirty();
		}
	}
	double Warm = 1.0;      // om te vergelijken: -luchtwarm=0 laat de avondlucht zoals Unreal hem maakt
	FParse::Value(FCommandLine::Get(), TEXT("-luchtwarm="), Warm);
	const vletspel::Wolkkleur Lucht = D.Soort == 3 ? vletspel::Wolkkleur() : vletspel::luchtkleur(Zonnetje.hoogte, Warm);
	for (TActorIterator<ASkyAtmosphere> Boven(GetWorld()); Boven; ++Boven)
		if (USkyAtmosphereComponent* Deel = Boven->FindComponentByClass<USkyAtmosphereComponent>())
			Deel->SetSkyLuminanceFactor(FLinearColor(static_cast<float>(Lucht.r), static_cast<float>(Lucht.g), static_cast<float>(Lucht.b)));
	for (TActorIterator<ASkyLight> Hemel(GetWorld()); Hemel; ++Hemel) Hemel->GetLightComponent()->SetIntensity(D.Hemellicht);
	Camera->PostProcessSettings.AutoExposureBias = D.Belichting + Wolken.Dek.stops;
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
	ZetDag(DagKeuze + 1);
	BerichtTekst = Dagdelen[DagKeuze].Tekst;
	BerichtTijd = 2.5;
}
