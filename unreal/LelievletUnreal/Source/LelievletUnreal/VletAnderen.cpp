// De computerboten van een wedstrijd: dezelfde modellen als de eigen vlet, met een naam erboven.
#include "VletPawn.h"

#include "Components/StaticMeshComponent.h"
#include "GameFramework/PlayerController.h"
#include "ProceduralMeshComponent.h"
#include "VletHulp.h"
#include "meterbeeld.h"

namespace
{
	enum EDeel : int32 { Romp, Rijglijn, Giek, Gaffel, Roer, Bakboord, Stuurboord, Bakboord3, Stuurboord3, Mast, Stagen, Aantal };
	const TCHAR* const MODEL[Aantal] = { TEXT("romp"), TEXT("rijglijn"), TEXT("giek"), TEXT("gaffel"), TEXT("roer"), TEXT("mensen_bb"), TEXT("mensen_sb"), TEXT("mens3_bb"), TEXT("mens3_sb"), TEXT("mast"), TEXT("stagen") };
	constexpr double NAAM_HOOG = 6.3;      // m boven het water, net boven de mast
}

void AVletPawn::MaakAnder(const vletspel::AndereBoot& Boot)
{
	FAndereVlet Nieuw;
	Nieuw.Wortel = NewObject<USceneComponent>(this);
	Nieuw.Wortel->SetMobility(EComponentMobility::Movable);
	Nieuw.Wortel->SetupAttachment(Wortel);
	Nieuw.Wortel->SetUsingAbsoluteLocation(true);
	Nieuw.Wortel->SetUsingAbsoluteRotation(true);
	Nieuw.Wortel->RegisterComponent();
	for (const TCHAR* Naam : MODEL)
	{
		UStaticMeshComponent* Deel = MaakModel(Naam);
		Deel->AttachToComponent(Nieuw.Wortel, FAttachmentTransformRules::KeepRelativeTransform);
		Nieuw.Delen.Add(Deel);
	}
	Nieuw.Naam = MaakModel(TEXT("naam_3"), false);
	Nieuw.Naam->AttachToComponent(Nieuw.Wortel, FAttachmentTransformRules::KeepRelativeTransform);
	for (int32 I = 0; I < 4; I++)
	{
		Nieuw.Zeilen.Add(MaakDoek(I / 2, I % 2, Nieuw.Wortel));
		VulDoek(Nieuw.Zeilen[I], Boot.zeil[I / 2], I / 2, I % 2, true);
	}
	Anderen.Add(Nieuw);
}

void AVletPawn::TekenAnderen()
{
	const std::vector<vletspel::AndereBoot>& Boten = Spel->anderen();
	while (Anderen.Num() < static_cast<int32>(Boten.size())) MaakAnder(Boten[Anderen.Num()]);
	for (int32 I = 0; I < Anderen.Num(); I++)
	{
		FAndereVlet& A = Anderen[I];
		const bool bEr = I < static_cast<int32>(Boten.size());
		if (A.Wortel->IsVisible() != bEr) A.Wortel->SetVisibility(bEr, true);
		if (!bEr) continue;
		const vletspel::AndereBoot& B = Boten[I];
		if (A.Vloot != B.vloot)
		{
			A.Vloot = B.vloot;
			VerfBoot(A.Vloot, A.Delen, A.Zeilen, A.Naam);
		}
		A.Wortel->SetWorldTransform(Omzetten(B.boot));
		A.Delen[Giek]->SetRelativeTransform(Omzetten(B.giek));
		A.Delen[Rijglijn]->SetRelativeTransform(Omzetten(B.giek));
		A.Delen[Gaffel]->SetRelativeTransform(Omzetten(B.gaffel));
		A.Delen[Roer]->SetRelativeTransform(Omzetten(B.roer));
		for (const int32 D : { Bakboord, Bakboord3 }) A.Delen[D]->SetVisibility(!B.aan_stuurboord);
		for (const int32 D : { Stuurboord, Stuurboord3 }) A.Delen[D]->SetVisibility(B.aan_stuurboord);
		for (int32 Z = 0; Z < 4; Z++) VulDoek(A.Zeilen[Z], B.zeil[Z / 2], Z / 2, Z % 2, false);
	}
}

/// De namen boven de computerboten, op een scherm van 1080 hoog.
std::vector<vletspel::MeterDing> AVletPawn::NamenBeeld() const
{
	std::vector<vletspel::MeterDing> Lijst;
	const APlayerController* Speler = Cast<APlayerController>(GetController());
	int32 Breed = 0, Hoog = 0;
	if (!Speler || !bGeladen) return Lijst;
	Speler->GetViewportSize(Breed, Hoog);
	if (Hoog < 1) return Lijst;
	const std::vector<vletspel::AndereBoot>& Boten = Spel->anderen();
	for (int32 I = 0; I < static_cast<int32>(Boten.size()); I++)
	{
		FVector2D Op;
		if (!Speler->ProjectWorldLocationToScreen(Plek(Boten[I].boot.plek) + FVector(0.0, 0.0, NAAM_HOOG * 100.0), Op, true)) continue;      // achter de camera
		const std::vector<vletspel::MeterDing> Een = vletspel::naambordje(Boten[I].naam, Boten[I].vloot, Op.X * 1080.0 / Hoog, Op.Y * 1080.0 / Hoog);
		Lijst.insert(Lijst.end(), Een.begin(), Een.end());
	}
	return Lijst;
}
