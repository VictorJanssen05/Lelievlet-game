// Hoe elke boot van de club eruitziet: vlet of schouw, kleur van het beslag, naam op de boeg en nummer in het zeil.
#include "VletPawn.h"

#include "Components/StaticMeshComponent.h"
#include "Engine/StaticMesh.h"
#include "Engine/Texture2D.h"
#include "Materials/MaterialInstanceDynamic.h"
#include "ProceduralMeshComponent.h"
#include "VletHulp.h"
#include "../../../zeilkern/boten/vloot.h"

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
	if (Verven.IsEmpty()) Verven.SetNum(boten::ZEILBOTEN);
	FBootVerf& V = Verven[Nr];
	if (V.Beslag) return V;
	const boten::ClubBoot& B = boten::VLOOT[Nr];
	V.Beslag = UMaterialInstanceDynamic::Create(Materiaal(FString(TEXT("M_bootkleur"))), this);
	V.Beslag->SetVectorParameterValue(TEXT("Kleur"), FLinearColor::FromSRGBColor(FColor((B.beslag >> 16) & 255, (B.beslag >> 8) & 255, B.beslag & 255)));
	for (const TCHAR* Kant : KANTEN)
	{
		UMaterialInstanceDynamic* Doek = UMaterialInstanceDynamic::Create(Materiaal(FString::Printf(TEXT("M_%szeil_groot_%s"), Voor(B.schouw), Kant)), this);
		if (UTexture2D* Beeld = Plaatje(FString::Printf(TEXT("%szeil_groot_%s_nr%s"), Voor(B.schouw), Kant, UTF8_TO_TCHAR(B.nummer)))) Doek->SetTextureParameterValue(TEXT("Doek"), Beeld);
		V.Doek.Add(Doek);
	}
	return V;
}

/// Maakt van deze losse delen de boot Nr. Naam is het deel met de letters op de boeg; het grootzeil zijn de eerste twee zeilen.
void AVletPawn::VerfBoot(int32 Nr, const TArray<TObjectPtr<UStaticMeshComponent>>& BootDelen, const TArray<TObjectPtr<UProceduralMeshComponent>>& Doeken, UStaticMeshComponent* Naam)
{
	const FBootVerf& V = Verf(Nr);
	for (UStaticMeshComponent* Deel : BootDelen)
	{
		const int32 Vak = Deel->GetMaterialIndex(KLEURVAK);
		if (Vak != INDEX_NONE) Deel->SetMaterial(Vak, V.Beslag);
	}
	for (int32 Kant = 0; Kant < 2; Kant++) Doeken[Kant]->SetMaterial(0, V.Doek[Kant]);
	const bool bSchouw = boten::VLOOT[Nr].schouw;
	Naam->SetStaticMesh(LaadModel(FString::Printf(TEXT("%snaam_%d"), Voor(bSchouw), bSchouw ? Nr - boten::VLETTEN : Nr)));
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
	if (Nr == ToonNr) return;
	const bool bSchouw = Spel->schouw(), bAndereSoort = ToonNr < 0 || boten::VLOOT[ToonNr].schouw != bSchouw;
	ToonNr = Nr;
	if (bAndereSoort)
	{
		for (int32 I = 0; I < Delen.Num(); I++)
		{
			const FString Naam = UTF8_TO_TCHAR(Spel->model(static_cast<vletspel::Deel>(I)).c_str());
			Delen[I]->EmptyOverrideMaterials();
			Delen[I]->SetStaticMesh(Naam.IsEmpty() ? nullptr : LaadModel(Naam));
		}
		for (int32 Kant = 0; Kant < 2; Kant++) Zeilen[2 + Kant]->SetMaterial(0, Materiaal(FString::Printf(TEXT("M_%szeil_fok_%s"), Voor(bSchouw), KANTEN[Kant])));
		for (int32 I = 0; I < 2; I++) TekenZeil(I, true);
		KleedStuurman(bSchouw ? TEXT("schouw_stuurman") : TEXT("stuurman"));
		if (WaterMateriaal)      // het gat in het water heeft de vorm van de romp
		{
			const vletspel::RompVak& R = Spel->rompvak();
			WaterMateriaal->SetTextureParameterValue(TEXT("Romp"), Plaatje(FString(Voor(bSchouw)) + TEXT("rompbreedte")));
			WaterMateriaal->SetVectorParameterValue(TEXT("RompPlek"), FLinearColor(R.x0, R.y0, R.breedte, 0.0f));
			WaterMateriaal->SetVectorParameterValue(TEXT("RompMaat"), FLinearColor(R.w, R.h, 0.0f, 0.0f));
		}
	}
	VerfBoot(Nr, Delen, Zeilen, NaamDeel);
}

TArray<FString> AVletPawn::BootNamen()
{
	TArray<FString> Namen;
	for (const boten::ClubBoot& B : boten::VLOOT) Namen.Add(FString::Printf(TEXT("%s (%s)"), UTF8_TO_TCHAR(B.naam), B.schouw ? TEXT("schouw") : UTF8_TO_TCHAR(B.nummer)));
	return Namen;
}
