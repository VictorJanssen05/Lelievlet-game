// De lichtmasten bij de sluizen: ze branden in de schemering en in het donker. Waar ze staan zegt het spel (VletSpel::sluismasten).
#include "VletPawn.h"

#include "Camera/CameraComponent.h"
#include "Components/PointLightComponent.h"
#include "Materials/MaterialInstanceDynamic.h"
#include "ProceduralMeshComponent.h"
#include "VletHulp.h"

namespace
{
	const FLinearColor WIT(1.0f, 0.86f, 0.66f);
	constexpr float STERK = 22.0f, FEL = 6.0f;               // candela, en hoe fel het vlak zelf is; allebei bij de belichting van overdag
	constexpr float BEREIK = 1500.0f;                        // cm
	constexpr double HALF_LANG = 22.0, HALF_BREED = 8.0;     // cm van het lichtgevende vlak (gereedschap/sluis/kade.py)
}

/// Lampen worden pas gemaakt als ze voor het eerst nodig zijn, en daarna verplaatst naar de sluis waar je bij bent.
void AVletPawn::TekenSluisLicht()
{
	const std::vector<vletspel::SluisMast> Masten = Dag >= 2 ? Spel->sluismasten() : std::vector<vletspel::SluisMast>();
	const int32 Aantal = static_cast<int32>(Masten.size());
	if (Aantal > 0 && !Sluis.Schijn)
	{
		UMaterialInterface* Stof = LoadObject<UMaterialInterface>(nullptr, TEXT("/Game/Plas/materialen/M_vlam.M_vlam"), nullptr, LOAD_NoWarn | LOAD_Quiet);
		if (Stof) Sluis.Schijn = UMaterialInstanceDynamic::Create(Stof, this);
	}
	while (Sluis.Lampen.Num() < Aantal)
	{
		UPointLightComponent* Lamp = NewObject<UPointLightComponent>(this);
		Lamp->SetMobility(EComponentMobility::Movable);
		Lamp->SetupAttachment(Wortel);
		Lamp->SetUsingAbsoluteLocation(true);
		Lamp->SetIntensityUnits(ELightUnits::Candelas);
		Lamp->SetAttenuationRadius(BEREIK);
		Lamp->SetLightColor(WIT);
		Lamp->SetCastShadows(false);
		Lamp->RegisterComponent();
		Sluis.Lampen.Add(Lamp);

		UProceduralMeshComponent* Kap = NewObject<UProceduralMeshComponent>(this);
		Kap->SetMobility(EComponentMobility::Movable);
		Kap->SetCollisionEnabled(ECollisionEnabled::NoCollision);
		Kap->SetCastShadow(false);
		Kap->SetupAttachment(Wortel);
		Kap->SetUsingAbsoluteLocation(true);
		Kap->SetUsingAbsoluteRotation(true);
		Kap->SetUsingAbsoluteScale(true);
		Kap->RegisterComponent();
		const TArray<FVector> Punten{ FVector(-HALF_LANG, -HALF_BREED, 0.0), FVector(HALF_LANG, -HALF_BREED, 0.0), FVector(HALF_LANG, HALF_BREED, 0.0), FVector(-HALF_LANG, HALF_BREED, 0.0) };
		TArray<FVector> Normalen;
		Normalen.Init(FVector::DownVector, 4);
		Kap->CreateMeshSection(0, Punten, { 0, 1, 2, 0, 2, 3, 0, 2, 1, 0, 3, 2 }, Normalen, TArray<FVector2D>(), TArray<FColor>(), TArray<FProcMeshTangent>(), false);
		if (Sluis.Schijn) Kap->SetMaterial(0, Sluis.Schijn);
		Sluis.Kappen.Add(Kap);
	}
	// in elk dagdeel even fel in beeld: de belichting van de camera gaat 's avonds omhoog
	const float Licht = FMath::Pow(2.0f, -Camera->PostProcessSettings.AutoExposureBias);
	if (Aantal > 0 && Sluis.Schijn) Sluis.Schijn->SetVectorParameterValue(TEXT("Kleur"), WIT * (FEL * Licht));
	for (int32 I = 0; I < Sluis.Lampen.Num(); I++)
	{
		const bool bAan = I < Aantal;
		if (Sluis.Lampen[I]->GetVisibleFlag() != bAan)
		{
			Sluis.Lampen[I]->SetVisibility(bAan);
			Sluis.Kappen[I]->SetVisibility(bAan && Sluis.Schijn != nullptr);
		}
		if (!bAan) continue;
		const FVector Hier = Plek(Masten[I].lamp);
		Sluis.Lampen[I]->SetIntensity(STERK * Licht);
		Sluis.Lampen[I]->SetWorldLocation(Hier - FVector(0.0, 0.0, 12.0));
		Sluis.Kappen[I]->SetWorldLocationAndRotation(Hier - FVector(0.0, 0.0, 0.6), FRotator(0.0, -FMath::RadiansToDegrees(Masten[I].draai), 0.0));
	}
}
