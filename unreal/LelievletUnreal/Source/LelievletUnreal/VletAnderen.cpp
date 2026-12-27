// De computerboten van een wedstrijd en de boten van andere spelers: dezelfde modellen als de eigen boot, met een naam erboven.
#include "VletPawn.h"

#include "Camera/CameraComponent.h"
#include "Components/StaticMeshComponent.h"
#include "GameFramework/PlayerController.h"
#include "ProceduralMeshComponent.h"
#include "VletHuid.h"
#include "meterbeeld.h"
#include "../../../zeilkern/boten/vloot.h"

namespace
{
	enum EDeel : int32 { Romp, Rijglijn, Giek, Gaffel, Roer, Mast, Stagen, Maten, Aantal = Maten + 6 };      // Maten: de fokkenmaat, de derde en de vierde, elk aan bakboord en aan stuurboord
	const TCHAR* const MODEL[Aantal] = { TEXT("romp"), TEXT("rijglijn"), TEXT("giek"), TEXT("gaffel"), TEXT("roer"), TEXT("mast"), TEXT("stagen"),
		TEXT("mensen_bb"), TEXT("mensen_sb"), TEXT("mens3_bb"), TEXT("mens3_sb"), TEXT("mens4_bb"), TEXT("mens4_sb") };
	constexpr double MAN_VER = 6000.0;      // cm: verder weg zie je hem niet meer bewegen
	constexpr double DOEK_VER = 12000.0;    // cm: verder weg zie je de zeilen niet meer elk beeld bewegen
	constexpr double LOPER_HOOG = 2.1;      // m boven de voeten van wie loopt
}

void AVletPawn::MaakAnder(FAndereVlet& Nieuw, const vletspel::AndereBoot& Boot)
{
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
	for (const TCHAR* Naam : { TEXT("stoot_buiten"), TEXT("stoot_binnen") })
	{
		Nieuw.Stoot.Add(MaakModel(Naam));
		Nieuw.Stoot.Last()->AttachToComponent(Nieuw.Wortel, FAttachmentTransformRules::KeepRelativeTransform);
	}
	Nieuw.Man = NewObject<UProceduralMeshComponent>(this);
	Nieuw.Man->SetMobility(EComponentMobility::Movable);
	Nieuw.Man->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	Nieuw.Man->SetupAttachment(Nieuw.Wortel);
	Nieuw.Man->RegisterComponent();
	for (int32 I = 0; I < 4; I++) Nieuw.Zeilen.Add(MaakDoek(I / 2, I % 2, Nieuw.Wortel));
	MaakSoort(Nieuw, Boot);
}

/// Vlet of schouw: andere modellen en een ander net voor de zeilen.
void AVletPawn::MaakSoort(FAndereVlet& A, const vletspel::AndereBoot& Boot)
{
	A.bSchouw = Boot.schouw;
	A.Vloot = A.Versie = -1;      // opnieuw verven en kleden
	for (int32 I = 0; I < Aantal; I++)
	{
		const bool bGeen = Boot.schouw && I == Stagen;      // die zitten bij een schouw aan de mast vast
		A.Delen[I]->EmptyOverrideMaterials();
		A.Delen[I]->SetStaticMesh(bGeen ? nullptr : LaadModel(Boot.schouw ? FString(TEXT("schouw_")) + MODEL[I] : FString(MODEL[I])));
	}
	ZetFok(A.Zeilen, Boot.schouw);
	for (int32 I = 0; I < 4; I++) VulDoek(A.Zeilen[I], Boot.zeil[I / 2], I / 2, I % 2, Boot.schouw, true);
	A.Man->ClearAllMeshSections();
	if (Boot.man && KleedHuid(A.Man, *Boot.man, Boot.schouw ? TEXT("schouw_stuurman") : TEXT("stuurman"))) TekenHuid(A.Man, *Boot.man, true);
}

void AVletPawn::TekenAnderen()
{
	const std::vector<vletspel::AndereBoot>& Boten = Spel->anderen();
	for (int32 I = Anderen.Num(); I < static_cast<int32>(Boten.size()); I++) MaakAnder(Anderen.AddDefaulted_GetRef(), Boten[I]);
	for (int32 I = 0; I < Anderen.Num(); I++) TekenAnder(Anderen[I], I < static_cast<int32>(Boten.size()) ? &Boten[I] : nullptr);
}

/// Leeg: hij is er nu niet.
void AVletPawn::TekenAnder(FAndereVlet& A, const vletspel::AndereBoot* Boot)
{
	const bool bEr = Boot != nullptr;
	if (A.Wortel->IsVisible() != bEr)
	{
		A.Wortel->SetVisibility(bEr, true);
		A.bKaal = false;      // nu is alles weer te zien
	}
	if (!bEr) return;
	const vletspel::AndereBoot& B = *Boot;
	const bool bAndereSoort = A.bSchouw != B.schouw;
	if (bAndereSoort) MaakSoort(A, B);
	const bool bOpnieuw = A.Vloot != B.vloot;
	if (bOpnieuw)
	{
		A.Vloot = B.vloot;
		VerfBoot(A.Vloot, A.Delen, A.Zeilen, A.Naam);
	}
	TekenUiterlijk(A, B, bOpnieuw);
	A.Wortel->SetWorldTransform(Omzetten(B.boot));
	TekenLijnen(A.Sleeplijn, B.sleeplijn, A.Wortel);
	A.Man->SetVisibility(B.bemand);
	const bool bWasKaal = A.bKaal;
	A.bKaal = B.kaal;
	if (B.kaal != bWasKaal)
	{
		for (int32 I = Rijglijn; I < Maten; I++) A.Delen[I]->SetVisibility(!B.kaal);
		for (UProceduralMeshComponent* Zeil : A.Zeilen) Zeil->SetVisibility(!B.kaal);
	}
	for (int32 M = 0; M < Aantal - Maten; M++) A.Delen[Maten + M]->SetVisibility(!B.kaal && B.scouts >= M / 2 + 2 && B.aan_stuurboord == (M % 2 == 1));
	if (B.kaal) return;
	A.Delen[Giek]->SetRelativeTransform(Omzetten(B.giek));
	A.Delen[Rijglijn]->SetRelativeTransform(Omzetten(B.rijglijn));
	A.Delen[Gaffel]->SetRelativeTransform(Omzetten(B.gaffel));
	A.Delen[Roer]->SetRelativeTransform(Omzetten(B.roer));
	A.Delen[Mast]->SetRelativeTransform(Omzetten(B.mast));
	A.Delen[Stagen]->SetVisibility(B.stagen);
	if (B.bemand && B.man_nieuw && A.Man->GetNumSections() > 0 && FVector::Dist(Camera->GetComponentLocation(), A.Wortel->GetComponentLocation()) < MAN_VER) TekenHuid(A.Man, *B.man, false);
	if (B.stil && !bOpnieuw && !bWasKaal && !DoekBeweegt(A.Zeilen[0]) && !DoekBeweegt(A.Zeilen[2])) return;      // hij ligt afgemeerd: zijn zeilen blijven zoals ze zijn
	const bool bVer = FVector::Dist(Camera->GetComponentLocation(), A.Wortel->GetComponentLocation()) > DOEK_VER;
	if (bVer && !bOpnieuw && (GFrameCounter + B.vloot) % 8 != 0) return;      // de boten om de beurt, dat scheelt rekenwerk
	for (int32 Z = 0; Z < 4; Z++) VulDoek(A.Zeilen[Z], B.zeil[Z / 2], Z / 2, Z % 2, B.schouw, false, bVer);
}

/// De namen boven de andere boten en boven wie er loopt, op een scherm van 1080 hoog.
std::vector<vletspel::MeterDing> AVletPawn::NamenBeeld() const
{
	std::vector<vletspel::MeterDing> Lijst;
	const APlayerController* Speler = Cast<APlayerController>(GetController());
	int32 Breed = 0, Hoog = 0;
	if (!Speler || !bGeladen) return Lijst;
	Speler->GetViewportSize(Breed, Hoog);
	if (Hoog < 1) return Lijst;
	const auto Bord = [&](const std::string& Naam, int32 BootVan, const Punt& Waar, double Boven)
	{
		FVector2D Op;
		if (Naam.empty() || !Speler->ProjectWorldLocationToScreen(Plek(Waar) + FVector(0.0, 0.0, Boven * 100.0), Op, true)) return;      // achter de camera
		const std::vector<vletspel::MeterDing> Een = vletspel::naambordje(Naam, Vloot()[BootVan].scherm, Op.X * 1080.0 / Hoog, Op.Y * 1080.0 / Hoog);
		Lijst.insert(Lijst.end(), Een.begin(), Een.end());
	};
	for (const vletspel::AndereBoot& B : Spel->anderen()) Bord(B.naam, B.vloot, Spel->naam_plek(B), 0.0);
	for (const auto* Lopers : { &Spel->andere_lopers(), &Spel->klussers() })
		for (const vletspel::AndereLoper& L : *Lopers) Bord(L.naam, L.vloot, L.plek, LOPER_HOOG);
	return Lijst;
}
