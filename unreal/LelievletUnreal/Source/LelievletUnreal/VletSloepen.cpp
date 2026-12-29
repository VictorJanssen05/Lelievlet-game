// De sloepen van andere mensen die af en toe langsvaren: tekenen, en -sloepfoto. Hoe ze varen en wat ze roepen rekent zeilkern/spel/sloepen.h uit.
#include "VletPawn.h"

#include "Camera/CameraComponent.h"
#include "Components/StaticMeshComponent.h"
#include "../../../zeilkern/spel/sloep_beeld.h"
#include "VletHulp.h"

namespace
{
	enum { ROMPEN, STUURWIEL = vletspel::SloepBeeld::KLEUREN, GASHENDEL, MENSEN, AANTAL };      // de delen van een sloep: eerst de romp in elke kleur, waarvan je er een ziet
	constexpr double FOTO_BEGIN = 20.0, PER_FOTO = 6.0;      // s
	constexpr int32 FOTOS = 8;                   // de eerste helft op de plas, de rest bij de sluis
}

void AVletPawn::TekenSloepen()
{
	const std::vector<vletspel::SloepBeeld>& Beelden = Spel->sloepen();
	const int32 Aantal = Zonder(TEXT("sloepen")) ? 0 : static_cast<int32>(Beelden.size());
	while (Sloepen.Num() < Aantal)
	{
		FMotorboot& Boot = Sloepen.AddDefaulted_GetRef();
		Boot.Wortel = NewObject<USceneComponent>(this);
		Boot.Wortel->SetMobility(EComponentMobility::Movable);
		Boot.Wortel->SetupAttachment(Wortel);
		Boot.Wortel->SetUsingAbsoluteLocation(true);
		Boot.Wortel->SetUsingAbsoluteRotation(true);
		Boot.Wortel->SetUsingAbsoluteScale(true);      // zie MaakAnder
		Boot.Wortel->RegisterComponent();
		for (int32 K = 0; K < AANTAL; K++)
		{
			UStaticMeshComponent* Deel = K == MENSEN ? MaakLos(TEXT(""), false) : K < STUURWIEL ? MaakModel(*FString::Printf(TEXT("sloep_%d"), K)) : MaakModel(K == STUURWIEL ? TEXT("baldur_wiel") : TEXT("baldur_hendel"), false);
			Deel->SetUsingAbsoluteLocation(false);
			Deel->SetUsingAbsoluteRotation(false);
			Deel->AttachToComponent(Boot.Wortel, FAttachmentTransformRules::KeepRelativeTransform);
			if (K == STUURWIEL || K == GASHENDEL) Deel->SetCullDistance(6000.0f);
			Boot.Delen.Add(Deel);
		}
	}
	for (int32 Nr = 0; Nr < Sloepen.Num(); Nr++)
	{
		FMotorboot& Boot = Sloepen[Nr];
		const bool bEr = Nr < Aantal && Beelden[Nr].boot.zichtbaar;
		const bool bWas = Boot.Wortel->GetVisibleFlag();
		if (bWas != bEr) Boot.Wortel->SetVisibility(bEr, true);
		if (!bEr) continue;
		const vletspel::SloepBeeld& B = Beelden[Nr];
		for (int32 K = ROMPEN; K < STUURWIEL; K++) Boot.Delen[K]->SetVisibility(K == B.kleur);
		if (!bWas || Boot.Wortel->GetComponentLocation().IsZero()) Boot.Wortel->SetWorldTransform(Omzetten(B.boot));
		else ZetAlsTeZien(Boot.Wortel, Omzetten(B.boot), Camera->GetComponentLocation());
		Boot.Delen[STUURWIEL]->SetRelativeTransform(Omzetten(B.wiel));
		Boot.Delen[GASHENDEL]->SetRelativeTransform(Omzetten(B.hendel));
		Boot.Delen[MENSEN]->SetRelativeTransform(Omzetten(B.man));
		TekenBemanning(Boot.Mensen, B.mensen ? &B.mensen->wie : nullptr, Boot.Delen[MENSEN], false);
	}
}

/// -sloepfoto: een sloep die op de plas langs je ligt te varen, en een die bij het Kralingseverlaat aankomt.
void AVletPawn::SloepFotos(float DeltaSeconds)
{
	WalIn = vletspel::Invoer();
	const double Toen = ProefWacht;
	ProefWacht += DeltaSeconds;
	for (int32 Nr = 0; Nr < FOTOS; Nr++)
	{
		const double Begin = FOTO_BEGIN + PER_FOTO * Nr, Moment = Begin + PER_FOTO - 0.5;
		if (Nr % (FOTOS / 2) == 0 && Toen < Begin && ProefWacht >= Begin) Spel->sloep_foto(Nr / (FOTOS / 2));
		if (Toen < Moment && ProefWacht >= Moment) Foto(*FString::Printf(TEXT("sloep_%d"), Nr));
	}
	if (ProefWacht < FOTO_BEGIN + PER_FOTO * FOTOS + 1.0) return;
	UE_LOG(LogVlet, Display, TEXT("Foto's van de sloepen klaar, %.1f fps"), Fps);
	Stoppen();
}

/// Tijdens -sloepfoto kijkt de camera naar de sloep: van dichtbij, van opzij, van achteren en van verder weg. Nee als het gewoon de camera van de boot moet zijn.
bool AVletPawn::SloepCamera()
{
	const std::vector<vletspel::SloepBeeld>& Beelden = Spel->sloepen();
	const int32 Nr = FMath::FloorToInt32((ProefWacht - FOTO_BEGIN) / PER_FOTO);
	if (!bSloepFoto || Beelden.empty() || Nr < 0 || Nr >= FOTOS) return false;
	const double Van[4][3] = { { 4.0, 3.2, 2.0 }, { 0.5, 7.5, 1.6 }, { -7.5, -3.0, 2.8 }, { 16.0, 13.0, 5.0 } };      // m: naar voren, naar stuurboord, omhoog
	const double* W = Van[Nr % 4];
	const vletspel::Houding& Z = Beelden[0].boot;
	const FVector Doel = Plek(Z.plek) + FVector(0.0, 0.0, 90.0), Plaats = Doel + (Richting(Z.x) * W[0] + Richting(Z.z) * W[1] + FVector(0.0, 0.0, W[2])) * 100.0;
	Camera->SetWorldLocationAndRotation(Plaats, FRotationMatrix::MakeFromXZ(Doel - Plaats, FVector::UpVector).ToQuat());
	return true;
}
