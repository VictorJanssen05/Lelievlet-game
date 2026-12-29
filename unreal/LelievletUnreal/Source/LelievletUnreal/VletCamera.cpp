// De vier camerastanden: volgen, vrij, aan boord en van boven.
#include "VletPawn.h"

#include "Camera/CameraComponent.h"
#include "VletHulp.h"

void AVletPawn::ZetCamera(float DeltaSeconds)
{
	if (KijkEigen(DeltaSeconds) || KijkKlus() || KijkSchade()) return;
	// zelfde standen als in scripts/main.gd; hoeken in de assen van het spel
	const vletspel::Houding B = Spel->vaartuig();
	const bool bLoopt = Spel->te_voet();
	// te voet volgt de camera de schipper; zijn koers telt vanaf het noorden, hier vanaf het oosten
	const double Koers = bLoopt ? UE_DOUBLE_HALF_PI - Spel->loper_koers() : FMath::Atan2(-B.x.z, B.x.x);
	const Punt Wie = bLoopt ? Spel->loper() : B.plek;
	const double Oogpunt = bLoopt ? Spel->loper_oog() : 1.3;
	Punt Oog, Doel;
	FVector Boven = FVector::UpVector;
	KijkRust += DeltaSeconds;
	// de boot ligt ineens ergens anders (een les begint): meteen erachter gaan kijken
	if (Stand != ECamera::AanBoord && bKijkKlaar && FMath::Square(KijkDoel.x - Wie.x) + FMath::Square(KijkDoel.z - Wie.z) > 25.0) bKijkKlaar = bMenu;
	const double Schuin = Spel->schuin_achter(KijkAfstand);      // aan de steiger ligt de Avontuur achter je
	const bool bOgen = bLoopt && (Stand == ECamera::AanBoord || (Spel->meters().in_kajuit && Stand != ECamera::Boven));      // te voet door zijn eigen ogen
	if (!bKijkKlaar)
	{
		KijkRichting = Stand == ECamera::AanBoord && !bLoopt ? 0.0 : Koers + UE_DOUBLE_PI + Schuin;
		KijkHoogte = Stand == ECamera::AanBoord ? 0.05 : !bLoopt && Schuin != 0.0 ? 0.30 : 0.22;      // naast de boot kijk je over die van de buren heen
		KijkDoel = { Wie.x, Wie.y + Oogpunt, Wie.z };
	}
	if (bOgen)
	{
		// gekozen, of in de kajuit van de Thor: een camera achter hem zou daar in de wand zitten
		const double C = FMath::Cos(KijkHoogte);
		const double Golf = Spel->waterhoogte(Wie.x, Wie.z) + 0.25;      // wie zwemt houdt zijn hoofd boven water
		Oog = { Wie.x, Spel->meters().zwemt ? Golf : FMath::Max(Wie.y + Oogpunt + 0.45, Golf), Wie.z };
		Doel = { Oog.x - FMath::Cos(KijkRichting) * C, Oog.y - FMath::Sin(KijkHoogte), Oog.z + FMath::Sin(KijkRichting) * C };
		KijkDoel = { Wie.x, Wie.y + Oogpunt, Wie.z };
	}
	else if (Stand == ECamera::AanBoord)
	{
		const double Kant = Spel->aan_stuurboord() ? 1.0 : -1.0;
		const Punt P = Spel->aan_stuur() >= 0 ? Spel->motorboten()[Spel->aan_stuur()].oog : Punt{ -1.75, 1.45, 0.42 * Kant };
		Oog = { B.plek.x + B.x.x * P.x + B.y.x * P.y + B.z.x * P.z, B.plek.y + B.x.y * P.x + B.y.y * P.y + B.z.y * P.z, B.plek.z + B.x.z * P.x + B.y.z * P.y + B.z.z * P.z };
		const double H = Koers + KijkRichting, L = KijkHoogte - 0.05;
		Doel = { Oog.x + FMath::Cos(H) * FMath::Cos(L) * 10.0, Oog.y + FMath::Sin(L) * 10.0, Oog.z - FMath::Sin(H) * FMath::Cos(L) * 10.0 };
	}
	else if (Stand == ECamera::Boven)
	{
		Doel = Wie;
		Oog = { Doel.x, Doel.y + KijkAfstand * 3.0, Doel.z };
		Boven = Richting({ 0.0, 0.0, -1.0 });
	}
	else
	{
		if (Stand == ECamera::Volgen && KijkRust > (bLoopt ? 1.2 : 2.5) && (!bLoopt || Spel->loper_vaart() > 0.6))
		{
			double Bij = FMath::UnwindRadians(Koers + UE_DOUBLE_PI + (bLoopt ? 0.0 : Schuin) - KijkRichting);
			if (bLoopt) Bij *= FMath::SmoothStep(0.75, 0.95, FMath::Cos(Bij));      // opzij lopen gaat ten opzichte van de camera: draait die mee, dan blijf je tollen
			KijkRichting += Bij * FMath::Min(1.0, DeltaSeconds * 0.8);
		}
		// de boot blijft vast in beeld, alleen het deinen wordt gedempt
		KijkDoel.x = Wie.x;
		KijkDoel.z = Wie.z;
		KijkDoel.y = FMath::Lerp(KijkDoel.y, Wie.y + Oogpunt, FMath::Min(1.0, DeltaSeconds * 6.0));
		Doel = KijkDoel;
		const double C = FMath::Cos(KijkHoogte);
		Oog = { Doel.x + FMath::Cos(KijkRichting) * C * KijkAfstand, Doel.y + FMath::Sin(KijkHoogte) * KijkAfstand, Doel.z - FMath::Sin(KijkRichting) * C * KijkAfstand };
		if (bLoopt)      // niet door een muur heen achter hem gaan hangen
		{
			const double Vrij = FMath::Max(Spel->vrij_zicht(Doel, Oog), 0.6 / KijkAfstand);
			// aan het touw staat er een rij mensen om je heen: is er opzij geen plaats, dan kijkt hij over hun hoofden
			const double Hoger = Spel->helling().bezig && !Spel->helling().touw.empty() ? (1.0 - Vrij) * KijkAfstand * 0.6 : 0.0;
			Oog = { Doel.x + (Oog.x - Doel.x) * Vrij, Doel.y + (Oog.y - Doel.y) * Vrij + Hoger, Doel.z + (Oog.z - Doel.z) * Vrij };
		}
		Oog.y = FMath::Max(Oog.y, FMath::Max(Spel->waterhoogte(Oog.x, Oog.z), bLoopt ? Spel->grondhoogte(Oog.x, Oog.z) : -9.0) + 0.5);
	}
	bKijkKlaar = true;
	const FVector Van = Plek(Oog);
	const FQuat Opzij(FVector::UpVector, (bMenu && !bOnderweg) || (LesSchermOpen() && !Spel->in_les()) ? -0.24 : 0.0);      // naast het startmenu staat de boot rechts van het midden
	// in een RIB: het beeld wordt breder als je harder gaat, en schudt mee (zeilkern/spel/rib_gevoel.cpp)
	const vletspel::Meters& M = Spel->meters();
	const FQuat Kijk = Opzij * FRotationMatrix::MakeFromXZ(Plek(Doel) - Van, Boven).ToQuat();
	Camera->SetWorldLocationAndRotation(Van + Kijk.RotateVector(FVector(0.0, M.schud_opzij, M.schud_omhoog) * 100.0), Kijk);
	const float Hoek = KIJKHOEK + static_cast<float>(M.kijk_breder) * 1.25f;      // Godot telt de hoek van boven naar beneden, Unreal van links naar rechts
	if (!FMath::IsNearlyEqual(Camera->FieldOfView, Hoek, 0.01f)) Camera->SetFieldOfView(Hoek);
}
