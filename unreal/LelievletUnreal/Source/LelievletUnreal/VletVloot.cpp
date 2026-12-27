// Hoe elke boot van de club eruitziet: kleur van het beslag, naam op de boeg en nummer in het zeil.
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

	UMaterialInterface* Materiaal(const TCHAR* Naam)
	{
		return LoadObject<UMaterialInterface>(nullptr, *FString::Printf(TEXT("/Game/Plas/materialen/%s.%s"), Naam, Naam));
	}
}

/// De verf van een boot, een keer gemaakt.
FBootVerf& AVletPawn::Verf(int32 Nr)
{
	if (Verven.IsEmpty()) Verven.SetNum(boten::VLETTEN);
	FBootVerf& V = Verven[Nr];
	if (V.Beslag) return V;
	const boten::ClubBoot& B = boten::VLOOT[Nr];
	V.Beslag = UMaterialInstanceDynamic::Create(Materiaal(TEXT("M_bootkleur")), this);
	V.Beslag->SetVectorParameterValue(TEXT("Kleur"), FLinearColor::FromSRGBColor(FColor((B.beslag >> 16) & 255, (B.beslag >> 8) & 255, B.beslag & 255)));
	for (const TCHAR* Kant : { TEXT("groot_bb"), TEXT("groot_sb") })
	{
		UMaterialInstanceDynamic* Doek = UMaterialInstanceDynamic::Create(Materiaal(*FString::Printf(TEXT("M_zeil_%s"), Kant)), this);
		const FString Plaatje = FString::Printf(TEXT("zeil_%s_nr%s"), Kant, UTF8_TO_TCHAR(B.nummer));
		UTexture2D* Beeld = LoadObject<UTexture2D>(nullptr, *FString::Printf(TEXT("/Game/Plas/plaatjes/%s.%s"), *Plaatje, *Plaatje));
		if (Beeld) Doek->SetTextureParameterValue(TEXT("Doek"), Beeld);
		else UE_LOG(LogVlet, Warning, TEXT("Zeilplaatje %s ontbreekt"), *Plaatje);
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
	const FString Letters = FString::Printf(TEXT("naam_%d"), Nr);
	UStaticMesh* Model = LoadObject<UStaticMesh>(nullptr, *FString::Printf(TEXT("/Game/Plas/vlet/%s.%s"), *Letters, *Letters));
	if (!Model) UE_LOG(LogVlet, Warning, TEXT("Model %s ontbreekt"), *Letters);
	Naam->SetStaticMesh(Model);
}

/// In een andere boot stappen: alleen hoe hij eruitziet, alle vletten varen hetzelfde.
void AVletPawn::ZetBoot(int32 Nr)
{
	BootNr = Nr;
	Spel->zet_boot(Nr);
	VerfBoot(Nr, Delen, Zeilen, NaamDeel);
}

TArray<FString> AVletPawn::BootNamen()
{
	TArray<FString> Namen;
	for (const boten::ClubBoot& B : boten::VLOOT) Namen.Add(FString::Printf(TEXT("%s (%s)"), UTF8_TO_TCHAR(B.naam), UTF8_TO_TCHAR(B.nummer)));
	return Namen;
}
