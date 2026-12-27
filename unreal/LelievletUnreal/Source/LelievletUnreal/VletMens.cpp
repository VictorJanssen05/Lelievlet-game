// Een mens te voet maken en laten bewegen. Met het model met skelet (plas/mensen.py) rekent de videokaart zijn huid uit en gaan er per beeld 27 botten
// heen; zonder dat model, of met -zonder=skelet, gaan alle 18.000 punten naar de videokaart, zoals bij de stuurman (VletHuid.h).
#include "VletPawn.h"

#include "Components/PoseableMeshComponent.h"
#include "Engine/SkeletalMesh.h"
#include "ReferenceSkeleton.h"
#include "VletHuid.h"

namespace
{
	constexpr int32 PER_BOT = 12;      // getallen per bot: drie assen en het nulpunt (wal/lijf.h)

	/// De draai van een bot vanuit rust, in de assen van Unreal.
	FTransform Draai(const float* B)
	{
		// tussen twee bewegingen in staan de assen niet helemaal haaks (Lijf::meng), en een FQuat kan dat niet aan: dus haaks maken, met dezelfde maat
		const FVector X(B[0], B[2], B[1]), Z(B[3], B[5], B[4]);
		return FTransform(FRotationMatrix::MakeFromXZ(X, Z).ToQuat(), FVector(B[9], B[11], B[10]) * 100.0, FVector((X.Size() + Z.Size()) * 0.5));
	}
}

/// Een keer, bij het laden: het model zoeken en onthouden waar elk bot in rust staat.
void AVletPawn::LeesMens()
{
	Mens = FVletMens();
	if (Zonder(TEXT("skelet"))) return;
	USkeletalMesh* Model = LoadObject<USkeletalMesh>(nullptr, TEXT("/Game/Plas/vlet/mens.mens"), nullptr, LOAD_NoWarn | LOAD_Quiet);
	if (!Model)
	{
		UE_LOG(LogVlet, Warning, TEXT("Het model 'mens' ontbreekt: mensen te voet worden op de trage manier getekend. Bouw het onderdeel 'eigen'"));
		return;
	}
	const FReferenceSkeleton& Skelet = Model->GetRefSkeleton();
	TArray<FTransform> Rust = Skelet.GetRefBonePose();      // eerst ten opzichte van zijn ouder; ouders staan altijd voor hun kinderen
	for (int32 I = 0; I < Rust.Num(); I++) if (const int32 Ouder = Skelet.GetParentIndex(I); Ouder != INDEX_NONE) Rust[I] = Rust[I] * Rust[Ouder];
	const int32 Aantal = static_cast<int32>(Spel->lijf().stand_nu().size()) / PER_BOT;
	for (int32 I = 0; I < Aantal; I++)
	{
		const int32 Nr = Skelet.FindBoneIndex(FName(*FString::Printf(TEXT("bot_%d"), I)));
		const int32 Ouder = Nr == INDEX_NONE ? INDEX_NONE : Skelet.GetParentIndex(Nr);
		if (Nr == INDEX_NONE || (Ouder != INDEX_NONE && Skelet.GetBoneName(Ouder).ToString().StartsWith(TEXT("bot_"))))
		{
			UE_LOG(LogVlet, Error, TEXT("Het skelet van 'mens' klopt niet bij bot %d van %d (%d in het model)"), I, Aantal, Rust.Num());
			return;
		}
		Mens.Bot.Add(Nr);
		Mens.Rust.Add(Rust[Nr]);
		Mens.Terug.Add(Ouder == INDEX_NONE ? FTransform::Identity : Rust[Ouder].Inverse());
	}
	Mens.Botten = Rust.Num();
	Mens.Model = Model;
}

/// Een mens die los van de boot staat, in de kleren van het model.
UMeshComponent* AVletPawn::MaakMens()
{
	UMeshComponent* M = nullptr;
	if (Mens.Model) M = NewObject<UPoseableMeshComponent>(this);
	else M = NewObject<UProceduralMeshComponent>(this);
	M->SetMobility(EComponentMobility::Movable);
	M->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	M->SetupAttachment(Wortel);
	M->SetUsingAbsoluteLocation(true);
	M->SetUsingAbsoluteRotation(true);
	if (UPoseableMeshComponent* Pop = Cast<UPoseableMeshComponent>(M))
	{
		Pop->SetSkinnedAssetAndUpdate(Mens.Model);
		Pop->BoundsScale = 2.2f;      // de maat is die in rust; zwemmend en met gestrekte armen steekt hij daarbuiten
		Pop->AddTickPrerequisiteActor(this);      // eerst zet Tick de botten, dan pas gaan ze naar de videokaart
	}
	M->RegisterComponent();
	if (UProceduralMeshComponent* Huid = Cast<UProceduralMeshComponent>(M)) if (KleedHuid(Huid, Spel->lijf(), TEXT("te_voet"))) TekenHuid(Huid, Spel->lijf(), true);
	return M;
}

/// Zijn houding van dit beeld.
void AVletPawn::BeweegMens(UMeshComponent* M, const vletspel::Lijf& Lijf)
{
	if (UProceduralMeshComponent* Huid = Cast<UProceduralMeshComponent>(M))
	{
		if (Huid->GetNumSections() > 0) TekenHuid(Huid, Lijf, false);
		return;
	}
	UPoseableMeshComponent* Pop = Cast<UPoseableMeshComponent>(M);
	const std::vector<float>& Botten = Lijf.stand_nu();
	if (!Pop || Pop->BoneSpaceTransforms.Num() != Mens.Botten || static_cast<int32>(Botten.size()) != Mens.Bot.Num() * PER_BOT) return;
	// een punt gaat van rust naar het bot en met het bot mee; de draai van de zeilkern zit daartussen
	for (int32 I = 0; I < Mens.Bot.Num(); I++) Pop->BoneSpaceTransforms[Mens.Bot[I]] = Mens.Rust[I] * Draai(&Botten[I * PER_BOT]) * Mens.Terug[I];
	Pop->MarkRefreshTransformDirty();
}
