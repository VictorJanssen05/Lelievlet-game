// Zie VletZwanen.h. En -zwaanfoto: van elke soort een paar foto's van dichtbij.
#include "VletZwanen.h"

#include "Camera/CameraComponent.h"
#include "Components/PoseableMeshComponent.h"
#include "Engine/SkeletalMesh.h"
#include "../../../zeilkern/spel/zwanen.h"
#include "VletHulp.h"
#include "VletPawn.h"

namespace
{
	constexpr double FOTO_BEGIN = 20.0, PER_FOTO = 5.0;      // s
	constexpr int32 FOTOS = 4 * vletspel::WaterVogel::SOORTEN;
	constexpr double SCHADUW_TOT = 3500.0, SCHADUW_UIT = 4500.0;      // cm: met de schaduw van elke vogel erbij krijgt de schaduwkaart er te veel (VSM overflow)
	constexpr double HALS_VER = 12000.0;                     // cm: verder weg zie je zijn hals niet meer bewegen
}

AVletZwanen::AVletZwanen()
{
	RootComponent = CreateDefaultSubobject<USceneComponent>(TEXT("Wortel"));
}

UPoseableMeshComponent* AVletZwanen::Maak(USkeletalMesh* Model)
{
	UPoseableMeshComponent* Dier = NewObject<UPoseableMeshComponent>(this);
	Dier->SetMobility(EComponentMobility::Movable);
	Dier->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	Dier->SetupAttachment(RootComponent);
	Dier->SetSkinnedAssetAndUpdate(Model);
	Dier->BoundsScale = 1.6f;      // de maat is die in rust; met een gestrekte hals steekt hij daarbuiten
	Dier->RegisterComponent();
	return Dier;
}

void AVletZwanen::Volg(const std::vector<vletspel::ZwaanBeeld>& Zwanen, const FVector& Oog)
{
	const int32 Aantal = static_cast<int32>(Zwanen.size());
	if (Aantal > 0 && Modellen.IsEmpty())
	{
		Modellen.SetNum(vletspel::WaterVogel::SOORTEN);
		for (int32 Soort = 0; Soort < Modellen.Num(); Soort++)
		{
			const vletspel::WaterVogel& V = vletspel::WaterVogel::van(Soort);
			const FString Naam(V.model);
			Modellen[Soort].Lees(*Naam, V.gewrichten + 1);
			if (!Modellen[Soort].Er()) UE_LOG(LogVlet, Warning, TEXT("Het model '%s' ontbreekt of zijn skelet klopt niet. Bouw het onderdeel 'zwanen'"), *Naam);
		}
	}
	for (int32 Nr = 0; Nr < FMath::Max(Aantal, Dieren.Num()); Nr++)
	{
		if (Nr < Aantal && (Nr >= Dieren.Num() || Soorten[Nr] != Zwanen[Nr].soort))      // nieuw, of er zijn andere dieren neergezet
		{
			if (Nr >= Dieren.Num()) Dieren.Add(nullptr), Soorten.Add(-1);
			if (Dieren[Nr]) Dieren[Nr]->DestroyComponent();
			Soorten[Nr] = Zwanen[Nr].soort;
			Dieren[Nr] = Modellen[Soorten[Nr]].Er() ? Maak(Modellen[Soorten[Nr]].Model) : nullptr;
		}
		UPoseableMeshComponent* Dier = Dieren[Nr];
		if (!Dier) continue;
		const bool bEr = Nr < Aantal && Zwanen[Nr].stand.zichtbaar;
		if (Dier->IsVisible() != bEr) Dier->SetVisibility(bEr);
		if (!bEr) continue;
		const FTransform Nu = Omzetten(Zwanen[Nr].stand);
		ZetAlsTeZien(Dier, Nu, Oog);
		const double Ver = FVector::Dist(Oog, Nu.GetLocation());
		const bool bSchaduw = Ver < (Dier->CastShadow ? SCHADUW_UIT : SCHADUW_TOT);
		if (bSchaduw != static_cast<bool>(Dier->CastShadow)) Dier->SetCastShadow(bSchaduw);
		if (Ver < HALS_VER) Modellen[Soorten[Nr]].Buig(Dier, Zwanen[Nr].botten);
	}
}

/// -zwaanfoto: de boot blijft liggen en de camera gaat naar de vogels, vier keer elke soort.
void AVletPawn::ZwaanFotos(float DeltaSeconds)
{
	WalIn = vletspel::Invoer();
	const double Toen = ProefWacht;
	ProefWacht += DeltaSeconds;
	for (int32 Nr = 0; Nr < FOTOS; Nr++)
	{
		const double Moment = FOTO_BEGIN + PER_FOTO * (Nr + 1) - 0.3;
		if (Toen < Moment && ProefWacht >= Moment) Foto(*FString::Printf(TEXT("zwaan_%d"), Nr));
	}
	if (ProefWacht < FOTO_BEGIN + PER_FOTO * FOTOS + 1.0) return;
	UE_LOG(LogVlet, Display, TEXT("Foto's van %d vogels klaar, %.1f fps"), static_cast<int32>(Spel->zwanen().size()), Fps);
	Stoppen();
}

/// Tijdens -zwaanfoto kijkt de camera van schuin voren naar een vogel; nee als het gewoon de camera van de boot moet zijn.
bool AVletPawn::ZwaanCamera()
{
	const std::vector<vletspel::ZwaanBeeld>& Zwanen = Spel->zwanen();
	const int32 Nr = FMath::FloorToInt32((ProefWacht - FOTO_BEGIN) / PER_FOTO);
	if (!bZwaanFoto || Zwanen.empty() || Nr < 0 || Nr >= FOTOS) return false;
	// om de beurt een andere soort, en daarvan steeds een andere
	const int32 Soort = Nr % vletspel::WaterVogel::SOORTEN;
	int32 Dier = 0, Over = (Nr / vletspel::WaterVogel::SOORTEN) * vletspel::WaterVogel::van(Soort).groep;
	for (int32 I = 0; I < static_cast<int32>(Zwanen.size()); I++) if (Zwanen[I].soort == Soort && (Dier = I, Over-- <= 0)) break;
	const vletspel::Houding& Z = Zwanen[Dier].stand;
	const double Lang = vletspel::WaterVogel::van(Soort).lang;      // m
	const FVector Doel = Plek(Z.plek) + FVector(0.0, 0.0, Soort == vletspel::WaterVogel::REIGER ? 50.0 : 30.0 * Lang), Voor = Richting(Z.x), Rechts = Richting(Z.z);
	const double Ver = (Nr / vletspel::WaterVogel::SOORTEN) % 2 == 0 ? 80.0 + 180.0 * Lang : 700.0;      // om en om van dichtbij, en met zijn omgeving erbij
	const FVector Van = Doel + (Voor * 0.6 + Rechts * 0.8) * Ver + FVector(0.0, 0.0, Ver * 0.18);
	Camera->SetWorldLocationAndRotation(Van, FRotationMatrix::MakeFromXZ(Doel - Van, FVector::UpVector).ToQuat());
	return true;
}
