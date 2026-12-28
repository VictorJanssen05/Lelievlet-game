// De sluizen van de vaarroute: deuren, schuiven, lampen en kolkmuren neerzetten waar het spel zegt dat ze staan, met natte muren tot aan het water.
#include "VletPawn.h"

#include "Components/StaticMeshComponent.h"
#include "Materials/MaterialInstanceDynamic.h"
#include "VletHulp.h"

namespace
{
	constexpr int32 PER_KANT = 12;            // twee deuren, twee schuiven, twee groene en twee rode lampen, twee duwstangen, twee cilinders
	constexpr double SCHUIF_OP = 0.60;        // m dat een schuif omhoog gaat (gereedschap/sluis/deuren.py)
	constexpr double LAMP = 0.19;             // m: rood zit zoveel boven het midden van het sein, groen eronder (gereedschap/sluis/kade.py)
}

/// De stenen en het hout van dit model krijgen het peil van water Nr (TekenSluis).
void AVletPawn::NatteStof(UStaticMeshComponent* Deel, int32 Nr)
{
	for (int32 I = 0; I < Deel->GetNumMaterials(); I++)
	{
		const UMaterialInterface* Eerst = Deel->GetMaterial(I);
		if (!Eerst || !Eerst->GetName().StartsWith(TEXT("M_sluis"))) continue;      // de namen uit plas/sluis.py
		if (UMaterialInstanceDynamic* Stof = Deel->CreateDynamicMaterialInstance(I))
		{
			Sluis.Stof.Add(Stof);
			Sluis.StofNr.Add(Nr);
		}
	}
}

/// Per kant van een sluis de delen van PER_KANT, in die volgorde. De kolkmuren hangen niet aan een kant en staan alleen in Sluis.Stof.
void AVletPawn::MaakSluis()
{
	const auto Los = [this](const FString& Naam, bool bSchaduw)
	{
		UStaticMeshComponent* Deel = MaakModel(*Naam, bSchaduw);
		Deel->SetUsingAbsoluteLocation(true);
		Deel->SetUsingAbsoluteRotation(true);
		Deel->SetUsingAbsoluteScale(true);
		Deel->UpdateComponentToWorld();      // anders blijft een model dat op nul hoort te staan (de kolk) hangen waar de boot begon
		return Deel;
	};
	const std::vector<vletspel::SluisKant>& Kanten = Spel->sluisdeuren();
	Sluis.Peil.Init(FLinearColor(-99.0f, 0.0f, 0.0f, 0.0f), static_cast<int32>(Kanten.size() * 3 / 2));
	for (int32 Nr = 0; Nr < static_cast<int32>(Kanten.size()); Nr++)
	{
		const vletspel::SluisKant& K = Kanten[Nr];
		for (int32 I = 0; I < PER_KANT; I++)
		{
			if (I >= 8)
			{
				const bool bEr = I < 10 ? K.stangen : K.cilinders;
				Sluis.Delen.Add(Los(I < 10 ? TEXT("sluis_stang") : TEXT("sluis_cilinder"), bEr));
				Sluis.Delen.Last()->SetVisibility(bEr);
				continue;
			}
			const TCHAR* Soort = I < 2 ? TEXT("deur") : I < 4 ? TEXT("schuif") : I < 6 ? TEXT("lamp_groen") : TEXT("lamp_rood");
			UStaticMeshComponent* Deel = Los(I < 4 ? FString::Printf(TEXT("sluis_%s_%d"), Soort, K.sluis) : FString::Printf(TEXT("sluis_%s"), Soort), I < 4);
			if (I < 4) NatteStof(Deel, Nr);
			else Deel->SetWorldLocation(Plek(K.lamp[I % 2]) + FVector(0.0, 0.0, (I < 6 ? -LAMP : LAMP) * 100.0));
			Sluis.Delen.Add(Deel);
		}
		if (Nr % 2) continue;
		UStaticMeshComponent* Kolk = Los(FString::Printf(TEXT("sluis_kolk_%d"), K.sluis), true);      // dit model staat al op zijn plek in het vaargebied
		Kolk->SetWorldLocationAndRotation(FVector::ZeroVector, FRotator::ZeroRotator);
		NatteStof(Kolk, static_cast<int32>(Kanten.size()) + Nr / 2);
	}
}

void AVletPawn::TekenSluis()
{
	if (Sluis.Delen.IsEmpty()) return;
	const std::vector<vletspel::SluisKant>& Kanten = Spel->sluisdeuren();
	const int32 Aantal = static_cast<int32>(Kanten.size());
	TArray<FLinearColor> Peil = Sluis.Peil;      // (kolk, water 1, water 2, tot hier is de muur nat), zie plas/sluis.py
	for (int32 Nr = 0; Nr < Aantal; Nr++)
	{
		const vletspel::SluisKant& K = Kanten[Nr];
		for (int32 I = 0; I < 2; I++)
		{
			const FRotator Draai(0.0, -FMath::RadiansToDegrees(K.draai[I]), 0.0);
			const FVector Schaal(1.0, K.spiegel[I] ? -1.0 : 1.0, 1.0), Hier = Plek(K.scharnier[I]);
			Sluis.Delen[Nr * PER_KANT + I]->SetWorldTransform(FTransform(Draai, Hier, Schaal));
			Sluis.Delen[Nr * PER_KANT + 2 + I]->SetWorldTransform(FTransform(Draai, Hier + FVector(0.0, 0.0, K.schuif * SCHUIF_OP * 100.0), Schaal));
			Sluis.Delen[Nr * PER_KANT + 4 + I]->SetVisibility(K.groen || K.klaar);
			Sluis.Delen[Nr * PER_KANT + 6 + I]->SetVisibility(!K.groen);
			const FRotator Duw(0.0, -FMath::RadiansToDegrees(K.stang_draai[I]), 0.0);
			if (K.stangen) Sluis.Delen[Nr * PER_KANT + 8 + I]->SetWorldLocationAndRotation(Plek(K.stang[I]), Duw);
			if (K.cilinders) Sluis.Delen[Nr * PER_KANT + 10 + I]->SetWorldLocationAndRotation(Plek(K.cilinder[I]), Duw);
		}
		Peil[Nr] = FLinearColor(K.kolk, K.hoog, K.laag, K.nat);
		if (Nr % 2 == 0) Peil[Aantal + Nr / 2] = FLinearColor(K.kolk, K.buiten, Kanten[Nr + 1].buiten, FMath::Max(K.nat, Kanten[Nr + 1].nat));
	}
	for (int32 I = 0; I < Sluis.Stof.Num(); I++)
	{
		const int32 Nr = Sluis.StofNr[I];
		if (!Peil[Nr].Equals(Sluis.Peil[Nr], 0.002f)) Sluis.Stof[I]->SetVectorParameterValue(TEXT("Peil"), Peil[Nr]);
	}
	for (int32 Nr = 0; Nr < Peil.Num(); Nr++) if (!Peil[Nr].Equals(Sluis.Peil[Nr], 0.002f)) Sluis.Peil[Nr] = Peil[Nr];
}
