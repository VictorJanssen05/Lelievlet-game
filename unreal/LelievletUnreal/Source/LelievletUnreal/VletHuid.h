// Een mens tekenen waarvan de zeilkern elk beeld de punten uitrekent: de stuurman (VletStuurman.cpp) en de schipper aan wal (VletLoper.cpp).
#pragma once

#include "Engine/StaticMesh.h"
#include "ProceduralMeshComponent.h"
#include "VletHulp.h"

namespace vletunreal
{
/// Zijn kleren, uit het model met dezelfde naam. false als dat model er niet is.
template <class TLijf>
bool KleedHuid(UProceduralMeshComponent* Doel, const TLijf& Lijf, const TCHAR* Naam)
{
	const UStaticMesh* Model = LoadObject<UStaticMesh>(nullptr, *FString::Printf(TEXT("/Game/Plas/vlet/%s.%s"), Naam, Naam));
	if (!Model)
	{
		UE_LOG(LogVlet, Error, TEXT("Model '%s' ontbreekt, de plas moet opnieuw gebouwd worden"), Naam);
		return false;
	}
	for (int32 I = 0; I < static_cast<int32>(Lijf.delen.size()); I++)
	{
		int32 Nr = Model->GetMaterialIndex(FName(UTF8_TO_TCHAR(Lijf.delen[I].materiaal.c_str())));
		if (Nr == INDEX_NONE) Nr = I;      // zelfde volgorde als in het bestand
		Doel->SetMaterial(I, Model->GetMaterial(Nr));
	}
	return true;
}

/// De eerste keer alles aanmaken, daarna alleen de punten verzetten.
template <class TLijf>
void TekenHuid(UProceduralMeshComponent* Doel, const TLijf& Lijf, bool bEersteKeer)
{
	const float* P = Lijf.punten().data();
	const float* N = Lijf.normalen().data();
	const float* U = Lijf.uv().data();
	const int32_t* H = Lijf.driehoeken().data();
	for (int32 I = 0; I < static_cast<int32>(Lijf.delen.size()); I++)
	{
		const int32 Aantal = Lijf.delen[I].punten, Hoeken = Lijf.delen[I].hoeken;
		TArray<FVector> Punten, Normalen;
		TArray<FVector2D> Uv;
		Punten.Reserve(Aantal);
		Normalen.Reserve(Aantal);
		for (int32 K = 0; K < Aantal; K++, P += 3, N += 3)
		{
			Punten.Add(Plek({ P[0], P[1], P[2] }));
			Normalen.Add(Richting({ N[0], N[1], N[2] }));
		}
		if (!bEersteKeer)
		{
			Doel->UpdateMeshSection(I, Punten, Normalen, Uv, TArray<FColor>(), TArray<FProcMeshTangent>());
			continue;
		}
		Uv.Reserve(Aantal);
		for (int32 K = 0; K < Aantal; K++, U += 2) Uv.Add(FVector2D(U[0], U[1]));
		TArray<int32> Driehoeken;
		Driehoeken.Reserve(Hoeken);
		for (int32 K = 0; K + 2 < Hoeken; K += 3) Driehoeken.Append({ H[K], H[K + 2], H[K + 1] });      // Unreal telt de hoeken andersom
		H += Hoeken;
		Doel->CreateMeshSection(I, Punten, Driehoeken, Normalen, Uv, TArray<FColor>(), TArray<FProcMeshTangent>(), false);
	}
}
}
