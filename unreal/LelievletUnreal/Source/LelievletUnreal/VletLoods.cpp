// Wat er altijd in de botenloods is: de reservevlet met zijn oude schrammen, en de scouts die klussen. Wat ze doen rekent zeilkern/spel/vlet_loods.cpp uit.
#include "VletPawn.h"

#include "Camera/CameraComponent.h"
#include "Components/StaticMeshComponent.h"
#include "Materials/MaterialInstanceDynamic.h"
#include "VletHulp.h"

namespace
{
	constexpr double ZICHT = 4500.0;      // cm: van verder weg zie je geen schrammen
	const FColor ORANJE(0xE8, 0x70, 0x0A);
}

void AVletPawn::MaakReserve()
{
	Klus.Reserve = MaakLos(TEXT("vlet_romp"), true);
	const int32 Vak = Klus.Reserve->GetMaterialIndex(TEXT("bootkleur"));
	UMaterialInterface* Stof = LoadObject<UMaterialInterface>(nullptr, TEXT("/Game/Plas/materialen/M_bootkleur.M_bootkleur"), nullptr, LOAD_NoWarn | LOAD_Quiet);
	if (Vak == INDEX_NONE || !Stof) return;
	UMaterialInstanceDynamic* Beslag = UMaterialInstanceDynamic::Create(Stof, this);
	Beslag->SetVectorParameterValue(TEXT("Kleur"), FLinearColor::FromSRGBColor(ORANJE));
	Klus.Reserve->SetMaterial(Vak, Beslag);
}

void AVletPawn::TekenLoods()
{
	Klus.Reserve->SetWorldTransform(Omzetten(Spel->klus().reserve));
	const bool bDichtbij = FVector::Dist(Camera->GetComponentLocation(), Klus.Reserve->GetComponentLocation()) < ZICHT;
	TekenLaag(Klus.ReserveKrassen, Spel->reserve_schade(), Klus.Reserve, bDichtbij);
	TekenLopers(Klussers, Spel->klussers());
}
