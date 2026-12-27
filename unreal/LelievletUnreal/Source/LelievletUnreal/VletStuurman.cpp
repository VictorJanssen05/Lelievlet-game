// De stuurman tekenen: zijn vorm komt elk beeld uit de zeilkern (stuurman.cpp), zijn kleren uit het model vlet_stuurman.
#include "VletPawn.h"

#include "Camera/CameraComponent.h"
#include "VletHuid.h"

namespace
{
	constexpr double VER = 6000.0;      // cm, verder weg zie je zijn handen niet
}

void AVletPawn::MaakStuurman()
{
	Stuurman = NewObject<UProceduralMeshComponent>(this);
	Stuurman->SetMobility(EComponentMobility::Movable);
	Stuurman->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	Stuurman->SetupAttachment(Wortel);
	Stuurman->RegisterComponent();
}

/// Een andere soort boot heeft zijn eigen stuurman, met zijn eigen houdingen.
void AVletPawn::KleedStuurman(const TCHAR* Model)
{
	Stuurman->ClearAllMeshSections();
	if (KleedHuid(Stuurman, Spel->stuurman(), Model)) TekenStuurman(true);
	KleedZeiler(Stuurman, Spel->profiel().zeiler);
}

void AVletPawn::TekenStuurman(bool bEersteKeer)
{
	Stuurman->SetVisibility(!Spel->te_voet() && Spel->aan_stuur() < 0);      // jij bent de stuurman
	if (!bEersteKeer && (!Spel->stuurman_nieuw() || FVector::Dist(Camera->GetComponentLocation(), Wortel->GetComponentLocation()) > VER)) return;
	TekenHuid(Stuurman, Spel->stuurman(), bEersteKeer);
}
