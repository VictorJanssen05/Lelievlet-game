// De grootschoot en de fokkenschoot als een doorlopend rond touw, van het blok door de hand tot de vloer.
#include "VletPawn.h"

#include "Camera/CameraComponent.h"
#include "Engine/StaticMesh.h"
#include "ProceduralMeshComponent.h"
#include "VletHulp.h"

/// Een buis van zes kanten om de punten van elk touw, elk beeld opnieuw; het aantal punten blijft gelijk.
void AVletPawn::TekenSchoten()
{
	constexpr int32 ROND = 6;
	if (!Schoten)
	{
		Schoten = NewObject<UProceduralMeshComponent>(this);
		Schoten->SetMobility(EComponentMobility::Movable);
		Schoten->SetCollisionEnabled(ECollisionEnabled::NoCollision);
		Schoten->SetCastShadow(false);      // net als de andere lijnen
		Schoten->SetupAttachment(Wortel);
		Schoten->RegisterComponent();
		UMaterialInterface* Stof = LaadModel(TEXT("lijn"))->GetMaterial(0);      // hetzelfde touw als de andere lijnen
		for (int32 Nr = 0; Nr < 2; Nr++) Schoten->SetMaterial(Nr, Stof);
	}
	const double Ver = FVector::Dist(Camera->GetComponentLocation(), Wortel->GetComponentLocation());
	for (int32 Nr = 0; Nr < 2; Nr++)
	{
		const vletspel::Touw& Touw = Spel->schoot(Nr);
		const int32 N = static_cast<int32>(Touw.punten.size());
		const bool bEr = Touw.zichtbaar && N > 1 && Ver < 6000.0;
		if (Schoten->IsMeshSectionVisible(Nr) != bEr) Schoten->SetMeshSectionVisible(Nr, bEr);
		if (!bEr) continue;
		const double Dik = FMath::Max(Touw.r * 100.0, Ver * 0.0004);      // minstens ongeveer een beeldpunt breed
		TArray<FVector> Punten, Normalen;
		Punten.Reserve(N * ROND);
		Normalen.Reserve(N * ROND);
		FVector Op(0.0, 0.0, 1.0);
		for (int32 I = 0; I < N; I++)
		{
			const FVector Langs = (Plek(Touw.punten[FMath::Min(I + 1, N - 1)]) - Plek(Touw.punten[FMath::Max(I - 1, 0)])).GetSafeNormal();
			// draai de buis zo weinig mogelijk van punt tot punt, anders zitten er wringers in
			Op = Op - Langs * FVector::DotProduct(Op, Langs);
			if (!Op.Normalize(0.01)) Op = FVector::CrossProduct(Langs, FMath::Abs(Langs.X) < 0.9 ? FVector::ForwardVector : FVector::RightVector).GetSafeNormal();
			const FVector Opzij = FVector::CrossProduct(Langs, Op);
			for (int32 K = 0; K < ROND; K++)
			{
				const double Hoek = 2.0 * UE_DOUBLE_PI * K / ROND;
				Normalen.Add(Op * FMath::Cos(Hoek) + Opzij * FMath::Sin(Hoek));
				Punten.Add(Plek(Touw.punten[I]) + Normalen.Last() * Dik);
			}
		}
		const FProcMeshSection* Was = Schoten->GetProcMeshSection(Nr);
		if (Was && Was->ProcVertexBuffer.Num() == Punten.Num())
		{
			Schoten->UpdateMeshSection(Nr, Punten, Normalen, TArray<FVector2D>(), TArray<FColor>(), TArray<FProcMeshTangent>());
			continue;
		}
		TArray<int32> Driehoeken;
		for (int32 I = 0; I + 1 < N; I++)
		{
			for (int32 K = 0; K < ROND; K++)
			{
				const int32 A = I * ROND + K, B = I * ROND + (K + 1) % ROND, C = A + ROND, D = B + ROND;
				Driehoeken.Append({ A, C, B, C, D, B });
			}
		}
		Schoten->CreateMeshSection(Nr, Punten, Driehoeken, Normalen, TArray<FVector2D>(), TArray<FColor>(), TArray<FProcMeshTangent>(), false);
	}
}
