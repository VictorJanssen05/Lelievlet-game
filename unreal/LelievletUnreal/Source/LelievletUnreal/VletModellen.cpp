// De losse delen van de boot, de lijnen en het zeildoek neerzetten.
#include "VletPawn.h"

#include "Camera/CameraComponent.h"
#include "Components/StaticMeshComponent.h"
#include "Engine/StaticMesh.h"
#include "Materials/MaterialInterface.h"
#include "ProceduralMeshComponent.h"
#include "VletHulp.h"

UStaticMeshComponent* AVletPawn::MaakModel(const TCHAR* Naam, bool bSchaduw)
{
	UStaticMesh* Model = LoadObject<UStaticMesh>(nullptr, *FString::Printf(TEXT("/Game/Plas/vlet/%s.%s"), Naam, Naam));
	if (!Model)
	{
		FoutTekst = FString::Printf(TEXT("Model '%s' ontbreekt. Open het project eerst een keer in de Unreal Editor, dan wordt de plas gebouwd."), Naam);
		UE_LOG(LogVlet, Error, TEXT("%s"), *FoutTekst);
	}
	UStaticMeshComponent* Deel = NewObject<UStaticMeshComponent>(this);
	Deel->SetMobility(EComponentMobility::Movable);
	Deel->SetStaticMesh(Model);
	Deel->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	Deel->SetCastShadow(bSchaduw);
	Deel->SetupAttachment(Wortel);
	Deel->RegisterComponent();
	return Deel;
}

void AVletPawn::MaakZeilen()
{
	const TCHAR* ZeilNaam[2] = { TEXT("groot"), TEXT("fok") };
	const TCHAR* KantNaam[2] = { TEXT("bb"), TEXT("sb") };
	for (int32 I = 0; I < 4; I++)
	{
		UProceduralMeshComponent* Doek = NewObject<UProceduralMeshComponent>(this);
		Doek->SetMobility(EComponentMobility::Movable);
		Doek->SetCollisionEnabled(ECollisionEnabled::NoCollision);
		// de twee kanten liggen op elkaar; alleen de ene geeft schaduw, anders komt er geen licht door het doek
		Doek->SetCastShadow(I % 2 == 0);
		Doek->bCastShadowAsTwoSided = true;
		Doek->SetupAttachment(Wortel);
		Doek->RegisterComponent();
		const FString Naam = FString::Printf(TEXT("M_zeil_%s_%s"), ZeilNaam[I / 2], KantNaam[I % 2]);
		Doek->SetMaterial(0, LoadObject<UMaterialInterface>(nullptr, *FString::Printf(TEXT("/Game/Plas/materialen/%s.%s"), *Naam, *Naam)));
		Zeilen.Add(Doek);
	}
}

void AVletPawn::Teken()
{
	Wortel->SetWorldTransform(Omzetten(Spel->boot()));
	for (int32 I = 0; I < Delen.Num(); I++)
	{
		const vletspel::Houding H = Spel->deel(static_cast<vletspel::Deel>(I));
		Delen[I]->SetVisibility(H.zichtbaar);
		if (H.zichtbaar) Delen[I]->SetRelativeTransform(Omzetten(H));
	}
	for (int32 I = 0; I < Lijnen.Num(); I++)
	{
		const vletspel::Houding& H = Spel->lijnen()[I];
		Lijnen[I]->SetVisibility(H.zichtbaar);
		if (!H.zichtbaar) continue;
		// een lijn blijft minstens ongeveer een beeldpunt breed, anders valt hij in de verte in streepjes uiteen
		FTransform T = Omzetten(H);
		const double Ver = FVector::Dist(Camera->GetComponentLocation(), Wortel->GetComponentLocation()) * 0.01;
		const double Dik = FMath::Max(1.0, Ver * 0.0008 / FMath::Max(T.GetScale3D().X, 0.0001));
		T.SetScale3D(T.GetScale3D() * FVector(Dik, Dik, 1.0));
		Lijnen[I]->SetRelativeTransform(T);
	}
	for (int32 Nr = 0; Nr < 2; Nr++) TekenZeil(Nr, false);
	TekenStuurman(false);
	TekenWater();
}

void AVletPawn::TekenZeil(int32 Nr, bool bEersteKeer)
{
	const vletspel::Zeil& Z = Spel->zeil(Nr);
	const vletspel::ZeilVorm& Vorm = Spel->zeilvorm(Nr);
	const int32 N = static_cast<int32>(Z.punten.size());
	for (int32 Kant = 0; Kant < 2; Kant++)
	{
		TArray<FVector> Punten, Normalen;
		TArray<FVector2D> Uv;
		Punten.Reserve(N);
		Normalen.Reserve(N);
		const std::vector<float>& U = Kant == 0 ? Vorm.uv_bb : Vorm.uv_sb;
		for (int32 I = 0; I < N; I++)
		{
			Punten.Add(Plek(Z.punten[I]));
			Normalen.Add(Richting(Z.normalen[I]) * (Kant == 0 ? 1.0 : -1.0));
		}
		UProceduralMeshComponent* Doek = Zeilen[Nr * 2 + Kant];
		if (!bEersteKeer)
		{
			Doek->UpdateMeshSection(0, Punten, Normalen, Uv, TArray<FColor>(), TArray<FProcMeshTangent>());
			continue;
		}
		for (int32 I = 0; I < N; I++) Uv.Add(FVector2D(U[I * 2], U[I * 2 + 1]));
		TArray<int32> Driehoeken;
		const std::vector<int32_t>& D = Kant == 0 ? Vorm.driehoeken_bb : Vorm.driehoeken_sb;
		for (size_t T = 0; T + 2 < D.size(); T += 3)      // Unreal telt de hoeken andersom
		{
			Driehoeken.Add(D[T]);
			Driehoeken.Add(D[T + 2]);
			Driehoeken.Add(D[T + 1]);
		}
		Doek->CreateMeshSection(0, Punten, Driehoeken, Normalen, Uv, TArray<FColor>(), TArray<FProcMeshTangent>(), false);
	}
}
