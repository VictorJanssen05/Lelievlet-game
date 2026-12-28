// Een mens maken en laten bewegen. Met het model met skelet (plas/mensen.py) rekent de videokaart zijn huid uit en gaan er per beeld 27 botten
// heen; zonder dat model, of met -zonder=skelet, gaan alle 18.000 punten naar de videokaart (VletHuid.h).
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

void FVletMens::Lees(const TCHAR* Naam, int32 Aantal)
{
	*this = FVletMens();
	USkeletalMesh* Gevonden = LoadObject<USkeletalMesh>(nullptr, *FString::Printf(TEXT("/Game/Plas/vlet/%s.%s"), Naam, Naam), nullptr, LOAD_NoWarn | LOAD_Quiet);
	if (!Gevonden) return;
	const FReferenceSkeleton& Skelet = Gevonden->GetRefSkeleton();
	TArray<FTransform> Alle = Skelet.GetRefBonePose();      // eerst ten opzichte van zijn ouder; ouders staan altijd voor hun kinderen
	for (int32 I = 0; I < Alle.Num(); I++) if (const int32 Ouder = Skelet.GetParentIndex(I); Ouder != INDEX_NONE) Alle[I] = Alle[I] * Alle[Ouder];
	for (int32 I = 0; I < Aantal; I++)
	{
		const int32 Nr = Skelet.FindBoneIndex(FName(*FString::Printf(TEXT("bot_%d"), I)));
		const int32 Ouder = Nr == INDEX_NONE ? INDEX_NONE : Skelet.GetParentIndex(Nr);
		if (Nr == INDEX_NONE || (Ouder != INDEX_NONE && Skelet.GetBoneName(Ouder).ToString().StartsWith(TEXT("bot_"))))
		{
			*this = FVletMens();
			return;
		}
		Bot.Add(Nr);
		Rust.Add(Alle[Nr]);
		Terug.Add(Ouder == INDEX_NONE ? FTransform::Identity : Alle[Ouder].Inverse());
	}
	Botten = Alle.Num();
	Model = Gevonden;
}

void FVletMens::Buig(UPoseableMeshComponent* Pop, const float* Standen) const
{
	if (!Pop || Pop->BoneSpaceTransforms.Num() != Botten) return;
	// een punt gaat van rust naar het bot en met het bot mee; de draai van de zeilkern zit daartussen
	for (int32 I = 0; I < Bot.Num(); I++) Pop->BoneSpaceTransforms[Bot[I]] = Rust[I] * Draai(&Standen[I * PER_BOT]) * Terug[I];
	Pop->MarkRefreshTransformDirty();
}

/// Een keer, bij het laden: het model zoeken en onthouden waar elk bot in rust staat.
void AVletPawn::LeesMens()
{
	Mens = FVletMens();
	if (Zonder(TEXT("skelet"))) return;
	Mens.Lees(TEXT("mens"), static_cast<int32>(Spel->lijf().stand_nu().size()) / PER_BOT);
	if (!Mens.Er())      // dan iedereen op de trage manier
	{
		UE_LOG(LogVlet, Warning, TEXT("Het model 'mens' ontbreekt of zijn skelet klopt niet. Bouw het onderdeel 'eigen'"));
	}
}

/// Een mens in de kleren van eigen::Zeiler(): vast aan zijn plek in een boot, of los op de kaart.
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
	M->SetUsingAbsoluteScale(!Boot);      // zie MaakAnder
	if (UPoseableMeshComponent* Pop = Cast<UPoseableMeshComponent>(M))
	{
		Pop->SetSkinnedAssetAndUpdate(Mens.Model);
		Pop->BoundsScale = 2.2f;      // de maat is die in rust; zwemmend, zittend en met gestrekte armen steekt hij daarbuiten
		Pop->AddTickPrerequisiteActor(this);      // eerst zet Tick de botten, dan pas gaan ze naar de videokaart
	}
	M->RegisterComponent();
	if (UProceduralMeshComponent* Huid = Cast<UProceduralMeshComponent>(M)) if (KleedHuid(Huid, Spel->lijf(), TEXT("te_voet"))) TekenHuid(Huid, Spel->lijf(), true);
	KleedZeiler(M, eigen::Zeiler());      // zo is hij nooit grijs en wit, zoals het model zelf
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
	if (static_cast<int32>(Botten.size()) == Mens.Bot.Num() * PER_BOT) Mens.Buig(Pop, Botten.data());
}
