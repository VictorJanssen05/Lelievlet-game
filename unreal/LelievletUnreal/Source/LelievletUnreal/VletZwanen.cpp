// Zie VletZwanen.h. En -zwaanfoto: van elk stel een paar foto's van dichtbij.
#include "VletZwanen.h"

#include "Camera/CameraComponent.h"
#include "Components/PoseableMeshComponent.h"
#include "VletHulp.h"
#include "VletPawn.h"

namespace
{
	constexpr double FOTO_BEGIN = 20.0, PER_FOTO = 5.0;      // s
	constexpr int32 FOTOS = 12;
	constexpr double HALS_VER = 12000.0;                     // cm: verder weg zie je zijn hals niet meer bewegen
}

AVletZwanen::AVletZwanen()
{
	RootComponent = CreateDefaultSubobject<USceneComponent>(TEXT("Wortel"));
}

UPoseableMeshComponent* AVletZwanen::Maak()
{
	UPoseableMeshComponent* Dier = NewObject<UPoseableMeshComponent>(this);
	Dier->SetMobility(EComponentMobility::Movable);
	Dier->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	Dier->SetupAttachment(RootComponent);
	Dier->SetSkinnedAssetAndUpdate(Model.Model);
	Dier->BoundsScale = 1.6f;      // de maat is die in rust; met een gestrekte hals steekt hij daarbuiten
	Dier->RegisterComponent();
	return Dier;
}

void AVletZwanen::Volg(const std::vector<vletspel::ZwaanBeeld>& Zwanen, const FVector& Oog)
{
	const int32 Aantal = static_cast<int32>(Zwanen.size());
	if (!bGelezen && Aantal > 0)
	{
		bGelezen = true;
		Model.Lees(TEXT("zwaan"), vletspel::ZwaanBeeld::BOTTEN);
		if (!Model.Er()) UE_LOG(LogVlet, Warning, TEXT("Het model 'zwaan' ontbreekt of zijn skelet klopt niet. Bouw het onderdeel 'zwanen'"));
	}
	if (!Model.Er()) return;
	while (Dieren.Num() < Aantal) Dieren.Add(Maak());
	for (int32 Nr = 0; Nr < Dieren.Num(); Nr++)
	{
		const bool bEr = Nr < Aantal && Zwanen[Nr].stand.zichtbaar;
		if (Dieren[Nr]->IsVisible() != bEr) Dieren[Nr]->SetVisibility(bEr);
		if (!bEr) continue;
		const FTransform Nu = Omzetten(Zwanen[Nr].stand);
		ZetAlsTeZien(Dieren[Nr], Nu, Oog);
		if (FVector::Dist(Oog, Nu.GetLocation()) < HALS_VER) Model.Buig(Dieren[Nr], Zwanen[Nr].botten);
	}
}

/// -zwaanfoto: de boot blijft liggen en de camera gaat naar de zwanen.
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
	UE_LOG(LogVlet, Display, TEXT("Foto's van %d zwanen klaar, %.1f fps"), static_cast<int32>(Spel->zwanen().size()), Fps);
	Stoppen();
}

/// Tijdens -zwaanfoto kijkt de camera van schuin voren naar een zwaan; nee als het gewoon de camera van de boot moet zijn.
bool AVletPawn::ZwaanCamera()
{
	const std::vector<vletspel::ZwaanBeeld>& Zwanen = Spel->zwanen();
	const int32 Nr = FMath::FloorToInt32((ProefWacht - FOTO_BEGIN) / PER_FOTO);
	if (!bZwaanFoto || Zwanen.empty() || Nr < 0 || Nr >= FOTOS) return false;
	const vletspel::Houding& Z = Zwanen[Nr % static_cast<int32>(Zwanen.size())].stand;
	const FVector Doel = Plek(Z.plek) + FVector(0.0, 0.0, 30.0), Voor = Richting(Z.x), Rechts = Richting(Z.z);
	const double Ver = Nr % 2 == 0 ? 260.0 : 700.0;      // om en om van dichtbij, en met zijn omgeving erbij
	const FVector Van = Doel + (Voor * 0.6 + Rechts * 0.8) * Ver + FVector(0.0, 0.0, Ver * 0.18);
	Camera->SetWorldLocationAndRotation(Van, FRotationMatrix::MakeFromXZ(Doel - Van, FVector::UpVector).ToQuat());
	return true;
}
