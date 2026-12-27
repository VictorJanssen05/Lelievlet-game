// Licht achter de ramen van het sluishuis en het bedieningshuisje, in de schemering en in het donker. Welke ramen zegt het spel (VletSpel::sluisramen).
#include "VletPawn.h"

#include "Camera/CameraComponent.h"
#include "Components/PointLightComponent.h"
#include "Materials/MaterialInstanceDynamic.h"
#include "ProceduralMeshComponent.h"
#include "VletHulp.h"

namespace
{
	const FLinearColor WARM(1.0f, 0.62f, 0.28f);
	constexpr int32 STROKEN = 6;                             // onder in het raam is het donkerder dan boven, waar de lamp hangt
	constexpr float FEL = 0.9f, ONDER = 0.35f;               // hoe fel een raam bovenin is, en welk deel daarvan onderin; bij de belichting van overdag
	constexpr float STERK = 5.0f, BEREIK = 700.0f;           // candela, en cm
	constexpr double LAMP_VOOR = 60.0;                       // cm voor het eerste raam, dat is de erker
}

/// De ramen zijn een vlak net voor het glas, in stroken die naar boven feller worden. Ze staan vast, dus ze worden een keer gemaakt.
void AVletPawn::TekenSluisRamen()
{
	const std::vector<vletspel::SluisRaam> Lijst = Dag >= 2 ? Spel->sluisramen() : std::vector<vletspel::SluisRaam>();
	const bool bAan = !Lijst.empty();
	if (bAan && !Sluis.Ramen)
	{
		UMaterialInterface* Stof = LoadObject<UMaterialInterface>(nullptr, TEXT("/Game/Plas/materialen/M_vlam.M_vlam"), nullptr, LOAD_NoWarn | LOAD_Quiet);
		if (!Stof) return;
		const FVector Begin = Plek(Lijst[0].hoek[0]);
		Sluis.Ramen = NewObject<UProceduralMeshComponent>(this);
		Sluis.Ramen->SetMobility(EComponentMobility::Movable);
		Sluis.Ramen->SetCollisionEnabled(ECollisionEnabled::NoCollision);
		Sluis.Ramen->SetCastShadow(false);
		Sluis.Ramen->SetupAttachment(Wortel);
		Sluis.Ramen->SetUsingAbsoluteLocation(true);
		Sluis.Ramen->SetUsingAbsoluteRotation(true);
		Sluis.Ramen->SetUsingAbsoluteScale(true);
		Sluis.Ramen->RegisterComponent();
		Sluis.Ramen->SetWorldLocationAndRotation(Begin, FRotator::ZeroRotator);
		for (int32 S = 0; S < STROKEN; S++)
		{
			TArray<FVector> Punten, Normalen;
			TArray<int32> Hoeken;
			for (const vletspel::SluisRaam& R : Lijst)
			{
				const FVector A = Plek(R.hoek[0]) - Begin, B = Plek(R.hoek[1]) - Begin, C = Plek(R.hoek[2]) - Begin, D = Plek(R.hoek[3]) - Begin;
				const double Van = static_cast<double>(S) / STROKEN, Tot = static_cast<double>(S + 1) / STROKEN;
				const int32 N = Punten.Num();
				Punten.Append({ FMath::Lerp(A, D, Van), FMath::Lerp(B, C, Van), FMath::Lerp(B, C, Tot), FMath::Lerp(A, D, Tot) });
				const FVector Uit = FVector::CrossProduct(B - A, D - A).GetSafeNormal();
				for (int32 I = 0; I < 4; I++) Normalen.Add(Uit);
				for (const int32 I : { 0, 1, 2, 0, 2, 3, 0, 2, 1, 0, 3, 2 }) Hoeken.Add(N + I);
			}
			Sluis.Ramen->CreateMeshSection(S, Punten, Hoeken, Normalen, TArray<FVector2D>(), TArray<FColor>(), TArray<FProcMeshTangent>(), false);
			UMaterialInstanceDynamic* Strook = UMaterialInstanceDynamic::Create(Stof, this);
			Sluis.Ramen->SetMaterial(S, Strook);
			Sluis.RaamStof.Add(Strook);
		}
		Sluis.RaamLamp = NewObject<UPointLightComponent>(this);
		Sluis.RaamLamp->SetMobility(EComponentMobility::Movable);
		Sluis.RaamLamp->SetupAttachment(Wortel);
		Sluis.RaamLamp->SetUsingAbsoluteLocation(true);
		Sluis.RaamLamp->SetIntensityUnits(ELightUnits::Candelas);
		Sluis.RaamLamp->SetAttenuationRadius(BEREIK);
		Sluis.RaamLamp->SetLightColor(WARM);
		Sluis.RaamLamp->SetCastShadows(false);
		Sluis.RaamLamp->RegisterComponent();
		const vletspel::SluisRaam& Zij = Lijst[1];      // de zijkant van de erker wijst van het huis naar de kolk
		const FVector Weg = (Plek(Zij.hoek[0]) - Plek(Zij.hoek[1])).GetSafeNormal();
		Sluis.RaamLamp->SetWorldLocation((Begin + Plek(Lijst[0].hoek[2])) * 0.5 + Weg * LAMP_VOOR);
	}
	if (!Sluis.Ramen) return;
	if (Sluis.Ramen->GetVisibleFlag() != bAan)
	{
		Sluis.Ramen->SetVisibility(bAan);
		Sluis.RaamLamp->SetVisibility(bAan);
	}
	if (!bAan) return;
	const float Licht = FMath::Pow(2.0f, -Camera->PostProcessSettings.AutoExposureBias);      // in elk dagdeel even fel in beeld, zoals de lichtmasten
	for (int32 S = 0; S < Sluis.RaamStof.Num(); S++)
		Sluis.RaamStof[S]->SetVectorParameterValue(TEXT("Kleur"), WARM * (FEL * Licht * FMath::Lerp(ONDER, 1.0f, (S + 0.5f) / STROKEN)));
	Sluis.RaamLamp->SetIntensity(STERK * Licht);
}
