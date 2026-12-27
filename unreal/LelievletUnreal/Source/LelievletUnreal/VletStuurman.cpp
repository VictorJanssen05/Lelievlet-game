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
	if (KleedHuid(Stuurman, Spel->stuurman(), TEXT("stuurman"))) TekenStuurman(true);
}

void AVletPawn::TekenStuurman(bool bEersteKeer)
{
	Stuurman->SetVisibility(!Spel->te_voet() && Spel->aan_stuur() < 0);      // jij bent de stuurman
	if (!bEersteKeer && (!Spel->stuurman_nieuw() || FVector::Dist(Camera->GetComponentLocation(), Wortel->GetComponentLocation()) > VER)) return;
	TekenHuid(Stuurman, Spel->stuurman(), bEersteKeer);
}
