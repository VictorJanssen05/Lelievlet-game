// Het water: het net dat meeschuift en de getallen voor M_Water (Content/Python/plas/water.py).
#include "VletPawn.h"

#include "Async/ParallelFor.h"
#include "Components/StaticMeshComponent.h"
#include "Engine/Texture2D.h"
#include "Materials/MaterialInstanceDynamic.h"
#include "Misc/CommandLine.h"
#include "Misc/Parse.h"
#include "RHITypes.h"
#include "TextureResource.h"
#include "VletHulp.h"

UTexture2D* AVletPawn::MaakPlaatje(int32 Breedte, int32 Hoogte)
{
	UTexture2D* Plaatje = UTexture2D::CreateTransient(Breedte, Hoogte, PF_A32B32G32R32F);
	Plaatje->SRGB = false;
	Plaatje->Filter = TF_Nearest;
	Plaatje->AddressX = TA_Clamp;
	Plaatje->AddressY = TA_Clamp;
	Plaatje->NeverStream = true;
	Plaatje->UpdateResource();
	return Plaatje;
}

void AVletPawn::VulPlaatje(UTexture2D* Plaatje, const std::vector<float>& Getallen)
{
	const int32 Breedte = Plaatje->GetSizeX(), Hoogte = Plaatje->GetSizeY();
	const SIZE_T Bytes = static_cast<SIZE_T>(Breedte) * Hoogte * 4 * sizeof(float);
	if (Getallen.size() * sizeof(float) != Bytes) return;
	// de tekendraad leest dit later, dus een eigen kopie die hij zelf opruimt
	uint8* Kopie = static_cast<uint8*>(FMemory::Malloc(Bytes));
	FMemory::Memcpy(Kopie, Getallen.data(), Bytes);
	FUpdateTextureRegion2D* Vak = new FUpdateTextureRegion2D(0, 0, 0, 0, Breedte, Hoogte);
	Plaatje->UpdateTextureRegions(0, 1, Vak, Breedte * 4 * sizeof(float), 4 * sizeof(float), Kopie,
		[](uint8* Data, const FUpdateTextureRegion2D* Vakken) { FMemory::Free(Data); delete Vakken; });
}

void AVletPawn::MaakWater()
{
	Water = MaakModel(TEXT("water"), false);
	Water->SetUsingAbsoluteLocation(true);
	Water->SetUsingAbsoluteRotation(true);
	Water->SetUsingAbsoluteScale(true);
	Water->SetWorldTransform(FTransform::Identity);
	WaterMateriaal = Water->CreateDynamicMaterialInstance(0);
	GolfPlaatje = MaakPlaatje(vletspel::Golfplaatjes::GOLF_B, vletspel::Golfplaatjes::GOLF_H);
	TabelPlaatje = MaakPlaatje(vletspel::Golfplaatjes::TAB_B, vletspel::Golfplaatjes::TAB_H);
	HekPlaatje = MaakPlaatje(vletspel::Hekgolf::N, vletspel::Hekgolf::N);
	VeldPlaatje = MaakPlaatje(vletspel::Golfplaatjes::VELD, vletspel::Golfplaatjes::VELD);
	if (WaterMateriaal)
	{
		WaterMateriaal->SetTextureParameterValue(TEXT("Golven"), GolfPlaatje);
		WaterMateriaal->SetTextureParameterValue(TEXT("Tabel"), TabelPlaatje);
		WaterMateriaal->SetTextureParameterValue(TEXT("Veld"), VeldPlaatje);
		WaterMateriaal->SetTextureParameterValue(TEXT("Hekgolf"), HekPlaatje);
		float Lichter = 1.0f;
		if (FParse::Value(FCommandLine::Get(), TEXT("-waterkleur="), Lichter))
		{
			FLinearColor Kleur;
			if (WaterMateriaal->GetVectorParameterValue(FMaterialParameterInfo(TEXT("Waterkleur")), Kleur)) WaterMateriaal->SetVectorParameterValue(TEXT("Waterkleur"), Kleur * Lichter);
		}
	}
}

void AVletPawn::TekenWater()
{
	if (!WaterMateriaal) return;
	// het net schuift mee met de boot waar je in zit (of met de schipper als hij aan wal is) in stappen van één vak, zodat de golven stil blijven staan ten opzichte van de oever
	constexpr double Vak = 0.25;
	const vletspel::Houding B = Spel->boot();
	const Punt Midden = Spel->te_voet() ? Spel->loper() : Spel->vaartuig().plek;
	const double X = FMath::RoundToDouble(Midden.x / Vak) * Vak, Z = FMath::RoundToDouble(Midden.z / Vak) * Vak;
	Water->SetWorldLocation(FVector(X, Z, 0.0) * 100.0);
	const vletspel::Golfplaatjes& G = Spel->golven(X, Z);
	VulPlaatje(GolfPlaatje, G.golven);
	if (G.versie != WaterVersie)
	{
		WaterVersie = G.versie;
		VulPlaatje(TabelPlaatje, G.tabel);
		VulPlaatje(VeldPlaatje, G.veld);
	}
	vletspel::Hekgolf& Hek = Spel->hekgolf();
	if (Hek.begin())
	{
		ParallelFor(vletspel::Hekgolf::BLOKKEN, [&Hek](int32 Nr) { Hek.blok(Nr); });
		VulPlaatje(HekPlaatje, Hek.veld());
	}
	// alles hieronder in meters en in de assen van het spel; het materiaal rekent ook zo
	const auto Drie = [&](const TCHAR* Naam, double A, double C, double E) { WaterMateriaal->SetVectorParameterValue(Naam, FLinearColor(A, C, E, 0.0f)); };
	Drie(TEXT("Plek"), X, Z, G.rimpel);
	Drie(TEXT("Hek"), Hek.hoek_x() - X, Hek.hoek_z() - Z, vletspel::Hekgolf::TEXEL);
	Drie(TEXT("Tp"), G.tp_laag, G.tp_hoog, G.kop);
	Drie(TEXT("Boot"), B.plek.x - X, B.plek.y, B.plek.z - Z);
	Drie(TEXT("BootX"), B.x.x, B.x.y, B.x.z);
	Drie(TEXT("BootY"), B.y.x, B.y.y, B.y.z);
	Drie(TEXT("BootZ"), B.z.x, B.z.y, B.z.z);
}
