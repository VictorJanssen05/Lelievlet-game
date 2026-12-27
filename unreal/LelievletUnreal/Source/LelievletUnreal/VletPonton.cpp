// De oefenpontons van de zeilschool in beeld, en -pontonfoto. Waar ze liggen en wat je er oefent staat in zeilkern (lessen/pontons.cpp, spel/ponton_spel.cpp).
#include "VletPawn.h"

#include "Camera/CameraComponent.h"
#include "Components/PointLightComponent.h"
#include "Components/StaticMeshComponent.h"
#include "Materials/MaterialInstanceDynamic.h"
#include "ProceduralMeshComponent.h"
#include "VletHulp.h"

namespace
{
	// de lamp is een paar ronde vlakjes op elkaar die naar de camera kijken: een felle kern met een zachte rand
	constexpr double RINGEN[] = { 0.22, 0.5, 1.0 };          // deel van de hele gloed
	constexpr float FEL[] = { 4.0f, 0.25f, 0.05f };
	constexpr int32 HOEKEN = 20;
	constexpr double GROOT = 0.16, VER = 0.004;              // m; en van ver minstens zoveel keer de afstand
	const FLinearColor WARM(1.0f, 0.94f, 0.82f);
}

/// Wit rondom schijnend licht boven in de mast, zoals scripts/world/harderhaven/ponton_beeld.gd (_toplicht). De glazen bus zit al in het model.
void AVletPawn::MaakToplicht(UStaticMeshComponent* Ponton, const vletspel::Punt& Plaats)
{
	UMaterialInterface* Stof = LoadObject<UMaterialInterface>(nullptr, TEXT("/Game/Plas/materialen/M_vlam.M_vlam"), nullptr, LOAD_NoWarn | LOAD_Quiet);
	while (Stof && Pontons.Verf.Num() < static_cast<int32>(UE_ARRAY_COUNT(RINGEN))) Pontons.Verf.Add(UMaterialInstanceDynamic::Create(Stof, this));

	UPointLightComponent* Lamp = NewObject<UPointLightComponent>(this);
	Lamp->SetMobility(EComponentMobility::Movable);
	Lamp->SetupAttachment(Ponton);
	Lamp->SetRelativeLocation(Plek(Plaats));
	Lamp->SetIntensityUnits(ELightUnits::Candelas);
	Lamp->SetAttenuationRadius(900.0f);
	Lamp->SetLightColor(WARM);
	Lamp->SetCastShadows(false);
	Lamp->SetVisibility(false);
	Lamp->RegisterComponent();
	Pontons.Lampen.Add(Lamp);

	UProceduralMeshComponent* Gloed = NewObject<UProceduralMeshComponent>(this);
	Gloed->SetMobility(EComponentMobility::Movable);
	Gloed->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	Gloed->SetCastShadow(false);
	Gloed->SetupAttachment(Ponton);
	Gloed->SetRelativeLocation(Plek(Plaats));
	Gloed->SetUsingAbsoluteRotation(true);
	Gloed->SetUsingAbsoluteScale(true);
	Gloed->SetVisibility(false);
	Gloed->RegisterComponent();
	for (int32 Ring = 0; Stof && Ring < static_cast<int32>(UE_ARRAY_COUNT(RINGEN)); Ring++)
	{
		TArray<FVector> Punten{ FVector::ZeroVector }, Normalen;
		TArray<int32> Driehoeken;
		for (int32 I = 0; I < HOEKEN; I++)
		{
			const double A = I * UE_DOUBLE_TWO_PI / HOEKEN;
			Punten.Add(FVector(0.0, FMath::Cos(A), FMath::Sin(A)) * RINGEN[Ring] * 100.0);
			const int32 B = I + 1, C = (I + 1) % HOEKEN + 1;
			Driehoeken.Append({ 0, B, C, 0, C, B });      // allebei de kanten; er is er altijd maar een te zien
		}
		Normalen.Init(FVector::BackwardVector, Punten.Num());
		Gloed->CreateMeshSection(Ring, Punten, Driehoeken, Normalen, TArray<FVector2D>(), TArray<FColor>(), TArray<FProcMeshTangent>(), false);
		Gloed->SetMaterial(Ring, Pontons.Verf[Ring]);
	}
	Pontons.Gloed.Add(Gloed);
}

/// In de schemering en in het donker aan. In elk dagdeel even fel in beeld: de belichting van de camera gaat 's avonds omhoog.
void AVletPawn::TekenToplichten()
{
	const bool bAan = Dag >= 2;
	const float Licht = FMath::Pow(2.0f, -Camera->PostProcessSettings.AutoExposureBias);
	for (int32 Ring = 0; bAan && Ring < Pontons.Verf.Num(); Ring++) Pontons.Verf[Ring]->SetVectorParameterValue(TEXT("Kleur"), WARM * (FEL[Ring] * Licht));
	for (int32 Nr = 0; Nr < Pontons.Lampen.Num(); Nr++)
	{
		if (Pontons.Lampen[Nr]->GetVisibleFlag() != bAan)
		{
			Pontons.Lampen[Nr]->SetVisibility(bAan);
			Pontons.Gloed[Nr]->SetVisibility(bAan);
		}
		if (!bAan) continue;
		Pontons.Lampen[Nr]->SetIntensity(6.0f * Licht);
		const FVector Hier = Pontons.Lampen[Nr]->GetComponentLocation(), Heen = Camera->GetComponentLocation() - Hier;
		const double Ver = Heen.Size() * 0.01;
		Pontons.Gloed[Nr]->SetWorldLocationAndRotation(Hier + Heen.GetSafeNormal() * 10.0, Camera->GetComponentRotation());      // net voor het glas
		Pontons.Gloed[Nr]->SetWorldScale3D(FVector(FMath::Max(GROOT, Ver * VER)));
	}
}

/// Drie modellen, die alleen verschuiven als de wind gedraaid is. Op de plas liggen er geen.
void AVletPawn::TekenPontons()
{
	const std::vector<vletspel::Houding>& Lijst = Spel->pontons();
	for (int32 Nr = 0; Nr < static_cast<int32>(Lijst.size()); Nr++)
	{
		if (Nr == Pontons.Delen.Num())
		{
			UStaticMeshComponent* Deel = MaakModel(UTF8_TO_TCHAR(vletspel::VletSpel::ponton_model(Nr)));
			Deel->SetUsingAbsoluteLocation(true);
			Deel->SetUsingAbsoluteRotation(true);
			Deel->SetUsingAbsoluteScale(true);
			Pontons.Delen.Add(Deel);
			MaakToplicht(Deel, vletspel::VletSpel::ponton_licht(Nr));
		}
		const FTransform Nu = Omzetten(Lijst[Nr]);
		if (!Pontons.Delen[Nr]->GetComponentTransform().Equals(Nu, 0.001)) Pontons.Delen[Nr]->SetWorldTransform(Nu);
	}
	TekenToplichten();
}

/// -pontonfoto (samen met -harderhaven): langs elk ponton, het keuzescherm, en een oefening die de computer voordoet.
void AVletPawn::PontonFotos(float DeltaSeconds)
{
	WalIn = vletspel::Invoer();
	const double Toen = ProefWacht;
	ProefWacht += DeltaSeconds;
	const auto Nu = [&](double Tijd) { return Toen < Tijd && ProefWacht >= Tijd; };
	const std::vector<vletspel::Houding>& Lijst = Spel->pontons();
	if (Lijst.empty())
	{
		UE_LOG(LogVlet, Error, TEXT("Hier liggen geen pontons: start -pontonfoto samen met -harderhaven"));
		return Stoppen();
	}
	constexpr double BEGIN = 24.0, PER_PONTON = 10.0;
	const double Klaar = BEGIN + PER_PONTON * Lijst.size();
	static const TCHAR* Namen[] = { TEXT("ponton_1_groot"), TEXT("ponton_2_banden"), TEXT("ponton_3_klein") };
	for (int32 Nr = 0; Nr < static_cast<int32>(Lijst.size()); Nr++)
	{
		const double Van = BEGIN + PER_PONTON * Nr;
		const vletspel::Houding& P = Lijst[Nr];
		// aan de lijkant, met de boeg langs het ponton: x is de lange kant, z wijst van de wind af
		if (Nu(Van)) Spel->zet_start(P.plek.x - P.x.x * 9.0 + P.z.x * 9.0, P.plek.z - P.x.z * 9.0 + P.z.z * 9.0, FMath::RadiansToDegrees(FMath::Atan2(P.x.x, -P.x.z)));
		if (Nr < static_cast<int32>(UE_ARRAY_COUNT(Namen)) && Nu(Van + 3.0)) Foto(Namen[Nr]);
	}
	WalIn.oefenen = Nu(Klaar);
	if (Nu(Klaar + 3.0)) Foto(TEXT("ponton_4_kiezen"));
	if (Nu(Klaar + 4.0)) Spel->begin_oefening(static_cast<int32>(Lijst.size()) - 1, "stilliggen", true);
	if (Nu(Klaar + 14.0)) Foto(TEXT("ponton_5_oefenen"));
	if (Nu(Klaar + 15.0)) ZetDag(2);      // het toplicht in de schemering, van dichtbij
	if (Nu(Klaar + 18.0)) Foto(TEXT("ponton_6_toplicht"));
	const vletspel::Houding B = Spel->vaartuig();      // van lij, met het ponton achter de boot
	Stand = ECamera::Vrij;
	KijkRichting = FMath::Atan2(-B.x.z, B.x.x) + FMath::DegreesToRadians(-120.0);
	KijkHoogte = 0.28;
	KijkAfstand = 15.0;
	KijkRust = 0.0;
	if (Nu(Klaar + 20.0))
	{
		UE_LOG(LogVlet, Display, TEXT("Foto's van de pontons klaar, %.1f fps"), Fps);
		Stoppen();
	}
}
