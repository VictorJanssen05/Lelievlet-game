// Zie VletVlaggen.h.
#include "VletVlaggen.h"

#include "Materials/MaterialInterface.h"
#include "ProceduralMeshComponent.h"
#include "VletHulp.h"

namespace
{
	constexpr int32 NU = vletspel::VlagBeeld::NU, NV = vletspel::VlagBeeld::NV;
	constexpr double VER = 90000.0;      // cm: verder weg is een vlag kleiner dan een paar beeldpunten en mag hij stilhangen
	constexpr double SCHADUW = 6000.0;   // cm
	constexpr double HALF = 10000.0, KWART = 25000.0;      // cm: vanaf hier een op de twee en een op de vier beelden; een vlag is daar nog maar een paar honderdste van het beeld

	void Vul(const vletspel::VlagBeeld& Vlag, const FVector& Begin, TArray<FVector>& Punten, TArray<FVector>& Normalen, TArray<FProcMeshTangent>& Draden)
	{
		const int32 N = static_cast<int32>(Vlag.punten.size());
		Punten.Reserve(N);
		Normalen.Reserve(N);
		Draden.Reserve(N);
		for (int32 I = 0; I < N; I++)
		{
			Punten.Add(Plek(Vlag.punten[I]) - Begin);
			Normalen.Add(Richting(Vlag.normalen[I]));
		}
		for (int32 I = 0; I < N; I++)
		{
			const int32 K = I % (NU + 1);
			const FVector X = (Punten[K < NU ? I + 1 : I] - Punten[K < NU ? I : I - 1]).GetSafeNormal();
			const FVector Omlaag = I + NU + 1 < N ? Punten[I + NU + 1] - Punten[I] : Punten[I] - Punten[I - NU - 1];
			Draden.Emplace(X, FVector::DotProduct(FVector::CrossProduct(Normalen[I], X), Omlaag) < 0.0);
		}
	}
}

AVletVlaggen::AVletVlaggen()
{
	RootComponent = CreateDefaultSubobject<USceneComponent>(TEXT("Wortel"));
}

UProceduralMeshComponent* AVletVlaggen::Maak(const vletspel::VlagBeeld& Vlag)
{
	UProceduralMeshComponent* Doek = NewObject<UProceduralMeshComponent>(this);
	Doek->SetMobility(EComponentMobility::Movable);
	Doek->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	Doek->bCastShadowAsTwoSided = true;
	Doek->SetupAttachment(RootComponent);
	Doek->RegisterComponent();
	const FString Naam = FString::Printf(TEXT("M_vlag_%s"), UTF8_TO_TCHAR(Vlag.soort));
	Doek->SetMaterial(0, LoadObject<UMaterialInterface>(nullptr, *FString::Printf(TEXT("/Game/Plas/materialen/%s.%s"), *Naam, *Naam)));
	TArray<FVector2D> Uv;
	TArray<int32> Driehoeken;
	for (int32 J = 0; J <= NV; J++)
	{
		for (int32 I = 0; I <= NU; I++)
		{
			Uv.Add(FVector2D(static_cast<double>(I) / NU, static_cast<double>(J) / NV));
			if (I == NU || J == NV) continue;
			const int32 A = J * (NU + 1) + I, B = A + NU + 1;
			Driehoeken.Append({ A, A + 1, B, A + 1, B + 1, B });      // de voorkant is de kant waar de normaal heen wijst
		}
	}
	const FVector Begin = Plek(Vlag.punten[0]);
	TArray<FVector> Punten, Normalen;
	TArray<FProcMeshTangent> Draden;
	Vul(Vlag, Begin, Punten, Normalen, Draden);
	Doek->SetWorldLocation(Begin);
	Doek->CreateMeshSection(0, Punten, Driehoeken, Normalen, Uv, TArray<FColor>(), Draden, false);
	return Doek;
}

void AVletVlaggen::Volg(const std::vector<vletspel::VlagBeeld>& Vlaggen, const FVector& Oog)
{
	Doeken.SetNum(static_cast<int32>(Vlaggen.size()));
	for (int32 Nr = 0; Nr < Doeken.Num(); Nr++)
	{
		const vletspel::VlagBeeld& Vlag = Vlaggen[Nr];
		const bool bEr = Vlag.zichtbaar && !Vlag.punten.empty();
		if (Doeken[Nr]) Doeken[Nr]->SetVisibility(bEr);
		if (!bEr) continue;
		if (!Doeken[Nr])
		{
			Doeken[Nr] = Maak(Vlag);
			continue;
		}
		const FVector Begin = Plek(Vlag.punten[0]);      // de punten staan ten opzichte van de stok: ver van het midden van de kaart blijft het dan precies
		const double Afstand = FVector::Dist(Oog, Begin);
		const bool bVer = Afstand > VER;
		SchaduwDichtbij(Doeken[Nr], Afstand, SCHADUW);
		if (bVer && !DoekBeweegt(Doeken[Nr])) continue;
		const int32 Om = Afstand > KWART ? 4 : Afstand > HALF ? 2 : 1;
		if ((GFrameCounter + Nr) % Om != 0) continue;      // de vlaggen om de beurt
		TArray<FVector> Punten, Normalen;
		TArray<FProcMeshTangent> Draden;
		Vul(Vlag, Begin, Punten, Normalen, Draden);
		Doeken[Nr]->SetWorldLocation(Begin);
		ZetDoek(Doeken[Nr], Punten, Normalen, TArray<FColor>(), Draden, bVer || Om > 1);
	}
}
