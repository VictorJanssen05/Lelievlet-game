// De vier camerastanden: volgen, vrij, aan boord en van boven.
#include "VletPawn.h"

#include "Camera/CameraComponent.h"
#include "VletHulp.h"

void AVletPawn::ZetCamera(float DeltaSeconds)
{
	// zelfde standen als in scripts/main.gd; hoeken in de assen van het spel
	const vletspel::Houding B = Spel->boot();
	const double Koers = FMath::Atan2(-B.x.z, B.x.x);
	Punt Oog, Doel;
	FVector Boven = FVector::UpVector;
	KijkRust += DeltaSeconds;
	// de boot ligt ineens ergens anders (een les begint): meteen erachter gaan kijken
	if (Stand != ECamera::AanBoord && bKijkKlaar && FMath::Square(KijkDoel.x - B.plek.x) + FMath::Square(KijkDoel.z - B.plek.z) > 25.0) bKijkKlaar = bMenu;
	if (!bKijkKlaar)
	{
		KijkRichting = Stand == ECamera::AanBoord ? 0.0 : Koers + UE_DOUBLE_PI;
		KijkHoogte = Stand == ECamera::AanBoord ? 0.05 : 0.22;
		KijkDoel = { B.plek.x, B.plek.y + 1.3, B.plek.z };
	}
	if (Stand == ECamera::AanBoord)
	{
		const double Kant = Spel->deel(vletspel::MENSEN_SB).zichtbaar ? 1.0 : -1.0;
		const Punt P{ -1.75, 1.45, 0.42 * Kant };
		Oog = { B.plek.x + B.x.x * P.x + B.y.x * P.y + B.z.x * P.z, B.plek.y + B.x.y * P.x + B.y.y * P.y + B.z.y * P.z, B.plek.z + B.x.z * P.x + B.y.z * P.y + B.z.z * P.z };
		const double H = Koers + KijkRichting, L = KijkHoogte - 0.05;
		Doel = { Oog.x + FMath::Cos(H) * FMath::Cos(L) * 10.0, Oog.y + FMath::Sin(L) * 10.0, Oog.z - FMath::Sin(H) * FMath::Cos(L) * 10.0 };
	}
	else if (Stand == ECamera::Boven)
	{
		Doel = B.plek;
		Oog = { Doel.x, Doel.y + KijkAfstand * 3.0, Doel.z };
		Boven = Richting({ 0.0, 0.0, -1.0 });
	}
	else
	{
		if (Stand == ECamera::Volgen && KijkRust > 2.5)
		{
			KijkRichting += FMath::UnwindRadians(Koers + UE_DOUBLE_PI - KijkRichting) * FMath::Min(1.0, DeltaSeconds * 0.8);
		}
		// de boot blijft vast in beeld, alleen het deinen wordt gedempt
		KijkDoel.x = B.plek.x;
		KijkDoel.z = B.plek.z;
		KijkDoel.y = FMath::Lerp(KijkDoel.y, B.plek.y + 1.3, FMath::Min(1.0, DeltaSeconds * 6.0));
		Doel = KijkDoel;
		const double C = FMath::Cos(KijkHoogte);
		Oog = { Doel.x + FMath::Cos(KijkRichting) * C * KijkAfstand, Doel.y + FMath::Sin(KijkHoogte) * KijkAfstand, Doel.z - FMath::Sin(KijkRichting) * C * KijkAfstand };
		Oog.y = FMath::Max(Oog.y, Spel->waterhoogte(Oog.x, Oog.z) + 0.5);
	}
	bKijkKlaar = true;
	const FVector Van = Plek(Oog);
	const FQuat Opzij(FVector::UpVector, (bMenu && !bOnderweg) || (LesSchermOpen() && !Spel->in_les()) ? -0.24 : 0.0);      // naast het startmenu staat de boot rechts van het midden
	Camera->SetWorldLocationAndRotation(Van, Opzij * FRotationMatrix::MakeFromXZ(Plek(Doel) - Van, Boven).ToQuat());
}
