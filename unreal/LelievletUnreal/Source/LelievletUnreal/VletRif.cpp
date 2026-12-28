// Het rolrif: het doek om de giek en de losse bindsels erboven (zeilkern/spel/vlet_rif.cpp). Alleen iets te doen als er een rif in zit.
#include "Components/StaticMeshComponent.h"
#include "ProceduralMeshComponent.h"
#include "VletHulp.h"
#include "VletPawn.h"

using namespace vletunreal;

void AVletPawn::TekenRif()
{
	const vletspel::RifRol& R = Spel->rif_rol();
	const bool bEr = R.er && Spel->deel(vletspel::RIJGLIJN).zichtbaar;      // in de loods is de mast eraf
	if (!RifDoek && !bEr) return;
	if (!RifDoek)
	{
		RifDoek = NewObject<UProceduralMeshComponent>(this);
		RifDoek->SetMobility(EComponentMobility::Movable);
		RifDoek->SetCollisionEnabled(ECollisionEnabled::NoCollision);
		RifDoek->SetupAttachment(Delen[vletspel::GIEK]);
		RifDoek->RegisterComponent();
		for (size_t I = 0; I < R.bindsels.size(); I++)
		{
			UStaticMeshComponent* Stuk = MaakModel(TEXT("bindsel"));
			Stuk->AttachToComponent(Delen[vletspel::RIJGLIJN], FAttachmentTransformRules::KeepRelativeTransform);
			Bindsels.Add(Stuk);
		}
	}
	RifDoek->SetVisibility(bEr);
	if (bEr) Delen[vletspel::RIJGLIJN]->SetVisibility(false);      // die is voor een heel zeil
	for (int32 I = 0; I < Bindsels.Num(); I++) Bindsels[I]->SetVisibility(bEr && R.bindsels[I].zichtbaar);
	if (!bEr) return;
	if (UMaterialInterface* Stof = Zeilen[0]->GetMaterial(0); Stof != RifDoek->GetMaterial(0)) RifDoek->SetMaterial(0, Stof);      // van een andere boot
	if (RifGetekend == R.m) return;
	RifGetekend = R.m;
	for (int32 I = 0; I < Bindsels.Num(); I++) Bindsels[I]->SetRelativeTransform(Omzetten(R.bindsels[I]));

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
	RifDoek->CreateMeshSection(0, Punten, Driehoeken, Normalen, Uv, Kleuren, TArray<FProcMeshTangent>(), false);
}
