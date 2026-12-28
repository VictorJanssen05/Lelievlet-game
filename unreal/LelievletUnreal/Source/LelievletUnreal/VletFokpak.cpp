// Het fokkenpakketje: de gestreken fok opgerold tegen de voorstag (zeilkern/spel/vlet_fokpak.cpp).
#include "Components/StaticMeshComponent.h"
#include "Engine/StaticMesh.h"
#include "ProceduralMeshComponent.h"
#include "VletHulp.h"
#include "VletPawn.h"

using namespace vletunreal;

static void VulPak(UProceduralMeshComponent* Mesh, int32 Nr, const vletspel::Zeil& Doek, const vletspel::ZeilVorm& Vorm)
{
	TArray<FVector> Punten, Normalen;
	TArray<FVector2D> Uv;
	TArray<FColor> Kleuren;
	for (size_t I = 0; I < Doek.punten.size(); I++)
	{
		Punten.Add(Plek(Doek.punten[I]));
		Normalen.Add(Richting(Doek.normalen[I]));
		Uv.Add(FVector2D(Vorm.uv_bb[I * 2], Vorm.uv_bb[I * 2 + 1]));
		Kleuren.Add(FColor(70, 70, 70));      // als de druk op het zeil aan staat: hier staat geen druk op
	}
	TArray<int32> Driehoeken;
	const std::vector<int32_t>& D = Vorm.driehoeken_bb;
	for (size_t T = 0; T + 2 < D.size(); T += 3) Driehoeken.Append({ D[T], D[T + 2], D[T + 1] });      // Unreal telt de hoeken andersom
	Mesh->CreateMeshSection(Nr, Punten, Driehoeken, Normalen, Uv, Kleuren, TArray<FProcMeshTangent>(), false);
}

/// Van je eigen boot of van een ander. Zeil is de bakboordkant van zijn fok: het pakketje heeft dezelfde stof.
void AVletPawn::TekenFokpak(FFokpak& F, const vletspel::Houding& H, bool bSchouw, USceneComponent* Boot, const UProceduralMeshComponent* Zeil)
{
	if (!F.Doek && !H.zichtbaar) return;
	const bool bNieuw = !F.Doek;
	if (bNieuw)
	{
		F.Doek = NewObject<UProceduralMeshComponent>(this);
		F.Doek->SetMobility(EComponentMobility::Movable);
		F.Doek->SetCollisionEnabled(ECollisionEnabled::NoCollision);
		F.Doek->SetupAttachment(Boot);
		F.Doek->RegisterComponent();
		F.Doek->SetMaterial(1, LaadModel(TEXT("lijn"))->GetMaterial(0));      // hetzelfde touw als de schoten
	}
	F.Doek->SetVisibility(H.zichtbaar);
	if (!H.zichtbaar) return;
	if (bNieuw || F.bSchouw != bSchouw)
	{
		const vletspel::FokPak& Pak = vletspel::VletSpel::fokpak(bSchouw);
		VulPak(F.Doek, 0, Pak.doek, Pak.doek_vorm);
		VulPak(F.Doek, 1, Pak.touw, Pak.touw_vorm);
		F.bSchouw = bSchouw;
	}
	if (UMaterialInterface* Stof = Zeil->GetMaterial(0); Stof != F.Doek->GetMaterial(0)) F.Doek->SetMaterial(0, Stof);
	F.Doek->SetRelativeTransform(Omzetten(H));
}
