// De straatlantaarns langs het water geven in de schemering en in het donker echt licht. Er staan er honderden; alleen die het dichtst bij de camera zijn, krijgen een lamp.
#include "VletPawn.h"

#include "Camera/CameraComponent.h"
#include "Components/InstancedStaticMeshComponent.h"
#include "Components/SpotLightComponent.h"
#include "Engine/StaticMesh.h"
#include "EngineUtils.h"
#include "VletHulp.h"

namespace
{
	const FVector KOP(70.0, 0.0, 560.0);                    // cm vanaf de voet, in de assen van het model (gereedschap/grond/straat_vormen.py, lantaarn)
	const FName MODEL(TEXT("straat_lantaarn"));
	const FLinearColor WARM(1.0f, 0.80f, 0.56f);
	constexpr int32 AANTAL[3] = { 6, 12, 20 };         // per kwaliteit: laag, midden, hoog
	constexpr float STERK = 70.0f;                     // candela bij de belichting van overdag, zoals in VletSluisLicht.cpp
	constexpr float BEREIK = 1600.0f;                  // cm
	constexpr double VER = 18000.0;                    // cm van de camera
	constexpr double BLIJF = 0.8;                      // wie al brandt, telt als zoveel dichterbij: dan springt het licht niet heen en weer
	constexpr float VLOEI = 1.2f;                      // s om aan of uit te gaan
	constexpr double KIJK = 0.5;                       // s
}

void AVletPawn::MaakLantaarns()
{
	for (TActorIterator<AActor> A(GetWorld()); A; ++A)
	{
		TInlineComponentArray<UInstancedStaticMeshComponent*> Groepen(*A);
		for (const UInstancedStaticMeshComponent* G : Groepen)
		{
			if (!G->GetStaticMesh() || G->GetStaticMesh()->GetFName() != MODEL) continue;
			for (int32 I = 0; I < G->GetInstanceCount(); I++)
			{
				FTransform T;
				if (G->GetInstanceTransform(I, T, true)) Lantaarns.Koppen.Add(T.TransformPosition(KOP));
			}
		}
	}
	UE_LOG(LogVlet, Display, TEXT("%d lantaarns kunnen branden"), Lantaarns.Koppen.Num());
}

/// Geeft de lampen aan de lantaarns die nu het dichtst bij staan. Een lamp verhuist pas als hij uit is.
void AVletPawn::KiesLantaarns()
{
	FVletLantaarns& L = Lantaarns;
	const FVector Oog = Camera->GetComponentLocation();
	TArray<TPair<double, int32>> Dichtbij;
	for (int32 I = 0; I < L.Koppen.Num(); I++)
	{
		const double D = FVector::Dist(Oog, L.Koppen[I]) * (L.Bij.Contains(I) ? BLIJF : 1.0);
		if (D < VER) Dichtbij.Emplace(D, I);
	}
	Dichtbij.Sort([](const TPair<double, int32>& P, const TPair<double, int32>& Q) { return P.Key < Q.Key; });
	Dichtbij.SetNum(FMath::Min(Dichtbij.Num(), AANTAL[FMath::Clamp(BeeldNr, 0, 2)]));
	TSet<int32> Wil;
	for (const TPair<double, int32>& P : Dichtbij) Wil.Add(P.Value);
	for (int32 I = 0; I < L.Bij.Num(); I++)
	{
		if (!Wil.Contains(L.Bij[I]) && L.Fel[I] <= 0.0f) L.Bij[I] = INDEX_NONE;
	}
	for (const TPair<double, int32>& P : Dichtbij)
	{
		if (L.Bij.Contains(P.Value)) continue;
		int32 Vrij = L.Bij.Find(INDEX_NONE);
		if (Vrij == INDEX_NONE && L.Lampen.Num() < AANTAL[2])
		{
			USpotLightComponent* Lamp = NewObject<USpotLightComponent>(this);
			Lamp->SetMobility(EComponentMobility::Movable);
			Lamp->SetupAttachment(Wortel);
			Lamp->SetUsingAbsoluteLocation(true);
			Lamp->SetUsingAbsoluteRotation(true);
			Lamp->SetUsingAbsoluteScale(true);      // zie MaakAnder
			Lamp->SetIntensityUnits(ELightUnits::Candelas);
			Lamp->SetAttenuationRadius(BEREIK);
			Lamp->SetInnerConeAngle(35.0f);
			Lamp->SetOuterConeAngle(76.0f);
			Lamp->SetLightColor(WARM);
			Lamp->SetCastShadows(false);
			Lamp->RegisterComponent();
			Lamp->SetWorldRotation(FRotator(-90.0, 0.0, 0.0));
			Vrij = L.Lampen.Add(Lamp);
			L.Bij.Add(INDEX_NONE);
			L.Fel.Add(0.0f);
			L.Doof.Add(false);
		}
		if (Vrij == INDEX_NONE) break;      // de volgende keer is er een uit
		L.Bij[Vrij] = P.Value;
		L.Lampen[Vrij]->SetWorldLocation(L.Koppen[P.Value]);
	}
	// wie niet meer bij de dichtstbijzijnde hoort, dooft
	for (int32 I = 0; I < L.Bij.Num(); I++) L.Doof[I] = !Wil.Contains(L.Bij[I]);
}

void AVletPawn::TekenLantaarns(float DeltaSeconds)
{
	FVletLantaarns& L = Lantaarns;
	const bool bAan = Dag >= 2 && L.Koppen.Num() > 0;
	if (!bAan && L.Lampen.Num() == 0) return;
	L.Wacht -= DeltaSeconds;
	if (bAan && L.Wacht <= 0.0)
	{
		L.Wacht = KIJK;
		KiesLantaarns();
	}
	// in elk dagdeel even fel in beeld: de belichting van de camera gaat 's avonds omhoog
	const float Licht = STERK * FMath::Pow(2.0f, -Camera->PostProcessSettings.AutoExposureBias);
	for (int32 I = 0; I < L.Lampen.Num(); I++)
	{
		const bool bBrandt = bAan && L.Bij[I] != INDEX_NONE && !L.Doof[I];
		L.Fel[I] = FMath::Clamp(L.Fel[I] + (bBrandt ? 1.0f : -1.0f) * DeltaSeconds / VLOEI, 0.0f, 1.0f);
		if (L.Lampen[I]->GetVisibleFlag() != (L.Fel[I] > 0.0f)) L.Lampen[I]->SetVisibility(L.Fel[I] > 0.0f);
		if (L.Fel[I] > 0.0f) L.Lampen[I]->SetIntensity(Licht * L.Fel[I]);
	}
}
