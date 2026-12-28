// Doek dat elk beeld een andere vorm krijgt (zeilen en vlaggen): de nieuwe punten, en waar ze in het vorige beeld waren.
#include "ProceduralMeshComponent.h"
#include "VletHulp.h"

/// Geeft het doek zijn nieuwe vorm. In uv 1 en 2 komt het stukje terug naar het vorige beeld (doekbeweging in plas/zeildoek.py).
/// Uv: alleen als er een ander stuk van het plaatje op komt (reven). bStil: het doek krijgt hierna een tijd geen nieuwe vorm, dus staat het voor Unreal stil.
void vletunreal::ZetDoek(UProceduralMeshComponent* Doek, const TArray<FVector>& Punten, const TArray<FVector>& Normalen, const TArray<FColor>& Kleuren, const TArray<FProcMeshTangent>& Draden, bool bStil, const TArray<FVector2D>& Uv)
{
	constexpr double SPRONG = 60.0;      // cm in een beeld: dan is de boot verplaatst of het zeil gewisseld, geen beweging
	const FProcMeshSection* Oud = Doek->GetProcMeshSection(0);
	if (!Oud) return;
	const int32 N = Punten.Num();
	TArray<FVector2D> Vlak, Diep;
	Vlak.Init(FVector2D::ZeroVector, N);
	Diep.Init(FVector2D::ZeroVector, N);
	if (!bStil && Oud->ProcVertexBuffer.Num() == N)
	{
		for (int32 I = 0; I < N; I++)
		{
			const FVector Terug = Oud->ProcVertexBuffer[I].Position - Punten[I];
			if (Terug.SizeSquared() > SPRONG * SPRONG) continue;
			Vlak[I] = FVector2D(Terug.X, Terug.Y);
			Diep[I] = FVector2D(Terug.Z, 0.0);
		}
	}
	const TArray<FVector2D> Zelfde;      // leeg: blijft zoals het was
	Doek->UpdateMeshSection(0, Punten, Normalen, Uv, Vlak, Diep, Zelfde, Kleuren, Draden);
}

/// Staat er nog een beweging in van het vorige beeld?
bool vletunreal::DoekBeweegt(UProceduralMeshComponent* Doek)
{
	const FProcMeshSection* Nu = Doek->GetProcMeshSection(0);
	return Nu && Nu->ProcVertexBuffer.ContainsByPredicate([](const FProcMeshVertex& P) { return !P.UV1.IsZero() || !P.UV2.IsZero(); });
}

/// Alleen schaduw tot een afstand (cm): van doek dat elk beeld verandert is de schaduw duur, en van ver zie je hem niet. Uit gaat hij pas
/// een kwart verder, anders knippert hij als je op de grens vaart.
void vletunreal::SchaduwDichtbij(UProceduralMeshComponent* Doek, double Afstand, double Tot)
{
	const bool bSchaduw = Afstand < (Doek->CastShadow ? Tot * 1.25 : Tot);
	if (bSchaduw != static_cast<bool>(Doek->CastShadow)) Doek->SetCastShadow(bSchaduw);
}
