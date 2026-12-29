// De losse delen van de boot, de lijnen en het zeildoek neerzetten.
#include "VletPawn.h"

#include "Camera/CameraComponent.h"
#include "Components/StaticMeshComponent.h"
#include "Engine/StaticMesh.h"
#include "Materials/MaterialInterface.h"
#include "ProceduralMeshComponent.h"
#include "VletHulp.h"

namespace
{
	/// Welke kant het plaatje op loopt in elk punt van een doek; zonder dit staan naden en kreukels (de normaalkaart) scheef.
	TArray<FProcMeshTangent> Draadrichting(const TArray<FVector>& Punten, const TArray<FVector>& Normalen, const std::vector<float>& U, const std::vector<int32_t>& D)
	{
		TArray<FVector> Langs, Dwars;
		Langs.SetNumZeroed(Punten.Num());
		Dwars.SetNumZeroed(Punten.Num());
		for (size_t T = 0; T + 2 < D.size(); T += 3)
		{
			const int32 A = D[T], B = D[T + 1], C = D[T + 2];
			const double U1 = U[B * 2] - U[A * 2], V1 = U[B * 2 + 1] - U[A * 2 + 1], U2 = U[C * 2] - U[A * 2], V2 = U[C * 2 + 1] - U[A * 2 + 1];
			const double Vlak = U1 * V2 - U2 * V1;
			if (FMath::Abs(Vlak) < 1e-9) continue;
			const FVector E1 = Punten[B] - Punten[A], E2 = Punten[C] - Punten[A];
			const FVector Du = (E1 * V2 - E2 * V1) / Vlak, Dv = (E2 * U1 - E1 * U2) / Vlak;
			for (const int32 K : { A, B, C })
			{
				Langs[K] += Du;
				Dwars[K] += Dv;
			}
		}
		TArray<FProcMeshTangent> Uit;
		Uit.Reserve(Punten.Num());
		for (int32 I = 0; I < Punten.Num(); I++)
		{
			const FVector X = (Langs[I] - Normalen[I] * FVector::DotProduct(Langs[I], Normalen[I])).GetSafeNormal(UE_SMALL_NUMBER, FVector::ForwardVector);
			Uit.Emplace(X, FVector::DotProduct(FVector::CrossProduct(Normalen[I], X), Dwars[I]) < 0.0);
		}
		return Uit;
	}
}

UStaticMesh* AVletPawn::LaadModel(const FString& Naam)
{
	UStaticMesh* Model = LoadObject<UStaticMesh>(nullptr, *FString::Printf(TEXT("/Game/Plas/vlet/%s.%s"), *Naam, *Naam));
	if (!Model)
	{
		const FString Tekst = FString::Printf(TEXT("Model '%s' ontbreekt. Open het project eerst een keer in de Unreal Editor, dan wordt de plas gebouwd."), *Naam);
		UE_LOG(LogVlet, Error, TEXT("%s"), *Tekst);
#if !UE_BUILD_SHIPPING
		FoutTekst = Tekst;      // spelers hebben niets aan deze regel in beeld
#endif
	}
	return Model;
}

UStaticMeshComponent* AVletPawn::MaakModel(const TCHAR* Naam, bool bSchaduw)
{
	UStaticMeshComponent* Deel = NewObject<UStaticMeshComponent>(this);
	Deel->SetMobility(EComponentMobility::Movable);
	Deel->SetStaticMesh(LaadModel(Naam));
	Deel->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	Deel->SetCastShadow(bSchaduw);
	Deel->SetupAttachment(Wortel);
	Deel->RegisterComponent();
	return Deel;
}

/// Het doek van een kant van een zeil: Nr 0 grootzeil, 1 fok; Kant 0 bakboord, 1 stuurboord.
UProceduralMeshComponent* AVletPawn::MaakDoek(int32 Nr, int32 Kant, USceneComponent* Ouder)
{
	UProceduralMeshComponent* Doek = NewObject<UProceduralMeshComponent>(this);
	Doek->SetMobility(EComponentMobility::Movable);
	Doek->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	// de twee kanten liggen op elkaar; alleen de ene geeft schaduw, anders komt er geen licht door het doek
	Doek->SetCastShadow(Kant == 0);
	Doek->bCastShadowAsTwoSided = true;
	Doek->SetupAttachment(Ouder);
	Doek->RegisterComponent();
	const FString Naam = FString::Printf(TEXT("M_zeil_%s_%s"), Nr == 0 ? TEXT("groot") : TEXT("fok"), Kant == 0 ? TEXT("bb") : TEXT("sb"));
	Doek->SetMaterial(0, LoadObject<UMaterialInterface>(nullptr, *FString::Printf(TEXT("/Game/Plas/materialen/%s.%s"), *Naam, *Naam)));
	return Doek;
}

void AVletPawn::MaakZeilen()
{
	for (int32 I = 0; I < 4; I++) Zeilen.Add(MaakDoek(I / 2, I % 2, Wortel));
}

void AVletPawn::Teken()
{
	VolgBoot();
	Wortel->SetWorldTransform(Omzetten(Spel->boot()));
	for (int32 I = 0; I < Delen.Num(); I++)
	{
		const vletspel::Houding H = Spel->deel(static_cast<vletspel::Deel>(I));
		const bool bGebogen = I == vletspel::ROMP && Schade.bToont && Schade.bDeuken;      // dan staat er een romp met deuken (VletSchade.cpp)
		Delen[I]->SetVisibility(H.zichtbaar && !bGebogen);
		if (H.zichtbaar) Delen[I]->SetRelativeTransform(Omzetten(H));
	}
	TekenSchade();
	TekenLijnen(Lijnen, Spel->lijnen(), Wortel);
	const std::vector<vletspel::Houding>& Haakjes = Spel->leuvers();
	while (Leuvers.Num() < static_cast<int32>(Haakjes.size())) Leuvers.Add(MaakModel(TEXT("leuver"), false));
	for (int32 I = 0; I < Leuvers.Num(); I++)
	{
		const bool bEr = I < static_cast<int32>(Haakjes.size()) && Haakjes[I].zichtbaar;      // een schouw heeft er meer dan een vlet
		Leuvers[I]->SetVisibility(bEr);
		if (bEr) Leuvers[I]->SetRelativeTransform(Omzetten(Haakjes[I]));
	}
	TekenRif(Rif, Spel->deel(vletspel::RIJGLIJN).zichtbaar ? &Spel->rif_rol() : nullptr, Delen[vletspel::GIEK], Delen[vletspel::RIJGLIJN], Zeilen[0]);      // in de loods is de mast eraf
	TekenFokpak(Fokpak, Spel->fok_stand(), Spel->schouw(), Wortel, Zeilen[2]);
	KleurZeilen();
	for (int32 Nr = 0; Nr < 2; Nr++) TekenZeil(Nr, false);
	TekenWol();
	TekenSchoten();
	TekenBemanning(Bemanning, &Spel->opvarenden(), Wortel, Stand == ECamera::AanBoord && !Spel->te_voet() && Spel->aan_stuur() < 0);
	TekenAnderen();
	TekenAndereLopers();
	TekenMotorboten();
	TekenSloepen();
	TekenEffecten();
	TekenWater();
}

/// Touwen, in de assen van de boot Aan.
void AVletPawn::TekenLijnen(TArray<TObjectPtr<UStaticMeshComponent>>& Stukken, const std::vector<vletspel::Houding>& Touw, USceneComponent* Aan)
{
	while (Stukken.Num() < static_cast<int32>(Touw.size()))
	{
		UStaticMeshComponent* Stuk = MaakModel(TEXT("lijn"), false);
		if (Aan != Wortel) Stuk->AttachToComponent(Aan, FAttachmentTransformRules::KeepRelativeTransform);
		Stukken.Add(Stuk);
	}
	// een lijn blijft minstens ongeveer een beeldpunt breed, anders valt hij in de verte in streepjes uiteen
	const double Ver = FVector::Dist(Camera->GetComponentLocation(), Aan->GetComponentLocation()) * 0.01;
	for (int32 I = 0; I < Stukken.Num(); I++)
	{
		const bool bEr = I < static_cast<int32>(Touw.size()) && Touw[I].zichtbaar;      // de ene boot heeft meer lijnen dan de andere
		Stukken[I]->SetVisibility(bEr);
		if (!bEr) continue;
		FTransform T = Omzetten(Touw[I]);
		// in stappen van een tiende: anders krijgt elke lijn een andere maat zodra de camera beweegt, en dat kost elk beeld tijd
		double Dik = FMath::Max(1.0, Ver * 0.0008 / FMath::Max(T.GetScale3D().X, 0.0001));
		if (Dik > 1.0) Dik = FMath::Pow(1.1, FMath::CeilToDouble(FMath::Loge(Dik) / FMath::Loge(1.1)));
		T.SetScale3D(T.GetScale3D() * FVector(Dik, Dik, 1.0));
		Stukken[I]->SetRelativeTransform(T);
	}
}

void AVletPawn::TekenZeil(int32 Nr, bool bEersteKeer)
{
	const vletspel::Zeil& Z = Spel->zeil(Nr);
	for (int32 Kant = 0; Kant < 2; Kant++)
	{
		UProceduralMeshComponent* Doek = Zeilen[Nr * 2 + Kant];
		if (Doek->GetVisibleFlag() != Z.zichtbaar) Doek->SetVisibility(Z.zichtbaar);      // in de loods is de mast eraf
		if (Z.zichtbaar || bEersteKeer) VulDoek(Doek, Z, Nr, Kant, Spel->schouw(), bEersteKeer);
	}
}

void AVletPawn::VulDoek(UProceduralMeshComponent* Doek, const vletspel::Zeil& Z, int32 Nr, int32 Kant, bool bSchouw, bool bEersteKeer, bool bStil)
{
	const vletspel::ZeilVorm& Vorm = Spel->zeilvorm(Nr, bSchouw);
	const int32 N = static_cast<int32>(Z.punten.size());
	TArray<FVector> Punten, Normalen;
	TArray<FVector2D> Uv;
	Punten.Reserve(N);
	Normalen.Reserve(N);
	for (int32 I = 0; I < N; I++)
	{
		Punten.Add(Plek(Z.punten[I]));
		Normalen.Add(Richting(Z.normalen[I]) * (Kant == 0 ? 1.0 : -1.0));
	}
	TArray<FColor> Kleuren;      // de druk op het zeil, alleen als die aanstaat
	Kleuren.Reserve(static_cast<int32>(Z.kleuren.size()));
	for (const uint32_t K : Z.kleuren) Kleuren.Add(FLinearColor::FromSRGBColor(FColor(K >> 24, (K >> 16) & 255, (K >> 8) & 255)).ToFColor(false));
	const std::vector<float> Gereefd = Z.gereefd > 0.0 ? vletspel::rif::uv(Vorm, Kant, Z.gereefd) : std::vector<float>();
	const std::vector<float>& U = !Gereefd.empty() ? Gereefd : Kant == 0 ? Vorm.uv_bb : Vorm.uv_sb;
	const std::vector<int32_t>& D = Kant == 0 ? Vorm.driehoeken_bb : Vorm.driehoeken_sb;
	const TArray<FProcMeshTangent> Draden = Draadrichting(Punten, Normalen, U, D);
	const FProcMeshSection* Oud = bEersteKeer ? nullptr : Doek->GetProcMeshSection(0);      // punt 0 is de hals: die schuift bij elk stukje rif over het plaatje
	if (!Oud || Oud->ProcVertexBuffer.IsEmpty() || !Oud->ProcVertexBuffer[0].UV0.Equals(FVector2D(U[0], U[1]), 1e-6))
		for (int32 I = 0; I < N; I++) Uv.Add(FVector2D(U[I * 2], U[I * 2 + 1]));
	if (!bEersteKeer)
	{
		ZetDoek(Doek, Punten, Normalen, Kleuren, Draden, bStil, Uv);
		return;
	}
	TArray<int32> Driehoeken;
	for (size_t T = 0; T + 2 < D.size(); T += 3)      // Unreal telt de hoeken andersom
	{
		Driehoeken.Add(D[T]);
		Driehoeken.Add(D[T + 2]);
		Driehoeken.Add(D[T + 1]);
	}
	Doek->CreateMeshSection(0, Punten, Driehoeken, Normalen, Uv, TArray<FColor>(), Draden, false);
}
