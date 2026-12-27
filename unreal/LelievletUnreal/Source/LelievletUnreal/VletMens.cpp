// Een mens maken en laten bewegen. Met de modellen met skelet (plas/mensen.py) rekent de videokaart zijn huid uit en gaan er per beeld 27 botten
// heen; zonder die modellen, of met -zonder=skelet, gaan alle 18.000 punten naar de videokaart (VletHuid.h).
#include "VletPawn.h"

#include "Components/PoseableMeshComponent.h"
#include "Engine/SkeletalMesh.h"
#include "ReferenceSkeleton.h"
#include "VletHuid.h"
#include "../../../zeilkern/eigen/zeiler.h"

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

/// Een keer, bij het laden: de zes modellen zoeken en onthouden waar elk bot in rust staat. Ze hebben allemaal hetzelfde skelet.
void AVletPawn::LeesMens()
{
	Mens = FVletMens();
	if (Zonder(TEXT("skelet"))) return;
	const int32 Aantal = static_cast<int32>(Spel->lijf().stand_nu().size()) / PER_BOT;
	TArray<TObjectPtr<USkeletalMesh>> Modellen;
	for (int32 Wie = 0; Wie < eigen::MENSEN; Wie++)
	{
		USkeletalMesh* Model = LoadObject<USkeletalMesh>(nullptr, *FString::Printf(TEXT("/Game/Plas/vlet/mens_%d.mens_%d"), Wie, Wie), nullptr, LOAD_NoWarn | LOAD_Quiet);
		TArray<int32> Bot;
		TArray<FTransform> Rust, Terug;
		if (Model)
		{
			const FReferenceSkeleton& Skelet = Model->GetRefSkeleton();
			TArray<FTransform> Alle = Skelet.GetRefBonePose();      // eerst ten opzichte van zijn ouder; ouders staan altijd voor hun kinderen
			for (int32 I = 0; I < Alle.Num(); I++) if (const int32 Ouder = Skelet.GetParentIndex(I); Ouder != INDEX_NONE) Alle[I] = Alle[I] * Alle[Ouder];
			for (int32 I = 0; I < Aantal; I++)
			{
				const int32 Nr = Skelet.FindBoneIndex(FName(*FString::Printf(TEXT("bot_%d"), I)));
				const int32 Ouder = Nr == INDEX_NONE ? INDEX_NONE : Skelet.GetParentIndex(Nr);
				if (Nr == INDEX_NONE || (Ouder != INDEX_NONE && Skelet.GetBoneName(Ouder).ToString().StartsWith(TEXT("bot_")))) break;
				Bot.Add(Nr);
				Rust.Add(Alle[Nr]);
				Terug.Add(Ouder == INDEX_NONE ? FTransform::Identity : Alle[Ouder].Inverse());
			}
			if (Bot.Num() != Aantal || (Wie > 0 && (Bot != Mens.Bot || Alle.Num() != Mens.Botten))) Model = nullptr;
			else if (Wie == 0)
			{
				Mens.Botten = Alle.Num();
				Mens.Bot = Bot;
				Mens.Rust = Rust;
				Mens.Terug = Terug;
			}
		}
		if (!Model) UE_LOG(LogVlet, Warning, TEXT("Het model 'mens_%d' ontbreekt of zijn skelet klopt niet. Bouw het onderdeel 'eigen'"), Wie);
		if (!Model && Wie == 0) return;      // dan iedereen op de trage manier
		Modellen.Add(Model ? Model : Modellen[0].Get());
	}
	Mens.Modellen = Modellen;
}

/// Een mens in de kleren van het model: vast aan zijn plek in een boot, of los op de kaart.
UMeshComponent* AVletPawn::MaakMens(USceneComponent* Boot)
{
	UMeshComponent* M = nullptr;
	if (Mens.Er()) M = NewObject<UPoseableMeshComponent>(this);
	else M = NewObject<UProceduralMeshComponent>(this);
	M->SetMobility(EComponentMobility::Movable);
	M->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	M->SetupAttachment(Boot ? Boot : Wortel.Get());
	M->SetUsingAbsoluteLocation(!Boot);
	M->SetUsingAbsoluteRotation(!Boot);
	if (UPoseableMeshComponent* Pop = Cast<UPoseableMeshComponent>(M))
	{
		Pop->SetSkinnedAssetAndUpdate(Mens.Modellen[0]);
		Pop->BoundsScale = 2.2f;      // de maat is die in rust; zwemmend, zittend en met gestrekte armen steekt hij daarbuiten
		Pop->AddTickPrerequisiteActor(this);      // eerst zet Tick de botten, dan pas gaan ze naar de videokaart
	}
	M->RegisterComponent();
	if (UProceduralMeshComponent* Huid = Cast<UProceduralMeshComponent>(M)) if (KleedHuid(Huid, Spel->lijf(), TEXT("te_voet"))) TekenHuid(Huid, Spel->lijf(), true);
	ToonMensdeel(M, eigen::ZWEMVEST, false);
	return M;
}

/// Een deel van een mens (eigen::MensDeel) laten zien of weglaten, in elke versie van het model.
void AVletPawn::ToonMensdeel(UMeshComponent* M, int32 Deel, bool bZien)
{
	if (UProceduralMeshComponent* Huid = Cast<UProceduralMeshComponent>(M)) return Huid->SetMeshSectionVisible(Deel, bZien);
	UPoseableMeshComponent* Pop = Cast<UPoseableMeshComponent>(M);
	if (!Pop) return;
	const int32 Vak = Pop->GetMaterialIndex(FName(*FString::Printf(TEXT("mat_%d"), Deel)));
	if (Vak == INDEX_NONE) return;
	for (int32 Lod = 0; Lod < Pop->GetNumLODs(); Lod++) Pop->ShowMaterialSection(Vak, INDEX_NONE, bZien, Lod);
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
