// De computerboten van een wedstrijd en de boten van andere spelers: dezelfde modellen als de eigen boot, met een naam erboven.
#include "VletPawn.h"

#include "Camera/CameraComponent.h"
#include "Components/StaticMeshComponent.h"
#include "GameFramework/PlayerController.h"
#include "ProceduralMeshComponent.h"
#include "VletHulp.h"
#include "meterbeeld.h"
#include "roepen.h"
#include "wolken.h"
#include "../../../zeilkern/boten/vloot.h"

namespace
{
	enum EDeel : int32 { Romp, Rijglijn, Giek, Gaffel, Roer, Mast, Stagen, Riem, Puts, RoeiBb, RoeiSb, DolBb, DolSb, Aantal };
	const TCHAR* const MODEL[Aantal] = { TEXT("romp"), TEXT("rijglijn"), TEXT("giek"), TEXT("gaffel"), TEXT("roer"), TEXT("mast"), TEXT("stagen"), TEXT("riem"), TEXT("puts"), TEXT("riem"), TEXT("riem"), TEXT("dol"), TEXT("dol") };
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
	Nieuw.Wortel->SetUsingAbsoluteScale(true);      // pas met alle drie slaat Unreal deze boot over als de eigen boot schuift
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
	for (int32 I = 0; I < 4; I++) Nieuw.Zeilen.Add(MaakDoek(I / 2, I % 2, Nieuw.Wortel));
	MaakSoort(Nieuw, Boot);
}

/// Vlet of schouw: andere modellen en een ander net voor de zeilen.
void AVletPawn::MaakSoort(FAndereVlet& A, const vletspel::AndereBoot& Boot)
{
	A.bSchouw = Boot.schouw;
	A.Vloot = -1;      // opnieuw verven
	for (int32 I = 0; I < Aantal; I++)
	{
		const bool bGeen = Boot.schouw && (I == Stagen || I >= RoeiBb);      // stagen zitten bij een schouw aan de mast vast, en geroeid wordt er alleen in de vlet
		A.Delen[I]->EmptyOverrideMaterials();
		A.Delen[I]->SetStaticMesh(bGeen ? nullptr : LaadModel(Boot.schouw && I != Puts ? FString(TEXT("schouw_")) + MODEL[I] : FString(MODEL[I])));
	}
	A.Delen[Puts]->SetRelativeTransform(Omzetten(vletspel::puts_rust(Boot.schouw)));
	ZetFok(A.Zeilen, Boot.schouw);
	for (int32 I = 0; I < 4; I++) VulDoek(A.Zeilen[I], Boot.zeil[I / 2], I / 2, I % 2, Boot.schouw, true);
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
	const bool bEr = Boot != nullptr, bNet = A.Wortel->IsVisible() != bEr;
	if (bNet)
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
	const FVector Oog = Camera->GetComponentLocation();
	const FTransform Was = A.Wortel->GetComponentTransform();
	if (bOpnieuw || A.Wortel->GetComponentLocation().IsZero()) A.Wortel->SetWorldTransform(Omzetten(B.boot));
	else ZetAlsTeZien(A.Wortel, Omzetten(B.boot), Oog);
	// aan de steiger liggen er tien: daar verandert alleen wat de deining doet, dus de rest is om de beurt aan de beurt
	const bool bRust = B.stil && !bNet && !bOpnieuw && !bAndereSoort && (GFrameCounter + B.vloot) % 8 != 0;
	if (!bRust || !Was.Equals(A.Wortel->GetComponentTransform(), UE_SMALL_NUMBER)) TekenLijnen(A.Sleeplijn, B.sleeplijn, A.Wortel);
	if (bRust) return;
	TekenBemanning(A.Mensen, B.mensen ? &B.mensen->wie : nullptr, A.Wortel, false);
	const bool bWasKaal = A.bKaal;
	A.bKaal = B.kaal;
	if (B.kaal != bWasKaal)
	{
		for (int32 I = Rijglijn; I < Aantal; I++) A.Delen[I]->SetVisibility(!B.kaal);
		for (UProceduralMeshComponent* Zeil : A.Zeilen) Zeil->SetVisibility(!B.kaal);
	}
	if (!B.kaal) A.Delen[Rijglijn]->SetVisibility(true);
	TekenRif(A.Rif, B.kaal ? nullptr : B.rol.get(), A.Delen[Giek], A.Delen[Rijglijn], A.Zeilen[0]);
	vletspel::Houding Pak = B.fokpak;
	Pak.zichtbaar &= !B.kaal;
	TekenFokpak(A.Fokpak, Pak, B.schouw, A.Wortel, A.Zeilen[2]);
	if (B.kaal) return;
	const double Afstand = FVector::Dist(Oog, A.Wortel->GetComponentLocation());
	const bool bVer = Afstand > DOEK_VER, bBeurt = !bVer || bOpnieuw || bWasKaal || (GFrameCounter + B.vloot) % 8 == 0;      // in de verte de boten om de beurt, dat scheelt rekenwerk
	if (!bBeurt) return;
	A.Delen[Giek]->SetRelativeTransform(Omzetten(B.giek));
	A.Delen[Rijglijn]->SetRelativeTransform(Omzetten(B.rijglijn));
	A.Delen[Gaffel]->SetRelativeTransform(Omzetten(B.gaffel));
	A.Delen[Roer]->SetRelativeTransform(Omzetten(B.roer));
	A.Delen[Mast]->SetRelativeTransform(Omzetten(B.mast));
	A.Delen[Stagen]->SetVisibility(B.stagen);
	A.Delen[Riem]->SetRelativeTransform(Omzetten(B.riem));
	for (int32 K = 0; K < 2; K++)
	{
		A.Delen[RoeiBb + K]->SetRelativeTransform(Omzetten(B.roeiriem[K]));
		A.Delen[DolBb + K]->SetRelativeTransform(Omzetten(B.dol[K]));
		A.Delen[DolBb + K]->SetVisibility(B.roeier != nullptr);
	}
	for (int32 Nr : { 0, 2 }) SchaduwDichtbij(A.Zeilen[Nr], Afstand, DOEK_VER);      // de andere kant van het doek geeft nooit schaduw
	if (B.stil && !bOpnieuw && !bWasKaal && !DoekBeweegt(A.Zeilen[0]) && !DoekBeweegt(A.Zeilen[2])) return;      // hij ligt afgemeerd: zijn zeilen blijven zoals ze zijn
	for (int32 Z = 0; Z < 4; Z++) VulDoek(A.Zeilen[Z], B.zeil[Z / 2], Z / 2, Z % 2, B.schouw, false, bVer);
}

/// De namen boven de andere boten en boven wie er loopt, en de spraakwolken (buiten Bezet), op een scherm van 1080 hoog.
std::vector<vletspel::MeterDing> AVletPawn::NamenBeeld(const std::vector<vletspel::SchermVak>& Bezet) const
{
	std::vector<vletspel::MeterDing> Lijst;
	const APlayerController* Speler = Cast<APlayerController>(GetController());
	int32 Breed = 0, Hoog = 0;
	if (!Speler || !bGeladen) return Lijst;
	Speler->GetViewportSize(Breed, Hoog);
	if (Hoog < 1) return Lijst;
	const auto Bord = [&](const std::string& Naam, uint32 Kleur, const Punt& Waar, double Boven)
	{
		FVector2D Op;
		if (Naam.empty() || !Speler->ProjectWorldLocationToScreen(Plek(Waar) + FVector(0.0, 0.0, Boven * 100.0), Op, true)) return;      // achter de camera
		const std::vector<vletspel::MeterDing> Een = vletspel::naambordje(Naam, Kleur, Op.X * 1080.0 / Hoog, Op.Y * 1080.0 / Hoog);
		Lijst.insert(Lijst.end(), Een.begin(), Een.end());
	};
	for (const vletspel::AndereBoot& B : Spel->anderen()) Bord(vletspel::bordnaam(B.naam, B.roept), Vloot()[B.vloot].scherm, Spel->naam_plek(B), 0.0);
	for (const auto* Lopers : { &Spel->andere_lopers(), &Spel->klussers() })
		for (const vletspel::AndereLoper& L : *Lopers) if (!L.zegt) Bord(vletspel::bordnaam(L.naam, L.roept), Vloot()[L.vloot].scherm, L.plek, LOPER_HOOG);
	std::vector<vletspel::WolkPlek> Zinnen;
	for (const vletspel::Wolk& W : Spel->wolken())
	{
		FVector2D Op;
		if (Speler->ProjectWorldLocationToScreen(Plek(W.plek), Op, true)) Zinnen.push_back({ W.tekst, Op.X * 1080.0 / Hoog, Op.Y * 1080.0 / Hoog, W.zicht });
	}
	const std::vector<vletspel::MeterDing> Zeggen = vletspel::spraakwolken(Zinnen, Breed * 1080.0 / Hoog, Bezet);
	Lijst.insert(Lijst.end(), Zeggen.begin(), Zeggen.end());
	return Lijst;
}
