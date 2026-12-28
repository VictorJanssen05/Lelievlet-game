// Meten waar de tijd heen gaat: -zonder= zet onderdelen uit, en welke modellen zonder Nanite een schaduw maken.
#include "Algo/Sort.h"
#include "Components/InstancedStaticMeshComponent.h"
#include "Components/StaticMeshComponent.h"
#include "Engine/StaticMesh.h"
#include "EngineUtils.h"
#include "GameFramework/Actor.h"
#include "Misc/CommandLine.h"
#include "Misc/Parse.h"
#include "VletHulp.h"

namespace
{
	TArray<FString> NuUit;      // van ZonderNu
}

/// Tijdens het spel onderdelen uitzetten, met komma's ertussen; leeg zet ze weer aan (VletFpsProef.cpp).
void vletunreal::ZonderNu(const FString& Onderdelen)
{
	NuUit.Reset();
	Onderdelen.ParseIntoArray(NuUit, TEXT(","));
}

/// Bijvoorbeeld -zonder=spetters,schroef. Mogelijk: spetters, strepen, schroef, hekgolf, rompen, boten (het deinen van wat afgemeerd ligt), vlaggen, zwanen, groei en mensen (hun houding) en skelet (de mensen op de oude manier).
bool vletunreal::Zonder(const TCHAR* Onderdeel)
{
	static const TArray<FString> Uit = []()
	{
		FString Alles;
		TArray<FString> Lijst;
		FParse::Value(FCommandLine::Get(), TEXT("-zonder="), Alles, false);      // false: de komma hoort erbij
		Alles.ParseIntoArray(Lijst, TEXT(","));
		return Lijst;
	}();
	return Uit.Contains(Onderdeel) || NuUit.Contains(Onderdeel);
}

/// Verschuift alleen als je het op deze afstand kunt zien, ongeveer een derde beeldpunt. Elke verschuiving laat Unreal de schaduw opnieuw tekenen.
void vletunreal::ZetAlsTeZien(USceneComponent* Deel, const FTransform& Nu, const FVector& Oog)
{
	constexpr double LENGTE = 300.0;      // cm van het midden tot de punt van een boot
	const FTransform& Was = Deel->GetComponentTransform();
	const double Klein = FVector::Dist(Oog, Nu.GetLocation()) * 0.0003;
	if (FVector::Dist(Was.GetLocation(), Nu.GetLocation()) + Was.GetRotation().AngularDistance(Nu.GetRotation()) * LENGTE > Klein) Deel->SetWorldTransform(Nu);
}

/// Modellen zonder Nanite die een schaduw maken, de grootste eerst. Van zulke modellen kan Unreal er maar weinig aan ("Non-Nanite Marking Job Queue overflow").
FString vletunreal::SchaduwLijst(const UWorld* Wereld)
{
	struct FSoort { FString Naam; int32 Aantal = 0; double Straal = 0.0; };
	TMap<FString, FSoort> Soorten;
	int32 Totaal = 0;
	for (TActorIterator<AActor> Actor(Wereld); Actor; ++Actor)
	{
		TInlineComponentArray<UPrimitiveComponent*> Delen(*Actor);
		for (const UPrimitiveComponent* Deel : Delen)
		{
			if (!Deel->CastShadow || !Deel->IsVisible() || !Deel->IsRegistered()) continue;
			FString Naam = Deel->GetClass()->GetName();
			int32 Aantal = 1;
			if (const UStaticMeshComponent* Model = Cast<UStaticMeshComponent>(Deel))
			{
				const UStaticMesh* Vorm = Model->GetStaticMesh();
				if (!Vorm || Vorm->HasValidNaniteData()) continue;
				Naam = Vorm->GetName();
				if (const UInstancedStaticMeshComponent* Veel = Cast<UInstancedStaticMeshComponent>(Deel)) Aantal = Veel->GetInstanceCount();
			}
			FSoort& S = Soorten.FindOrAdd(Naam);
			S.Naam = Naam;
			S.Aantal += Aantal;
			S.Straal = FMath::Max(S.Straal, static_cast<double>(Deel->Bounds.SphereRadius) * 0.01);
			Totaal += Aantal;
		}
	}
	TArray<FSoort> Lijst;
	Soorten.GenerateValueArray(Lijst);
	Algo::Sort(Lijst, [](const FSoort& A, const FSoort& B) { return A.Straal * A.Aantal > B.Straal * B.Aantal; });
	FString Uit = FString::Printf(TEXT("schaduw zonder Nanite: %d stuks\n"), Totaal);
	for (const FSoort& S : Lijst) Uit += FString::Printf(TEXT("  %s: %d keer, straal %.1f m\n"), *S.Naam, S.Aantal, S.Straal);
	return Uit;
}
