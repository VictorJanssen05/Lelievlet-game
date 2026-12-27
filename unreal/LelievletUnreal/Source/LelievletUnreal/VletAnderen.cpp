// De computerboten van een wedstrijd: dezelfde modellen als de eigen vlet, met een naam erboven.
#include "VletPawn.h"

#include "Camera/CameraComponent.h"
#include "Components/StaticMeshComponent.h"
#include "Components/TextRenderComponent.h"
#include "ProceduralMeshComponent.h"
#include "VletHulp.h"

namespace
{
	enum EDeel : int32 { Romp, Rijglijn, Giek, Gaffel, Roer, Bakboord, Stuurboord, Aantal };
	const TCHAR* const MODEL[Aantal] = { TEXT("romp"), TEXT("rijglijn"), TEXT("giek"), TEXT("gaffel"), TEXT("roer"), TEXT("mensen_bb"), TEXT("mensen_sb") };
	const FColor KLEUR[] = { FColor(216, 73, 58), FColor(61, 127, 214), FColor(240, 138, 44), FColor(237, 226, 204) };      // als BOOT_KLEUR in race_beeld.cpp
	constexpr double NAAM_HOOG = 7.4;      // m boven het water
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
	for (int32 I = 0; I < 4; I++)
	{
		Nieuw.Zeilen.Add(MaakDoek(I / 2, I % 2, Nieuw.Wortel));
		VulDoek(Nieuw.Zeilen[I], Boot.zeil[I / 2], I / 2, I % 2, true);
	}
	Nieuw.Naam = NewObject<UTextRenderComponent>(this);
	Nieuw.Naam->SetMobility(EComponentMobility::Movable);
	Nieuw.Naam->SetupAttachment(Nieuw.Wortel);
	Nieuw.Naam->SetUsingAbsoluteRotation(true);
	Nieuw.Naam->SetUsingAbsoluteLocation(true);
	Nieuw.Naam->SetHorizontalAlignment(EHTA_Center);
	Nieuw.Naam->SetCastShadow(false);
	Nieuw.Naam->SetText(FText::FromString(UTF8_TO_TCHAR(Boot.naam.c_str())));
	Nieuw.Naam->SetTextRenderColor(KLEUR[Anderen.Num() % 4]);
	Nieuw.Naam->RegisterComponent();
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
		A.Wortel->SetWorldTransform(Omzetten(B.boot));
		A.Delen[Giek]->SetRelativeTransform(Omzetten(B.giek));
		A.Delen[Rijglijn]->SetRelativeTransform(Omzetten(B.giek));
		A.Delen[Gaffel]->SetRelativeTransform(Omzetten(B.gaffel));
		A.Delen[Roer]->SetRelativeTransform(Omzetten(B.roer));
		A.Delen[Bakboord]->SetVisibility(!B.aan_stuurboord);
		A.Delen[Stuurboord]->SetVisibility(B.aan_stuurboord);
		for (int32 Z = 0; Z < 4; Z++) VulDoek(A.Zeilen[Z], B.zeil[Z / 2], Z / 2, Z % 2, false);
		// de naam kijkt naar de camera en blijft van ver leesbaar
		const FVector Boven = Plek(B.boot.plek) + FVector(0.0, 0.0, NAAM_HOOG * 100.0), Kijk = Camera->GetComponentLocation() - Boven;
		A.Naam->SetWorldLocationAndRotation(Boven, FRotator(0.0, Kijk.Rotation().Yaw, 0.0));
		A.Naam->SetWorldSize(FMath::Clamp(Kijk.Size() * 0.028, 60.0, 500.0));
	}
}
