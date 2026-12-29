// Schroefwater, spetters, windstrepen en de afgemeerde vletten: tekenen wat zeilkern/spel/vlet_effect.cpp uitrekent. En -effectfoto.
#include "VletPawn.h"

#include "Camera/CameraComponent.h"
#include "Engine/StaticMeshActor.h"
#include "Engine/Texture2D.h"
#include "EngineUtils.h"
#include "Materials/MaterialInstanceDynamic.h"
#include "ProceduralMeshComponent.h"
#include "RHITypes.h"
#include "VletGroei.h"
#include "VletHulp.h"
#include "VletVlaggen.h"
#include "VletZwanen.h"

namespace
{
	constexpr int32 STREPEN = 200, DRUPPELS = 1540;
	// druppels in drie maten: elk beeld gaat een heel net naar de videokaart, en meestal zijn het er maar een paar
	constexpr int32 MATEN[] = { 60, 350, DRUPPELS, STREPEN };
	constexpr int32 STREEPNET = 3;
}

void AVletPawn::MaakEffecten()
{
	constexpr int32 N = vletspel::Schroefwater::N;
	Effecten.Schroef = UTexture2D::CreateTransient(N, N, PF_R8G8B8A8);
	Effecten.Schroef->SRGB = false;
	Effecten.Schroef->Filter = TF_Bilinear;
	Effecten.Schroef->AddressX = TA_Clamp;
	Effecten.Schroef->AddressY = TA_Clamp;
	Effecten.Schroef->NeverStream = true;
	Effecten.Schroef->UpdateResource();
	if (WaterMateriaal) WaterMateriaal->SetTextureParameterValue(TEXT("Schroef"), Effecten.Schroef);

	UProceduralMeshComponent* Spat = NewObject<UProceduralMeshComponent>(this);
	Spat->SetMobility(EComponentMobility::Movable);
	Spat->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	Spat->SetCastShadow(false);
	Spat->SetupAttachment(Wortel);
	Spat->SetUsingAbsoluteLocation(true);
	Spat->SetUsingAbsoluteRotation(true);
	Spat->SetUsingAbsoluteScale(true);
	Spat->RegisterComponent();
	UMaterialInterface* Stof = LoadObject<UMaterialInterface>(nullptr, TEXT("/Game/Plas/materialen/M_spetters.M_spetters"));
	for (int32 Deel = 0; Deel <= STREEPNET; Deel++)      // de druppels, en de strepen in de wind
	{
		const int32 VLAKJES = MATEN[Deel];
		TArray<FVector> Punten, Normalen;
		TArray<FVector2D> Uv;
		TArray<FColor> Kleuren;
		TArray<int32> Driehoeken;
		Punten.Init(FVector::ZeroVector, VLAKJES * 4);
		Normalen.Init(FVector::UpVector, VLAKJES * 4);
		Kleuren.Init(FColor(0, 0, 0, 0), VLAKJES * 4);
		for (int32 I = 0; I < VLAKJES; I++)
		{
			// de strepen zijn over hun hele lengte even dicht: alleen dwars vervagen ze
			if (Deel < STREEPNET) Uv.Append({ FVector2D(0.0, 0.0), FVector2D(1.0, 0.0), FVector2D(1.0, 1.0), FVector2D(0.0, 1.0) });
			else Uv.Append({ FVector2D(0.5, 0.0), FVector2D(0.5, 0.0), FVector2D(0.5, 1.0), FVector2D(0.5, 1.0) });
			const int32 B = I * 4;
			Driehoeken.Append({ B, B + 1, B + 2, B, B + 2, B + 3 });
		}
		Spat->CreateMeshSection(Deel, Punten, Driehoeken, Normalen, Uv, Kleuren, TArray<FProcMeshTangent>(), false);
		Spat->SetMeshSectionVisible(Deel, false);
		Spat->SetMaterial(Deel, Stof);
	}
	Effecten.Spat = Spat;

	Effecten.Groei = GetWorld()->SpawnActor<AVletGroei>();
	Effecten.Groei->Begin(Spel->groei(), Gebied);
	Effecten.Vlaggen = GetWorld()->SpawnActor<AVletVlaggen>();
	Effecten.Zwanen = GetWorld()->SpawnActor<AVletZwanen>();

	// de afgemeerde vletten staan in het level, met hun nummer als tag (Content/Python/plas/neerzetten.py)
	Effecten.Liggers.SetNum(static_cast<int32>(Spel->liggers().size()));
	for (TActorIterator<AStaticMeshActor> Actor(GetWorld()); Actor; ++Actor)
	{
		for (int32 Nr = 0; Nr < Effecten.Liggers.Num(); Nr++) if (Actor->ActorHasTag(*FString::Printf(TEXT("ligt_%d"), Nr))) Effecten.Liggers[Nr] = *Actor;
		if (Actor->ActorHasTag(TEXT("wieken"))) Effecten.Wieken.Add(*Actor);
	}
}

void AVletPawn::TekenEffecten()
{
	const FVector Oog = Camera->GetComponentLocation();
	Spel->effecten({ Oog.X * 0.01, Oog.Z * 0.01, Oog.Y * 0.01 });
	if (!Zonder(TEXT("groei"))) Effecten.Groei->Volg(Oog, BeeldNr);
	if (!Zonder(TEXT("vlaggen"))) Effecten.Vlaggen->Volg(Spel->vlaggen(), Oog);
	if (!Zonder(TEXT("zwanen"))) Effecten.Zwanen->Volg(Spel->zwanen(), Oog);
	for (int32 Nr = 0; !Zonder(TEXT("boten")) && Nr < Effecten.Liggers.Num(); Nr++)
	{
		AActor* Vlet = Effecten.Liggers[Nr];
		const bool bWeg = !Spel->liggers()[Nr].zichtbaar;      // in Harderhaven liggen de echte Bootjes op zijn plek (VletSteiger.cpp)
		if (Vlet && Vlet->IsHidden() != bWeg) Vlet->SetActorHiddenInGame(bWeg);
		if (Vlet && !bWeg && FVector::Dist2D(Oog, Vlet->GetActorLocation()) < 16000.0) ZetAlsTeZien(Vlet->GetRootComponent(), Omzetten(Spel->liggers()[Nr]), Oog);
	}

	// de molens: van voren (het noorden) gezien linksom, bij windkracht 4 ongeveer 15 keer per minuut rond
	const double Graden = FMath::Clamp((Spel->meters().windkracht - 1.5) * 6.0, 0.0, 20.0) * 6.0 * GetWorld()->GetDeltaSeconds();
	for (AActor* Wieken : Effecten.Wieken)
	{
		if (Wieken && Graden > 0.0 && FVector::Dist2D(Oog, Wieken->GetActorLocation()) < 150000.0) Wieken->AddActorWorldRotation(FQuat(FVector::YAxisVector, FMath::DegreesToRadians(Graden)));
	}

	TekenSpatten(Oog);
}

/// De druppels en de strepen. Zijn ze er niet, dan kost het niets.
void AVletPawn::TekenSpatten(const FVector& Oog)
{
	const vletspel::EffectBeeld& E = Spel->effect();
	const int32 Er[2] = { Zonder(TEXT("spetters")) ? 0 : FMath::Min(static_cast<int32>(E.spatten.size()), DRUPPELS), Zonder(TEXT("strepen")) ? 0 : FMath::Min(static_cast<int32>(E.strepen.size()), STREPEN) };
	const FVector Rechts = Camera->GetRightVector(), Op = Camera->GetUpVector();
	const FLinearColor Lucht(1.0f, 0.88f, 0.72f, static_cast<float>(E.streep_dekking));
	int32 Aantal[STREEPNET + 1] = { 0, 0, 0, Er[1] };
	int32 Maat = 0;
	while (Er[0] > MATEN[Maat]) Maat++;
	Aantal[Maat] = Er[0];
	for (int32 Deel = 0; Deel <= STREEPNET; Deel++)
	{
		if (Effecten.Spat->IsMeshSectionVisible(Deel) != (Aantal[Deel] > 0)) Effecten.Spat->SetMeshSectionVisible(Deel, Aantal[Deel] > 0);
		if (Aantal[Deel] == 0) continue;
		const int32 Hoeken = MATEN[Deel] * 4;
		TArray<FVector> Punten;
		TArray<FColor> Kleuren;
		Punten.Init(Oog, Hoeken);      // wat er niet is, ligt als een punt bij de camera
		Kleuren.Init(FColor(0, 0, 0, 0), Hoeken);
		const auto Zet = [&](int32 Nr, const FVector& A, const FVector& B, const FVector& C, const FVector& D, const FLinearColor& Kleur)
		{
			const FVector Hoek[4] = { A, B, C, D };
			for (int32 I = 0; I < 4; I++)
			{
				Punten[Nr * 4 + I] = Hoek[I];
				Kleuren[Nr * 4 + I] = Kleur.ToFColor(false);
			}
		};
		for (int32 I = 0; I < Aantal[Deel]; I++)
		{
			if (Deel < STREEPNET)
			{
				const vletspel::Spat& S = E.spatten[I];
				const FVector P = Plek(S.plek), X = Rechts * S.maat * 50.0, Y = Op * S.maat * 50.0;
				Zet(I, P - X - Y, P + X - Y, P + X + Y, P - X + Y, FLinearColor(0.80f, 0.84f, 0.86f, static_cast<float>(S.dekking)));
				continue;
			}
			// ongeveer een beeldpunt breed
			const FVector A = Plek(E.strepen[I].a), B = Plek(E.strepen[I].b), Zicht = A - Oog;
			const FVector Dik = FVector::CrossProduct(B - A, Zicht).GetSafeNormal() * FMath::Max(0.05, Zicht.Size() * 0.0006);
			Zet(I, A - Dik, B - Dik, B + Dik, A + Dik, Lucht);
		}
		// lege lijsten: normalen en uv blijven zoals ze zijn
		Effecten.Spat->UpdateMeshSection(Deel, Punten, TArray<FVector>(), TArray<FVector2D>(), Kleuren, TArray<FProcMeshTangent>());
	}
}

/// De kaart met schroefwater voor M_Water. X, Z: waar het net van het water ligt, m. Hij wordt op de achtergrond getekend en komt een of twee
/// beelden later op het water; dat zie je niet, want hij ligt stil in de wereld.
void AVletPawn::TekenSchroef(double X, double Z)
{
	using vletspel::Schroefwater;
	Schroefwater& S = Spel->schroefwater();
	FVletEffecten& E = Effecten;
	if (E.bSchroefBezig && E.SchroefWerk.IsCompleted())
	{
		E.bSchroefBezig = false;
		E.SchroefVellen.Stuur(E.Schroef, Schroefwater::N);
		E.SchroefPlek = E.SchroefStraks;
		E.bSchroefAan = S.aan();
	}
	// achter de camera ziet niemand hem: leg de kaart naar voren
	const FVector Kijk = Camera->GetForwardVector();
	const double Ver = Schroefwater::N * Schroefwater::TEXEL * 0.33;
	if (!E.bSchroefBezig && S.begin(X + Kijk.X * Ver, Z + Kijk.Y * Ver))
	{
		E.bSchroefBezig = true;
		E.SchroefStraks = FVector2D(S.hoek_x(), S.hoek_z());
		E.SchroefWerk = UE::Tasks::Launch(UE_SOURCE_LOCATION, [&S, Vel = E.SchroefVellen.Neem(Schroefwater::N * Schroefwater::N * 4)]()
		{
			for (int32 Nr = 0; Nr < Schroefwater::BANEN; Nr++) S.baan(Nr);
			FMemory::Memcpy(Vel->GetData(), S.kaart().data(), S.kaart().size());
		}, UE::Tasks::ETaskPriority::BackgroundHigh);
	}
	WaterMateriaal->SetVectorParameterValue(TEXT("SchroefMaat"), FLinearColor(E.SchroefPlek.X - X, E.SchroefPlek.Y - Z, static_cast<float>(Schroefwater::N * Schroefwater::TEXEL), E.bSchroefAan ? 1.0f : 0.0f));
}

/// -effectfoto: stootwillen, spetters bij harde wind, het schroefwater van de RIB en de Thor, en de boten in de haven.
void AVletPawn::EffectFotos(float DeltaSeconds)
{
	WalIn = vletspel::Invoer();
	const double Toen = ProefWacht;
	ProefWacht += DeltaSeconds;
	const auto Nu = [&](double Tijd) { return Toen < Tijd && ProefWacht >= Tijd; };
	const auto Kijk = [&](double Graden, double Hoogte, double Afstand)
	{
		const vletspel::Houding B = Spel->vaartuig();
		Stand = ECamera::Vrij;
		KijkRichting = FMath::Atan2(-B.x.z, B.x.x) + FMath::DegreesToRadians(Graden);
		KijkHoogte = Hoogte;
		KijkAfstand = Afstand;
		KijkRust = 0.0;
	};
	const double T = ProefWacht - 22.0;
	if (T < 0.0) return;
	if (Nu(22.0))
	{
		BeginPlek();
		if (Gebied == 0) Spel->zet_start(-283.0, -351.0, 73.0);      // open water: foto's beginnen anders in de luwte bij Maasgroep 18
		Spel->zet_windkracht(6.0);
	}
	if (T < 26.0)
	{
		WalIn.automaat = true;
		WalIn.koers_doel = 60.0;
	}
	WalIn.stootwillen = Nu(24.0);
	if (T < 9.0) Kijk(75.0, 0.25, 6.0);
	else if (T < 26.0) Kijk(35.0, 0.22, 5.0);      // schuin voor de boeg, daar spat het op
	if (Nu(28.0)) Foto(TEXT("effect_0_stootwillen_ophangen"));
	if (Nu(30.0)) Foto(TEXT("effect_1_stootwillen"));
	if (Nu(42.0)) Foto(TEXT("effect_2_spetters"));
	if (Nu(47.0)) Foto(TEXT("effect_3_spetters"));
	if (Nu(42.0) || Nu(47.0)) UE_LOG(LogVlet, Display, TEXT("Spetters: %.1f knopen, windkracht %.0f, %d druppels"), Spel->meters().vaart_kn, Spel->meters().windkracht, static_cast<int32>(Spel->effect().spatten.size()));      // hoort rond 5 knopen en 40 druppels te zijn
	if (Nu(48.0)) { Spel->zet_windkracht(3.0); BeginPlek(); }
	if (Nu(49.0)) WalIn.roep_motorboot = true;
	if (T > 28.0 && T < 40.0) WalIn.gas = 1.0;
	if (T > 34.0 && T < 38.0) WalIn.roer = 1.0;
	if (T > 26.0 && T < 33.0) Kijk(180.0, 0.35, 9.0);
	else if (T >= 33.0 && T < 41.0) Kijk(150.0, 0.8, 24.0);
	if (Nu(54.5)) Foto(TEXT("effect_4_rib_achter"));
	if (Nu(61.5)) Foto(TEXT("effect_5_rib_bocht"));
	// de Thor in vol gas vlak na het wegvaren: dan spuit de schroef het water ver weg
	int32 Schip = Motorboten.Num() - 1;
	for (int32 I = 0; I < Motorboten.Num(); I++) if (Spel->motorboten()[I].sleutel == "thor") Schip = I;
	if (Nu(63.0)) { BeginPlek(); Spel->neem_sleper(Schip); }
	if (T > 42.0 && T < 56.0) WalIn.gas = 1.0;
	if (T > 41.0 && T < 56.0) Kijk(165.0, 0.45, 15.0);
	if (Nu(70.0)) Foto(TEXT("effect_6_schip_vol_gas"));
	if (Nu(76.0)) Foto(TEXT("effect_7_schip_vaart"));
	// langs de afgemeerde vletten met de RIB: ze rollen in zijn golven
	if (Nu(78.0)) { if (Gebied == 0) Spel->zet_start(-541.3, -73.7, 138.4); else BeginPlek(); }
	if (Nu(78.5)) WalIn.roep_motorboot = true;
	if (T > 57.0 && T < 63.5) { WalIn.gas = 0.6; WalIn.roer = 0.4; }
	if (T > 56.0) Kijk(230.0, 0.35, 16.0);
	if (Nu(84.5)) Foto(TEXT("effect_8_haven"));
	if (Nu(87.0)) Foto(TEXT("effect_9_haven"));
	if (Nu(89.0))
	{
		UE_LOG(LogVlet, Display, TEXT("Foto's van de effecten klaar, %.1f fps, %d van %d afgemeerde vletten gevonden"), Fps, Effecten.Liggers.Num() - Effecten.Liggers.FilterByPredicate([](const TObjectPtr<AActor>& A) { return A == nullptr; }).Num(), Effecten.Liggers.Num());
		Stoppen();
	}
}
