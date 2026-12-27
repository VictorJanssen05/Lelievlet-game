// De stuurman tekenen: zijn vorm komt elk beeld uit de zeilkern (stuurman.cpp), zijn kleren uit het model vlet_stuurman.
#include "VletPawn.h"

#include "Camera/CameraComponent.h"
#include "Engine/StaticMesh.h"
#include "ProceduralMeshComponent.h"
#include "VletHulp.h"

namespace
{
	constexpr double VER = 6000.0;      // cm, verder weg zie je zijn handen niet
}

void AVletPawn::MaakStuurman()
{
	Stuurman = NewObject<UProceduralMeshComponent>(this);
	Stuurman->SetMobility(EComponentMobility::Movable);
	Stuurman->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	Stuurman->SetupAttachment(Wortel);
	Stuurman->RegisterComponent();
	const UStaticMesh* Model = LoadObject<UStaticMesh>(nullptr, TEXT("/Game/Plas/vlet/stuurman.stuurman"));
	if (!Model)
	{
		UE_LOG(LogVlet, Error, TEXT("Model 'stuurman' ontbreekt, de plas moet opnieuw gebouwd worden"));
		return;
	}
	const std::vector<vletspel::Stuurman::Deel>& Stukken = Spel->stuurman().delen;
	for (int32 I = 0; I < static_cast<int32>(Stukken.size()); I++)
	{
		int32 Nr = Model->GetMaterialIndex(FName(UTF8_TO_TCHAR(Stukken[I].materiaal.c_str())));
		if (Nr == INDEX_NONE) Nr = I;      // zelfde volgorde als in het bestand
		Stuurman->SetMaterial(I, Model->GetMaterial(Nr));
	}
	TekenStuurman(true);
}

void AVletPawn::TekenStuurman(bool bEersteKeer)
{
	if (!bEersteKeer && (!Spel->stuurman_nieuw() || FVector::Dist(Camera->GetComponentLocation(), Wortel->GetComponentLocation()) > VER)) return;
	const vletspel::Stuurman& M = Spel->stuurman();
	const float* P = M.punten().data();
	const float* N = M.normalen().data();
	const float* U = M.uv().data();
	const int32_t* H = M.driehoeken().data();
	for (int32 I = 0; I < static_cast<int32>(M.delen.size()); I++)
	{
		const int32 Aantal = M.delen[I].punten, Hoeken = M.delen[I].hoeken;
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
			Stuurman->UpdateMeshSection(I, Punten, Normalen, Uv, TArray<FColor>(), TArray<FProcMeshTangent>());
			continue;
		}
		Uv.Reserve(Aantal);
		for (int32 K = 0; K < Aantal; K++, U += 2) Uv.Add(FVector2D(U[0], U[1]));
		TArray<int32> Driehoeken;
		Driehoeken.Reserve(Hoeken);
		for (int32 K = 0; K + 2 < Hoeken; K += 3) Driehoeken.Append({ H[K], H[K + 2], H[K + 1] });      // Unreal telt de hoeken andersom
		H += Hoeken;
		Stuurman->CreateMeshSection(I, Punten, Driehoeken, Normalen, Uv, TArray<FColor>(), TArray<FProcMeshTangent>(), false);
	}
}
