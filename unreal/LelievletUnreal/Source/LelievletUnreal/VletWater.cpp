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
		WaterMateriaal->SetVectorParameterValue(TEXT("Droog"), FLinearColor(Gebied > 0 ? 1.0f : 0.0f, 0.0f, 0.0f, 0.0f));
		LegOever();
		float Lichter = 1.0f;
		if (FParse::Value(FCommandLine::Get(), TEXT("-waterkleur="), Lichter))
		{
			FLinearColor Kleur;
			if (WaterMateriaal->GetVectorParameterValue(FMaterialParameterInfo(TEXT("Waterkleur")), Kleur)) WaterMateriaal->SetVectorParameterValue(TEXT("Waterkleur"), Kleur * Lichter);
		}
	}
}

/// De kaart van de oever langs de vaarroute, zodat daar op het land geen water ligt.
void AVletPawn::LegOever()
{
	const vletspel::OeverPlaat O = Spel->oeverplaat();
	if (O.punten.empty()) return;
	OeverPlaatje = UTexture2D::CreateTransient(O.breed, O.hoog, PF_G8, NAME_None, TConstArrayView64<uint8>(O.punten.data(), O.punten.size()));
	OeverPlaatje->SRGB = false;
	OeverPlaatje->Filter = TF_Bilinear;
	OeverPlaatje->AddressX = TA_Clamp;
	OeverPlaatje->AddressY = TA_Clamp;
	OeverPlaatje->NeverStream = true;
	OeverPlaatje->UpdateResource();
	WaterMateriaal->SetTextureParameterValue(TEXT("Oever"), OeverPlaatje);
	WaterMateriaal->SetVectorParameterValue(TEXT("Route"), FLinearColor(1.0f, O.x0, O.z0, 0.0f));
	WaterMateriaal->SetVectorParameterValue(TEXT("OeverMaat"), FLinearColor(1.0 / (O.breed * O.cel), 1.0 / (O.hoog * O.cel), 0.0f, 0.0f));
}

void AVletPawn::TekenWater()
{
	if (!WaterMateriaal) return;
	// het net schuift mee met de boot waar je in zit (of met de schipper als hij aan wal is) in stappen van één vak, zodat de golven stil blijven staan ten opzichte van de oever
	constexpr double Vak = 0.25;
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
	Drie(TEXT("Veldplek"), G.veld_x - X, G.veld_z - Z, 0.0);
	double Peil[4];
	Spel->peilen(Peil);
	WaterMateriaal->SetVectorParameterValue(TEXT("Peilen"), FLinearColor(Peil[0], Peil[1], Peil[2], Peil[3]));
	Drie(TEXT("Tp"), G.tp_laag, G.tp_hoog, G.kop);
	TekenRompen(X, Z);
}

/// Waar geen water hoort: in de romp van je zeilboot en in die van de dichtstbijzijnde motorboot. X, Z: waar het net ligt.
void AVletPawn::TekenRompen(double X, double Z)
{
	const auto Zet = [&](const TCHAR* Naam, const Punt& P) { WaterMateriaal->SetVectorParameterValue(Naam, FLinearColor(P.x, P.y, P.z, 0.0f)); };
	const vletspel::Houding B = Spel->boot();
	Zet(TEXT("Boot"), { B.plek.x - X, B.plek.y, B.plek.z - Z });
	Zet(TEXT("BootX"), B.x);
	Zet(TEXT("BootY"), B.y);
	Zet(TEXT("BootZ"), B.z);
	const vletspel::MotorBeeld* Bij = nullptr;
	double Ver = 1e18;
	for (const vletspel::MotorBeeld& M : Spel->motorboten())
	{
		const double D = FMath::Square(M.boot.plek.x - X) + FMath::Square(M.boot.plek.z - Z);
		if (M.zichtbaar && M.romp.breedte > 0.0 && D < Ver) { Bij = &M; Ver = D; }
	}
	if (!Bij) return;
	const FString Sleutel = UTF8_TO_TCHAR(Bij->sleutel.c_str());
	if (Sleutel != GatVan)
	{
		GatVan = Sleutel;
		const FString Beeld = Sleutel + TEXT("_rompbreedte");
		if (UTexture2D* Vorm = LoadObject<UTexture2D>(nullptr, *FString::Printf(TEXT("/Game/Plas/plaatjes/%s.%s"), *Beeld, *Beeld))) WaterMateriaal->SetTextureParameterValue(TEXT("Romp2"), Vorm);
		Zet(TEXT("Romp2Plek"), { Bij->romp.x0, Bij->romp.y0, Bij->romp.breedte });
		Zet(TEXT("Romp2Maat"), { Bij->romp.w, Bij->romp.h, 0.0 });
	}
	const vletspel::Houding& M = Bij->boot;
	Zet(TEXT("Boot2"), { M.plek.x - X, M.plek.y, M.plek.z - Z });
	Zet(TEXT("Boot2X"), M.x);
	Zet(TEXT("Boot2Y"), M.y);
	Zet(TEXT("Boot2Z"), M.z);
}
