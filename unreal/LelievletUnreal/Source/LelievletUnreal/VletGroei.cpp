// Zet planten neer in vakken rond de camera: een vak tegelijk, uitgerekend op een andere draad.
#include "VletGroei.h"

#include "Async/Async.h"
#include "Components/InstancedStaticMeshComponent.h"
#include "Engine/StaticMesh.h"
#include "Engine/Texture2D.h"
#include "Materials/MaterialInstanceDynamic.h"
#include "VletHulp.h"
#include "../../../zeilkern/spel/gebied.h"

using namespace vletspel;

namespace
{
	/// m, per kwaliteit (laag, midden, hoog): tot hoe ver een laag te zien is. Zoals de niveaus in scripts/core/beeld_lijst.gd.
	constexpr double VER[3][GROEI_LAGEN] = { { 80.0, 0.0, 0.0, 70.0 }, { 180.0, 50.0, 24.0, 160.0 }, { 260.0, 80.0, 45.0, 200.0 } };
	constexpr double GRAS_DEEL = 0.4;      // gras en bloemen aan de oever tot dit deel van de afstand
	constexpr double EXTRA = 12.0;         // m verder weg gaat een vak weer weg
	constexpr double HOOG = 80.0;          // m boven de grond zie je het kleine groen niet meer

	GroeiLaag LaagVan(int32 Soort) { return Soort == planten::WEIDE || Soort == planten::KORT ? WEI : Soort <= planten::LELIE ? OEVER : Soort >= planten::GAZON ? GRASVELD : KRUIDEN; }

	FTransform Omzetten(const Plant& P)
	{
		// oost, zuid, omhoog; op een helling staat het gazon scheef mee
		const FVector Op = FVector(-P.helling_x, -P.helling_z, 1.0).GetSafeNormal();
		const FQuat Draai = FQuat::FindBetweenNormals(FVector::UpVector, Op) * FQuat(FVector::UpVector, -P.draai);
		return FTransform(Draai, FVector(P.x, P.z, P.y) * 100.0, FVector(P.breed, P.breed, P.hoog));
	}
}

AVletGroei::AVletGroei()
{
	RootComponent = CreateDefaultSubobject<USceneComponent>(TEXT("Wortel"));
	RootComponent->SetMobility(EComponentMobility::Movable);
}

void AVletGroei::Begin(const Groei& InKern, int32 Gebied)
{
	Kern = &InKern;
	const FString Map = UTF8_TO_TCHAR(GEBIEDEN[Gebied].map);      // leeg op de plas: die kaart zit al in het materiaal
	UTexture2D* Tint = Map.IsEmpty() ? nullptr : LoadObject<UTexture2D>(nullptr, *FString::Printf(TEXT("/Game/Plas/plaatjes/%s_tint.%s_tint"), *Map, *Map));
	Soorten.SetNum(GROEI_SOORTEN);
	for (int32 I = 0; I < GROEI_SOORTEN; I++)
	{
		const FString Naam = FString(TEXT("groei_")) + UTF8_TO_TCHAR(GROEI_NAAM[I]);
		FGroeiSoort& S = Soorten[I];
		S.Model = LoadObject<UStaticMesh>(nullptr, *FString::Printf(TEXT("/Game/Plas/vlet/%s.%s"), *Naam, *Naam));
		if (!S.Model)
		{
			UE_LOG(LogVlet, Warning, TEXT("Plant %s ontbreekt"), *Naam);
			continue;
		}
		for (int32 K = 0; K < S.Model->GetStaticMaterials().Num(); K++)
		{
			UMaterialInstanceDynamic* V = UMaterialInstanceDynamic::Create(S.Model->GetMaterial(K), this);
			V->SetScalarParameterValue(TEXT("Kaart"), !InKern.heeft_gras() ? 0.0f : Tint ? 2.0f : 1.0f);      // het gras krijgt de kleur van de grond
			if (Tint) V->SetTextureParameterValue(TEXT("Tint"), Tint);
			S.Verf.Add(V);
		}
	}
}

void AVletGroei::ZetVer(int32 Kwaliteit)
{
	Stand = Kwaliteit;
	for (int32 I = 0; I < GROEI_SOORTEN; I++)
	{
		const double Ver = VER[Kwaliteit][LaagVan(I)] * (I >= planten::GRAS && I <= planten::WIT ? GRAS_DEEL : 1.0);
		for (UMaterialInstanceDynamic* V : Soorten[I].Verf) V->SetScalarParameterValue(TEXT("Ver"), FMath::Max(Ver, 1.0));      // aan de rand zakt het weg in de grond
	}
}

UInstancedStaticMeshComponent* AVletGroei::Groep(int32 Soort)
{
	FGroeiSoort& S = Soorten[Soort];
	if (!S.Vrij.IsEmpty()) return S.Vrij.Pop();
	UInstancedStaticMeshComponent* G = NewObject<UInstancedStaticMeshComponent>(this);
	G->SetMobility(EComponentMobility::Movable);
	G->SetStaticMesh(S.Model);
	for (int32 K = 0; K < S.Verf.Num(); K++) G->SetMaterial(K, S.Verf[K]);
	G->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	G->SetCastShadow(false);      // schaduw maakt het riet veel te zwaar
	G->SetAffectDistanceFieldLighting(false);
	G->bAffectDynamicIndirectLighting = false;
	G->bDisableCollision = true;
	G->SetupAttachment(RootComponent);
	G->RegisterComponent();
	return G;
}

void AVletGroei::Hang(const FOogst& Oogst)
{
	FGroeiVak& V = Vakken.AddDefaulted_GetRef();
	V.Laag = BezigLaag;
	V.Plek = BezigPlek;
	for (int32 I = 0; I < GROEI_SOORTEN; I++)
	{
		if (Oogst.Planten[I].IsEmpty() || !Soorten[I].Model) continue;
		UInstancedStaticMeshComponent* G = Groep(I);
		G->AddInstances(Oogst.Planten[I], false, false);
		G->SetVisibility(true);
		V.Groepen.Add(G);
		V.Soorten.Add(I);
	}
}

void AVletGroei::Ruim(int32 Nr)
{
	FGroeiVak& V = Vakken[Nr];
	for (int32 I = 0; I < V.Groepen.Num(); I++)
	{
		V.Groepen[I]->ClearInstances();
		V.Groepen[I]->SetVisibility(false);
		Soorten[V.Soorten[I]].Vrij.Add(V.Groepen[I]);
	}
	Vakken.RemoveAtSwap(Nr);
}

void AVletGroei::Volg(const FVector& Oog, int32 Kwaliteit)
{
	if (!Kern) return;
	if (Kwaliteit != Stand) ZetVer(FMath::Clamp(Kwaliteit, 0, 2));
	const double X = Oog.X * 0.01, Z = Oog.Y * 0.01;
	double Ver[GROEI_LAGEN];
	for (int32 L = 0; L < GROEI_LAGEN; L++) Ver[L] = L != OEVER && Oog.Z * 0.01 > HOOG ? 0.0 : VER[Stand][L];
	if (Bezig.IsValid())
	{
		if (!Bezig.IsReady()) return;
		Hang(*Bezig.Get());
		Bezig = TFuture<TSharedPtr<FOogst>>();
		return;      // hooguit een ding per beeld
	}
	for (int32 I = Vakken.Num() - 1; I >= 0; I--)
	{
		const FGroeiVak& V = Vakken[I];
		const double D = Groei::afstand(static_cast<GroeiLaag>(V.Laag), V.Plek.X, V.Plek.Y, X, Z);
		if (Ver[V.Laag] > 0.0 && D <= Ver[V.Laag] + EXTRA) continue;
		Ruim(I);
		return;
	}
	for (int32 L = 0; L < GROEI_LAGEN; L++)
	{
		const GroeiLaag Laag = static_cast<GroeiLaag>(L);
		const auto Al = [&](int I, int J) { return Vakken.ContainsByPredicate([&](const FGroeiVak& V) { return V.Laag == L && V.Plek.X == I && V.Plek.Y == J; }); };
		int I = 0, J = 0;
		if (Ver[L] <= 0.0 || !Kern->volgende(Laag, X, Z, Ver[L], Al, I, J)) continue;
		BezigLaag = L;
		BezigPlek = FIntPoint(I, J);
		Bezig = Async(EAsyncExecution::ThreadPool, [K = Kern, Laag, I, J]
		{
			Vakplanten Planten;
			K->vak(Laag, I, J, Planten);
			TSharedPtr<FOogst> Oogst = MakeShared<FOogst>();
			for (int32 S = 0; S < GROEI_SOORTEN; S++)
			{
				Oogst->Planten[S].Reserve(static_cast<int32>(Planten[S].size()));
				for (const Plant& P : Planten[S]) Oogst->Planten[S].Add(Omzetten(P));
			}
			return Oogst;
		});
		return;
	}
}

void AVletGroei::Klaar()
{
	if (Bezig.IsValid()) Bezig.Wait();
	Bezig = TFuture<TSharedPtr<FOogst>>();
	Kern = nullptr;
}

void AVletGroei::EndPlay(const EEndPlayReason::Type Reden)
{
	Klaar();
	Super::EndPlay(Reden);
}
