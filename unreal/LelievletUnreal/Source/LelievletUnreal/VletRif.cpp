// Het rolrif: het doek om de giek en de losse bindsels erboven (zeilkern/spel/vlet_rif.cpp). Alleen iets te doen als er een rif in zit.
#include "Components/StaticMeshComponent.h"
#include "ProceduralMeshComponent.h"
#include "VletHulp.h"
#include "VletPawn.h"

using namespace vletunreal;

/// Van je eigen boot of van een ander. Rol leeg: er valt niets te tonen. Lijn is de rijglijn van een heel zeil.
void AVletPawn::TekenRif(FRifDoek& F, const vletspel::RifRol* Rol, UStaticMeshComponent* Giek, UStaticMeshComponent* Lijn, const UProceduralMeshComponent* Zeil)
{
	const bool bEr = Rol && Rol->er;
	if (!F.Doek && !bEr) return;
	if (!F.Doek)
	{
		F.Doek = NewObject<UProceduralMeshComponent>(this);
		F.Doek->SetMobility(EComponentMobility::Movable);
		F.Doek->SetCollisionEnabled(ECollisionEnabled::NoCollision);
		F.Doek->SetupAttachment(Giek);
		F.Doek->RegisterComponent();
		for (size_t I = 0; I < Rol->bindsels.size(); I++)
		{
			UStaticMeshComponent* Stuk = MaakModel(TEXT("bindsel"));
			Stuk->AttachToComponent(Lijn, FAttachmentTransformRules::KeepRelativeTransform);
			F.Bindsels.Add(Stuk);
		}
	}
	F.Doek->SetVisibility(bEr);
	if (bEr) Lijn->SetVisibility(false);
	for (int32 I = 0; I < F.Bindsels.Num(); I++) F.Bindsels[I]->SetVisibility(bEr && Rol->bindsels[I].zichtbaar);
	if (!bEr) return;
	const vletspel::RifRol& R = *Rol;
	if (UMaterialInterface* Stof = Zeil->GetMaterial(0); Stof != F.Doek->GetMaterial(0)) F.Doek->SetMaterial(0, Stof);      // van een andere boot
	if (F.Getekend == R.m) return;
	F.Getekend = R.m;
	for (int32 I = 0; I < F.Bindsels.Num(); I++) F.Bindsels[I]->SetRelativeTransform(Omzetten(R.bindsels[I]));

	TArray<FVector> Punten, Normalen;
	TArray<FVector2D> Uv;
	TArray<FColor> Kleuren;
	for (size_t I = 0; I < R.doek.punten.size(); I++)
	{
		Punten.Add(Plek(R.doek.punten[I]));
		Normalen.Add(Richting(R.doek.normalen[I]));
		Uv.Add(FVector2D(R.vorm.uv_bb[I * 2], R.vorm.uv_bb[I * 2 + 1]));
		Kleuren.Add(FColor(70, 70, 70));      // als de druk op het zeil aan staat: op de rol staat geen druk
	}
	TArray<int32> Driehoeken;
	const std::vector<int32_t>& D = R.vorm.driehoeken_bb;
	for (size_t T = 0; T + 2 < D.size(); T += 3) Driehoeken.Append({ D[T], D[T + 2], D[T + 1] });      // Unreal telt de hoeken andersom
	F.Doek->CreateMeshSection(0, Punten, Driehoeken, Normalen, Uv, Kleuren, TArray<FProcMeshTangent>(), false);
}
