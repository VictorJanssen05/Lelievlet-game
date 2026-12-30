// De zeilen van zeeschouw Aphrodite tekenen. Hoe het doek staat rekent de zeilkern uit (spel/zeilbeeld.cpp); giek, gaffel en zwaarden zijn gewone delen (VletMotorboot.cpp).
#include "VletPawn.h"

#include "Camera/CameraComponent.h"
#include "Materials/MaterialInterface.h"
#include "ProceduralMeshComponent.h"
#include "VletHulp.h"

namespace
{
	constexpr double SCHADUW = 8000.0;                     // cm
	constexpr double HALF = 10000.0, KWART = 25000.0;      // cm: vanaf hier krijgt het doek een op de twee en een op de vier beelden een nieuwe vorm

	void Vul(const vletspel::ZeilDoek& Z, int32 Kant, TArray<FVector>& Punten, TArray<FVector>& Normalen)
	{
		const int32 N = static_cast<int32>(Z.punten.size());
		Punten.Reserve(N);
		Normalen.Reserve(N);
		for (int32 I = 0; I < N; I++)
		{
			Punten.Add(Plek(Z.punten[I]));
			Normalen.Add(Richting(Z.normalen[I]) * (Kant == 0 ? 1.0 : -1.0));
		}
	}

	/// Het materiaal is maar van een kant te zien; de andere kant is hetzelfde doek met de hoeken andersom.
	std::vector<int32_t> Hoeken(const vletspel::ZeilDoek& Z, int32 Kant)
	{
		std::vector<int32_t> D = *Z.driehoeken;
		if (Kant == 1) for (size_t T = 0; T + 2 < D.size(); T += 3) std::swap(D[T + 1], D[T + 2]);
		return D;
	}

	void Begin(UProceduralMeshComponent* Doek, const vletspel::ZeilDoek& Z, int32 Kant)
	{
		TArray<FVector> Punten, Normalen;
		Vul(Z, Kant, Punten, Normalen);
		const std::vector<int32_t> D = Hoeken(Z, Kant);
		TArray<FVector2D> Uv;
		for (int32 I = 0; I < Punten.Num(); I++) Uv.Add(FVector2D((*Z.uv)[I * 2], (*Z.uv)[I * 2 + 1]));
		TArray<int32> Driehoeken;
		for (size_t T = 0; T + 2 < D.size(); T += 3) Driehoeken.Append({ D[T], D[T + 2], D[T + 1] });      // Unreal telt de hoeken andersom
		Doek->CreateMeshSection(0, Punten, Driehoeken, Normalen, Uv, TArray<FColor>(), Draadrichting(Punten, Normalen, *Z.uv, D), false);
	}
}

void AVletPawn::TekenDoeken(FMotorboot& Boot, const vletspel::MotorBeeld& M)
{
	const int32 Aantal = static_cast<int32>(M.doeken.size());
	const double Afstand = FVector::Dist(Camera->GetComponentLocation(), Boot.Wortel->GetComponentLocation());
	const int32 Om = Afstand > KWART ? 4 : Afstand > HALF ? 2 : 1;
	for (int32 I = 0; I < Aantal * 2; I++)
	{
		const vletspel::ZeilDoek& Z = M.doeken[I / 2];
		const int32 Kant = I % 2;
		const bool bNieuw = I >= Boot.Doeken.Num();
		if (bNieuw)
		{
			if (Z.punten.empty()) return;
			UProceduralMeshComponent* Doek = MaakDoek(1, Kant, Boot.Wortel);
			const TCHAR* Naam = Kant == 0 ? TEXT("/Game/Plas/materialen/M_zeil_aphrodite_bb.M_zeil_aphrodite_bb") : TEXT("/Game/Plas/materialen/M_zeil_aphrodite_sb.M_zeil_aphrodite_sb");
			Doek->SetMaterial(0, LoadObject<UMaterialInterface>(nullptr, Naam));
			Begin(Doek, Z, Kant);
			Boot.Doeken.Add(Doek);
		}
		UProceduralMeshComponent* Doek = Boot.Doeken[I];
		const bool bWeg = !Doek->GetVisibleFlag();
		if (bWeg == Z.zichtbaar) Doek->SetVisibility(Z.zichtbaar);
		if (!Z.zichtbaar || bNieuw) continue;
		if (Kant == 0) SchaduwDichtbij(Doek, Afstand, SCHADUW);
		if (!bWeg && (GFrameCounter + I / 2) % Om != 0) continue;
		TArray<FVector> Punten, Normalen;
		Vul(Z, Kant, Punten, Normalen);
		ZetDoek(Doek, Punten, Normalen, TArray<FColor>(), Draadrichting(Punten, Normalen, *Z.uv, Hoeken(Z, Kant)), Om > 1 || bWeg);
	}
}
