// Hoe elke boot van de club eruitziet: vlet of schouw, kleur van het beslag, naam op de boeg en nummer in het zeil.
#include "VletPawn.h"

#include "Components/StaticMeshComponent.h"
#include "Engine/StaticMesh.h"
#include "Engine/Texture2D.h"
#include "Materials/MaterialInstanceDynamic.h"
#include "ProceduralMeshComponent.h"
#include "VletHulp.h"
#include "../../../zeilkern/spel/gebied.h"

namespace
{
	const FName KLEURVAK(TEXT("bootkleur"));      // zo heet het beslag in de modellen (gereedschap/export/vlet.gd)

	const TCHAR* const KANTEN[2] = { TEXT("bb"), TEXT("sb") };

	UMaterialInterface* Materiaal(const FString& Naam)
	{
		return LoadObject<UMaterialInterface>(nullptr, *FString::Printf(TEXT("/Game/Plas/materialen/%s.%s"), *Naam, *Naam));
	}

	UTexture2D* Plaatje(const FString& Naam)
	{
		UTexture2D* Beeld = LoadObject<UTexture2D>(nullptr, *FString::Printf(TEXT("/Game/Plas/plaatjes/%s.%s"), *Naam, *Naam));
		if (!Beeld) UE_LOG(LogVlet, Warning, TEXT("Plaatje %s ontbreekt"), *Naam);
		return Beeld;
	}

	/// De modellen en plaatjes van de schouw beginnen allemaal zo.
	const TCHAR* Voor(bool bSchouw) { return bSchouw ? TEXT("schouw_") : TEXT(""); }
}

/// De verf van een boot, een keer gemaakt.
FBootVerf& AVletPawn::Verf(int32 Nr)
{
	if (Verven.IsEmpty()) Verven.SetNum(FMath::Max(Vloot().aantal, boten::GAST + boten::GASTEN));
	FBootVerf& V = Verven[Nr];
	if (V.Beslag) return V;
	const boten::ClubBoot& B = Vloot()[Nr];
	const auto Kleur = [this](const TCHAR* Naam, uint32 Rgb)
	{
		UMaterialInstanceDynamic* M = UMaterialInstanceDynamic::Create(Materiaal(Naam), this);
		M->SetVectorParameterValue(TEXT("Kleur"), FLinearColor::FromSRGBColor(FColor((Rgb >> 16) & 255, (Rgb >> 8) & 255, Rgb & 255)));
		return M;
	};
	const auto Zeildoek = [this, &V](const FString& Stof, const FString& Beeldnaam)
	{
		UMaterialInstanceDynamic* Doek = UMaterialInstanceDynamic::Create(Materiaal(Stof), this);
		if (UTexture2D* Beeld = Plaatje(Beeldnaam)) Doek->SetTextureParameterValue(TEXT("Doek"), Beeld);
		V.Doek.Add(Doek);
	};
	V.Beslag = Kleur(TEXT("M_bootkleur"), B.beslag);
	const FString Eind = *B.nummer ? FString(TEXT("_nr")) + UTF8_TO_TCHAR(B.nummer) : FString();      // de reservevlet en de vletten van een andere groep hebben geen nummer
	for (const TCHAR* Kant : KANTEN) Zeildoek(FString::Printf(TEXT("M_%szeil_groot_%s"), Voor(B.schouw), Kant), FString::Printf(TEXT("%szeil_groot_%s%s"), B.romp ? TEXT("bootje_") : Voor(B.schouw), Kant, *Eind));
	if (B.romp)
	{
		for (const TCHAR* Kant : KANTEN) Zeildoek(FString::Printf(TEXT("M_zeil_fok_%s"), Kant), FString::Printf(TEXT("bootje_zeil_fok_%s"), Kant));
		V.Romp = Kleur(TEXT("M_romplak"), B.romp);
		V.Roer = Kleur(TEXT("M_romplak"), B.romp);
		V.Roer->SetScalarParameterValue(TEXT("Grens"), 0.374f);      // m boven de onderkant van het roer: daar begint het hoedje
		V.Binnen = Kleur(TEXT("M_bootkleur"), 0xC3C7C8);
		V.Zwaard = Kleur(TEXT("M_bootkleur"), 0x05060A);
	}
	return V;
}

/// De romp, het roer en het zwaard van een Bootje van de zeilschool; de vakken heten zoals in vlet_romp.glb.
void AVletPawn::VerfBootje(const FBootVerf& V, const TArray<TObjectPtr<UStaticMeshComponent>>& BootDelen, bool bZwaard)
{
	const auto Vakken = [&](int32 Deel, std::initializer_list<const TCHAR*> Namen, UMaterialInterface* Stof)
	{
		int32 Raak = 0;
		const TArray<FName> Alle = BootDelen[Deel]->GetMaterialSlotNames();
		for (int32 I = 0; I < Alle.Num(); I++)
			for (const TCHAR* Naam : Namen) if (Alle[I].ToString().StartsWith(Naam)) { BootDelen[Deel]->SetMaterial(I, Stof); Raak++; }
		if (Raak == 0) UE_LOG(LogVlet, Warning, TEXT("Geen vak om te verven in deel %d van het Bootje"), Deel);
	};
	Vakken(vletspel::ROMP, { TEXT("lak_") }, V.Romp);
	Vakken(vletspel::ROMP, { TEXT("casco_binnen"), TEXT("berghout_geel"), TEXT("mat_11"), TEXT("mat_12") }, V.Binnen);
	Vakken(vletspel::ROER, { TEXT("lak_") }, V.Roer);
	if (bZwaard) Vakken(vletspel::ZWAARD, { TEXT("antifouling") }, V.Zwaard);
}

/// Maakt van deze losse delen de boot Nr. Naam is het deel met de letters op de boeg; het grootzeil zijn de eerste twee zeilen, dan de fok.
void AVletPawn::VerfBoot(int32 Nr, const TArray<TObjectPtr<UStaticMeshComponent>>& BootDelen, const TArray<TObjectPtr<UProceduralMeshComponent>>& Doeken, UStaticMeshComponent* Naam)
{
	const FBootVerf& V = Verf(Nr);
	for (UStaticMeshComponent* Deel : BootDelen)
	{
		const int32 Vak = Deel->GetMaterialIndex(KLEURVAK);
		if (Vak != INDEX_NONE) Deel->SetMaterial(Vak, V.Beslag);
	}
	for (int32 I = 0; I < V.Doek.Num(); I++) Doeken[I]->SetMaterial(0, V.Doek[I]);
	if (V.Romp) VerfBootje(V, BootDelen, &BootDelen == &Delen);      // andere boten hebben geen los zwaard
	const FString Bord = UTF8_TO_TCHAR(Vloot()[Nr].bord);      // de reservevlet heeft geen naam
	Naam->SetStaticMesh(Bord.IsEmpty() ? nullptr : LaadModel(Bord));
}

/// De gewone fok van een vlet of schouw; een Bootje krijgt daarna van VerfBoot zijn eigen.
void AVletPawn::ZetFok(const TArray<TObjectPtr<UProceduralMeshComponent>>& Doeken, bool bSchouw)
{
	for (int32 Kant = 0; Kant < 2; Kant++) Doeken[2 + Kant]->SetMaterial(0, Materiaal(FString::Printf(TEXT("M_%szeil_fok_%s"), Voor(bSchouw), KANTEN[Kant])));
}

/// Kiest een andere boot. Hoe hij eruitziet volgt vanzelf: VolgBoot kijkt elk beeld in welke boot je vaart.
void AVletPawn::ZetBoot(int32 Nr)
{
	BootNr = Nr;
	Spel->zet_boot(Nr);
}

void AVletPawn::VolgBoot()
{
	const int32 Nr = Spel->boot_nr();
	if (Nr == ToonNr) return VerfEigen(false);
	const bool bSchouw = Spel->schouw(), bAndereSoort = ToonNr < 0 || Vloot()[ToonNr].schouw != bSchouw;
	ToonNr = Nr;
	if (bAndereSoort)
	{
		for (int32 I = 0; I < Delen.Num(); I++)
		{
			const FString Naam = UTF8_TO_TCHAR(Spel->model(static_cast<vletspel::Deel>(I)).c_str());
			Delen[I]->EmptyOverrideMaterials();
			Delen[I]->SetStaticMesh(Naam.IsEmpty() ? nullptr : LaadModel(Naam));
		}
		ZetFok(Zeilen, bSchouw);
		for (int32 I = 0; I < 2; I++) TekenZeil(I, true);
	}
	VerfBoot(Nr, Delen, Zeilen, NaamDeel);
	VerfEigen(true);
}

TArray<FString> AVletPawn::BootNamen() const
{
	TArray<FString> Namen;
	const vletspel::EigenBeeld Mijn = Spel.IsValid() && Gebied == 0 ? Spel->eigen_beeld() : vletspel::EigenBeeld();
	for (int32 I = 0; I < Vloot().aantal; I++)
	{
		const boten::ClubBoot& B = Vloot()[I];
		if (Mijn.er && Mijn.plek == I) Namen.Add(FString::Printf(TEXT("%s (%s)"), UTF8_TO_TCHAR(Mijn.naam.c_str()), UTF8_TO_TCHAR(Mijn.nummer.c_str())));
		else Namen.Add(FString::Printf(TEXT("%s (%s)"), UTF8_TO_TCHAR(B.naam), B.schouw ? TEXT("schouw") : UTF8_TO_TCHAR(B.nummer)));
	}
	for (const char* Motorboot : vletspel::GEBIEDEN[Gebied].motorboten) if (Motorboot) Namen.Add(UTF8_TO_TCHAR(Motorboot));
	return Namen;
}
