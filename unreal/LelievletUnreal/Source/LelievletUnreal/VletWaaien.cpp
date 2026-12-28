// Gras, riet, bloemen en blad buigen met de echte wind mee: de richting, de kracht en de vlagen (zeilkern/spel/hemel.cpp, waai). Het buigen zelf zit in de materialen (plas/materialen.py, VLAAG).
#include "VletPawn.h"

#include "Components/InstancedStaticMeshComponent.h"
#include "EngineUtils.h"
#include "Materials/MaterialInstanceDynamic.h"
#include "VletGroei.h"
#include "VletHulp.h"
#include "../../../zeilkern/bron/golf_veld.h"

namespace
{
	const FName WIND(TEXT("Plantenwind"));
}

/// Elk materiaal met deze instelling krijgt een versie die het spel kan bijstellen; planten met hetzelfde materiaal delen hem.
void AVletPawn::MaakPlantenwind()
{
	TMap<UMaterialInterface*, UMaterialInstanceDynamic*> Al;
	for (TActorIterator<AActor> A(GetWorld()); A; ++A)
	{
		TInlineComponentArray<UInstancedStaticMeshComponent*> Groepen(*A);
		for (UInstancedStaticMeshComponent* G : Groepen)
		{
			for (int32 I = 0; I < G->GetNumMaterials(); I++)
			{
				UMaterialInterface* Stof = G->GetMaterial(I);
				FLinearColor Was;
				if (!Stof || Stof->IsA<UMaterialInstanceDynamic>() || !Stof->GetVectorParameterValue(FHashedMaterialParameterInfo(WIND), Was)) continue;
				UMaterialInstanceDynamic*& Nieuw = Al.FindOrAdd(Stof);
				if (!Nieuw)
				{
					Nieuw = UMaterialInstanceDynamic::Create(Stof, this);
					Wolken.Planten.Add(Nieuw);
				}
				G->SetMaterial(I, Nieuw);
			}
		}
	}
	if (Effecten.Groei) Effecten.Groei->GeefVerf(Wolken.Planten);      // wat het spel zelf rond de boot neerzet
	UE_LOG(LogVlet, Display, TEXT("%d plantenmaterialen waaien mee"), Wolken.Planten.Num());
}

void AVletPawn::TekenPlantenwind(float DeltaSeconds)
{
	const vletspel::Meters& M = Spel->meters();
	vletspel::waai(Wolken.Wind, M.wind_uit, M.windkracht, zeil::GolfVeld::beaufort(M.windkracht), DeltaSeconds);
	const vletspel::Plantenwind& W = Wolken.Wind;
	const FLinearColor WindStand(FVector4(W.x, W.z, W.sterk, W.weg));
	for (UMaterialInstanceDynamic* V : Wolken.Planten)
		if (V) V->SetVectorParameterValue(WIND, WindStand);
}
