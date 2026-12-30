// Het water: het net dat meeschuift en de getallen voor M_Water (Content/Python/plas/water.py).
#include "VletPawn.h"

#include "Async/ParallelFor.h"
#include <atomic>
#include "Components/StaticMeshComponent.h"
#include "Engine/StaticMesh.h"
#include "Engine/Texture2D.h"
#include "Materials/MaterialInstanceDynamic.h"
#include "Materials/MaterialInterface.h"
#include "Misc/CommandLine.h"
#include "Misc/Parse.h"
#include "RHITypes.h"
#include "TextureResource.h"
#include "VletHulp.h"

UTexture2D* AVletPawn::MaakPlaatje(int32 Breedte, int32 Hoogte, EPixelFormat Soort)
{
	UTexture2D* Plaatje = UTexture2D::CreateTransient(Breedte, Hoogte, Soort);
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
	Water->SetRelativeTransform(FTransform::Identity);
	Water->UpdateComponentToWorld();      // anders blijft het liggen waar de speler begint, 2 m boven de plas: Unreal ziet geen verschil en doet niets
	GolfPlaatje = MaakPlaatje(vletspel::Golfplaatjes::GOLF_B, vletspel::Golfplaatjes::GOLF_H);
	TabelPlaatje = MaakPlaatje(vletspel::Golfplaatjes::TAB_B, vletspel::Golfplaatjes::TAB_H);
	HekPlaatje = MaakPlaatje(vletspel::Hekgolf::N, vletspel::Hekgolf::N, PF_FloatRGBA);
	Effecten.HekPlaatje2 = MaakPlaatje(vletspel::Hekgolf::N, vletspel::Hekgolf::N, PF_FloatRGBA);
	Effecten.Rompen = MaakPlaatje(vletspel::Rompen::MAX, vletspel::Rompen::RIJEN);
	VeldPlaatje = MaakPlaatje(vletspel::Golfplaatjes::VELD, vletspel::Golfplaatjes::VELD);
	ZetWaterStof();
}

/// Het materiaal dat bij de beeldstand hoort: op Snel het lichte water (plas/water_snel.py), anders M_Water. De plaatjes met golven zijn voor allebei dezelfde.
void AVletPawn::ZetWaterStof()
{
	if (!Water || !VeldPlaatje || !Water->GetStaticMesh()) return;      // de beeldstand wordt al gekozen voor het water er is
	UMaterialInterface* Stof = BeeldNr == 0 ? LoadObject<UMaterialInterface>(nullptr, TEXT("/Game/Plas/materialen/M_Water_Snel.M_Water_Snel"), nullptr, LOAD_NoWarn | LOAD_Quiet) : nullptr;
	if (BeeldNr == 0 && !Stof) UE_LOG(LogVlet, Warning, TEXT("M_Water_Snel ontbreekt, bouw het onderdeel water; tot dan het gewone water"));
	if (!Stof) Stof = Water->GetStaticMesh()->GetMaterial(0);
	if (!Stof || (WaterMateriaal && WaterMateriaal->Parent == Stof)) return;
	WaterMateriaal = UMaterialInstanceDynamic::Create(Stof, this);
	Water->SetMaterial(0, WaterMateriaal);
	if (WaterMateriaal)
	{
		WaterMateriaal->SetTextureParameterValue(TEXT("Golven"), GolfPlaatje);
		WaterMateriaal->SetTextureParameterValue(TEXT("Tabel"), TabelPlaatje);
		WaterMateriaal->SetTextureParameterValue(TEXT("Veld"), VeldPlaatje);
		WaterMateriaal->SetTextureParameterValue(TEXT("Hekgolf"), HekPlaatje);
		WaterMateriaal->SetTextureParameterValue(TEXT("Hekgolf2"), Effecten.HekPlaatje2);
		WaterMateriaal->SetTextureParameterValue(TEXT("Rompen"), Effecten.Rompen);
		if (Effecten.Schroef) WaterMateriaal->SetTextureParameterValue(TEXT("Schroef"), Effecten.Schroef);
		WaterMateriaal->SetVectorParameterValue(TEXT("Droog"), FLinearColor(Gebied > 0 ? 1.0f : 0.0f, 0.0f, 0.0f, 0.0f));
		LegOever();
		float Lichter = 1.0f;
		if (FParse::Value(FCommandLine::Get(), TEXT("-waterkleur="), Lichter))
		{
			FLinearColor Kleur;
			if (WaterMateriaal->GetVectorParameterValue(FMaterialParameterInfo(TEXT("Waterkleur")), Kleur)) WaterMateriaal->SetVectorParameterValue(TEXT("Waterkleur"), Kleur * Lichter);
		}
		float Fase = 0.0f;      // waar het water zonlicht heen verstrooit: -1 terug naar de zon, 0 alle kanten op, 1 rechtdoor
		if (FParse::Value(FCommandLine::Get(), TEXT("-waterfase="), Fase)) WaterMateriaal->SetScalarParameterValue(TEXT("Waterfase"), FMath::Clamp(Fase, -0.95f, 0.95f));
		float Ruw = 0.0f;      // hoe wazig het water spiegelt: 0 als een spiegel, 0.4 als bij harde wind
		if (FParse::Value(FCommandLine::Get(), TEXT("-waterruw="), Ruw)) WaterMateriaal->SetScalarParameterValue(TEXT("Waterruw"), FMath::Clamp(Ruw, 0.02f, 0.6f));
	}
}

/// De kaart van de oever langs de vaarroute, zodat daar op het land geen water ligt.
void AVletPawn::LegOever()
{
	const vletspel::OeverPlaat O = Spel->oeverplaat();
	if (O.punten.empty()) return;
	if (!OeverPlaatje) OeverPlaatje = UTexture2D::CreateTransient(O.breed, O.hoog, PF_G8, NAME_None, TConstArrayView64<uint8>(O.punten.data(), O.punten.size()));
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

/// De golven achter de boten kosten veel rekenwerk: dat gebeurt op de achtergrond, voor een paar honderdste seconde later. Er liggen twee velden op de
/// videokaart en het beeld loopt van het ene naar het andere (hekbeeld.h). Niet op alle kernen tegelijk: dan moeten het spel en het tekenen erop wachten.
/// Het plaatje gaat in halve precisie (op een tiende millimeter na gelijk) en zonder kopie naar de tekendraad.
void AVletPawn::TekenHekgolf(FVletEffecten& E)
{
	const double T = Spel->tijd();
	vletspel::Hekgolf& Hek = Spel->hekgolf();      // elk beeld, zodat hij de boot blijft volgen
	if (E.HekBezig && E.HekWerk.IsCompleted())
	{
		E.HekBeeld.af(*E.HekBezig, T);
		E.HekBezig = nullptr;
	}
	if (const int Plaat = E.HekBeeld.plaat(T); Plaat >= 0) E.HekVellen.Stuur(Plaat == 0 ? HekPlaatje : E.HekPlaatje2, vletspel::Hekgolf::N);
	if (Zonder(TEXT("hekgolf")) || !E.HekBeeld.verder(Hek, T)) return;
	E.HekBezig = &Hek;
	E.HekWerk = UE::Tasks::Launch(UE_SOURCE_LOCATION, [&Hek, Vel = E.HekVellen.Neem(vletspel::Hekgolf::N * vletspel::Hekgolf::N)]()
	{
		std::atomic<int32> Volgende{ 0 };
		const int32 Kernen = FMath::Clamp(FPlatformMisc::NumberOfCores() / 2 - 1, 1, 4);
		ParallelFor(Kernen, [&](int32)
		{
			for (int32 Nr = Volgende++; Nr < vletspel::Hekgolf::BLOKKEN; Nr = Volgende++) Hek.blok(Nr);
		}, EParallelForFlags::BackgroundPriority | EParallelForFlags::Unbalanced);
		Hek.klaar();
		const float* Van = Hek.veld().data();
		for (FFloat16Color& P : *Vel) { P = FFloat16Color(FLinearColor(Van[0], Van[1], Van[2], Van[3])); Van += 4; }
	}, UE::Tasks::ETaskPriority::BackgroundHigh);
}

void AVletPawn::TekenWater()
{
	if (!WaterMateriaal) return;
	// het net glijdt mee met de boot waar je in zit (of met de schipper als hij aan wal is); de golven blijven stil staan ten opzichte van de oever.
	// Versprong het met een vak tegelijk, dan versprong ook het water verderop, waar de vakken groter zijn: tot 2,5 cm, tien keer per seconde.
	// Het model zelf blijft liggen tot de boot ver weg is; het materiaal legt het net op zijn plek (Net, plas/water.py)
	const Punt Midden = Spel->te_voet() ? Spel->loper() : Spel->vaartuig().plek;
	const double X = Midden.x, Z = Midden.z;
	FVector Model = Water->GetComponentLocation() / 100.0;
	if (FMath::Max(FMath::Abs(X - Model.X), FMath::Abs(Z - Model.Y)) > 500.0 || Model.Z != 0.0)
	{
		Model = FVector(FMath::RoundToDouble(X), FMath::RoundToDouble(Z), 0.0);
		Water->SetWorldLocation(Model * 100.0);
		Water->UpdateComponentToWorld();
	}
	WaterMateriaal->SetVectorParameterValue(TEXT("Net"), FLinearColor((X - Model.X) * 100.0, (Z - Model.Y) * 100.0, 0.0f, 0.0f));
	const vletspel::Golfplaatjes& G = Spel->golven(X, Z);
	VulPlaatje(GolfPlaatje, G.golven);
	if (G.versie != WaterVersie)
	{
		WaterVersie = G.versie;
		VulPlaatje(TabelPlaatje, G.tabel);
		VulPlaatje(VeldPlaatje, G.veld);
	}
	TekenHekgolf(Effecten);
	// alles hieronder in meters en in de assen van het spel; het materiaal rekent ook zo
	const auto Drie = [&](const TCHAR* Naam, double A, double C, double E) { WaterMateriaal->SetVectorParameterValue(Naam, FLinearColor(A, C, E, 0.0f)); };
	Drie(TEXT("Plek"), X, Z, G.rimpel);
	const vletspel::Hekbeeld::Vel Een = Effecten.HekBeeld.vel(0), Twee = Effecten.HekBeeld.vel(1);
	Drie(TEXT("Hek"), Een.x - X, Een.z - Z, Effecten.HekBeeld.deel(Spel->tijd()));
	Drie(TEXT("Hek2"), Twee.x - X, Twee.z - Z, 0.0);
	Drie(TEXT("Veldplek"), G.veld_x - X, G.veld_z - Z, 0.0);
	double Peil[4];
	Spel->peilen(Peil);
	WaterMateriaal->SetVectorParameterValue(TEXT("Peilen"), FLinearColor(Peil[0], Peil[1], Peil[2], Peil[3]));
	Drie(TEXT("Tp"), G.tp_laag, G.tp_hoog, G.kop);
	if (Zonder(TEXT("rompen"))) VulPlaatje(Effecten.Rompen, std::vector<float>(vletspel::Rompen::MAX * vletspel::Rompen::RIJEN * 4, 0.0f));
	else VulPlaatje(Effecten.Rompen, Spel->rompen(X, Z));
	if (!Zonder(TEXT("schroef"))) TekenSchroef(X, Z);
}
