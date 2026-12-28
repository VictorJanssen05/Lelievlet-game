// De botenhelling en de botenloods: de kar, de schuifdeuren, de bokken en het touw neerzetten waar het spel zegt dat ze staan, en -loodsfoto.
#include "VletPawn.h"

#include "Camera/CameraComponent.h"
#include "Components/RectLightComponent.h"
#include "Components/StaticMeshComponent.h"
#include "Misc/CommandLine.h"
#include "Misc/Parse.h"
#include "VletHulp.h"

namespace
{
	// de assen van het terrein: a langs de kade, d naar het water (Bron/motorboot_beeld.json)
	constexpr double Nul[2] = { -566.6, -68.4 }, Langs[2] = { -0.4132046, 0.9106383 }, Uit[2] = { 0.9106383, 0.4132046 };
	Punt OpKaart(double A, double D, double Hoog = 0.0) { return { Nul[0] + Langs[0] * A + Uit[0] * D, Hoog, Nul[1] + Langs[1] * A + Uit[1] * D }; }
	FVector2D OpTerrein(const Punt& P)
	{
		const double X = P.x - Nul[0], Z = P.z - Nul[1];
		return FVector2D(X * Langs[0] + Z * Langs[1], X * Uit[0] + Z * Uit[1]);
	}
	/// Zo staat de kijkrichting als je van hier naar daar kijkt (zoals In.lopen.kijk).
	double Kijkend(double DA, double DD) { return FMath::Atan2(Langs[1] * DA + Uit[1] * DD, -(Langs[0] * DA + Uit[0] * DD)); }

	void ZetNeer(UStaticMeshComponent* Deel, const vletspel::Houding& H)
	{
		if (Deel->GetVisibleFlag() != H.zichtbaar) Deel->SetVisibility(H.zichtbaar);
		if (H.zichtbaar) Deel->SetWorldTransform(Omzetten(H));
	}
}

void AVletPawn::MaakHelling()
{
	if (!Spel->helling().er)
	{
		if (Gebied == 0) UE_LOG(LogVlet, Warning, TEXT("De helling ontbreekt: geen kar, deuren of touw"));
		return;
	}
	const auto Los = [this](const FString& Naam)
	{
		UStaticMeshComponent* Deel = MaakModel(*Naam);
		Deel->SetUsingAbsoluteLocation(true);
		Deel->SetUsingAbsoluteRotation(true);
		Deel->SetUsingAbsoluteScale(true);      // zie MaakAnder
		return Deel;
	};
	Helling.Kar = Los(TEXT("loods_kar"));
	for (int32 I = 0; I < 4; I++) Helling.Wielen.Add(Los(TEXT("loods_wiel")));
	Helling.Deuren = { Los(TEXT("loods_deur_l")), Los(TEXT("loods_deur_r")) };
	for (int32 I = 1; I <= vletspel::HellingBeeld::PLEKKEN; I++)
	{
		Helling.Bokken.Add(Los(TEXT("loods_bok")));
		Helling.Nummers.Add(Los(FString::Printf(TEXT("loods_plek_%d"), I)));
		Helling.Nummers.Add(Los(FString::Printf(TEXT("loods_plek_%d_doel"), I)));
	}
	Helling.TouwPlek = NewObject<USceneComponent>(this);
	Helling.TouwPlek->SetMobility(EComponentMobility::Movable);
	Helling.TouwPlek->SetupAttachment(Wortel);
	Helling.TouwPlek->SetUsingAbsoluteLocation(true);
	Helling.TouwPlek->SetUsingAbsoluteRotation(true);
	Helling.TouwPlek->SetUsingAbsoluteScale(true);
	Helling.TouwPlek->RegisterComponent();
	// de tl-buizen (gereedschap/loods/inboedel.py, TL). Ze schijnen alleen omlaag, zodat er zonder schaduw geen licht op het dak of het erf komt
	FParse::Value(FCommandLine::Get(), TEXT("-loodslicht="), Helling.Licht);
	for (const FVector2D& Buis : { FVector2D(4.4, -17.2), FVector2D(4.4, -14.6), FVector2D(9.8, -17.2), FVector2D(9.8, -14.6) })
	{
		URectLightComponent* Lamp = NewObject<URectLightComponent>(this);
		Lamp->SetMobility(EComponentMobility::Movable);
		Lamp->SetupAttachment(Wortel);
		Lamp->SetUsingAbsoluteLocation(true);
		Lamp->SetUsingAbsoluteRotation(true);
		Lamp->SetUsingAbsoluteScale(true);
		Lamp->RegisterComponent();
		const FVector Hier = Plek(OpKaart(Buis.X, Buis.Y, 0.7 + 2.62)), Verder = Plek(OpKaart(Buis.X, Buis.Y + 1.0, 0.7 + 2.62));
		Lamp->SetWorldLocationAndRotation(Hier, FRotationMatrix::MakeFromXY(FVector::DownVector, Verder - Hier).ToQuat());
		Lamp->SetSourceWidth(120.0f);
		Lamp->SetSourceHeight(12.0f);
		Lamp->SetIntensityUnits(ELightUnits::Candelas);
		Lamp->SetAttenuationRadius(650.0f);
		Lamp->SetLightColor(FLinearColor(1.0f, 0.96f, 0.88f));
		Lamp->SetCastShadows(false);
		Helling.Lampen.Add(Lamp);
	}
}

void AVletPawn::TekenHelling()
{
	const vletspel::HellingBeeld& H = Spel->helling();
	if (!Helling.Kar || !H.er) return;
	ZetNeer(Helling.Kar, H.kar);
	for (int32 I = 0; I < 4; I++) ZetNeer(Helling.Wielen[I], H.wiel[I]);
	for (int32 I = 0; I < 2; I++) ZetNeer(Helling.Deuren[I], H.deur[I]);
	for (int32 I = 0; I < vletspel::HellingBeeld::PLEKKEN; I++)
	{
		ZetNeer(Helling.Bokken[I], H.bok[I]);
		for (int32 Geel = 0; Geel < 2; Geel++)
		{
			vletspel::Houding N = H.nummer[I];
			N.zichtbaar = N.zichtbaar && (H.doel == I) == (Geel == 1);
			ZetNeer(Helling.Nummers[I * 2 + Geel], N);
		}
	}
	// het touw ten opzichte van de kar: TekenLijnen maakt het dikker naarmate de camera verder van TouwPlek is
	Helling.TouwPlek->SetWorldLocation(Plek(H.kar.plek));
	std::vector<vletspel::Houding> Touw = H.touw;
	for (vletspel::Houding& T : Touw) T.plek = { T.plek.x - H.kar.plek.x, T.plek.y - H.kar.plek.y, T.plek.z - H.kar.plek.z };
	TekenLijnen(Helling.Touw, Touw, Helling.TouwPlek);
	// in elk dagdeel even licht in beeld: de belichting van de camera gaat 's avonds omhoog
	const float Sterkte = Helling.Licht * FMath::Pow(2.0f, 0.3f - Camera->PostProcessSettings.AutoExposureBias);
	const bool bDichtbij = !Helling.Lampen.IsEmpty() && FVector::DistSquared(Camera->GetComponentLocation(), Helling.Lampen[0]->GetComponentLocation()) < FMath::Square(4000.0);
	for (URectLightComponent* Lamp : Helling.Lampen)
	{
		if (Lamp->GetVisibleFlag() != bDichtbij) Lamp->SetVisibility(bDichtbij);
		if (!FMath::IsNearlyEqual(Lamp->Intensity, Sterkte)) Lamp->SetIntensity(Sterkte);
	}

	if (H.kijk != Helling.Kijk)      // net het touw of de kar gepakt
	{
		Helling.Kijk = H.kijk;
		if (Stand == ECamera::Boven) Stand = ECamera::Volgen;
		KijkRichting = H.kijk_richting;
		KijkHoogte = H.kijk_hoogte;
		KijkAfstand = H.kijk_afstand;
		KijkRust = 0.0;
	}
	else if (Helling.bBezig && !H.bezig) KijkAfstand = VaartuigAfstand();
	Helling.bBezig = H.bezig;
}

/// -loodsfoto: vaart boven de kar, trekt de vlet met hulp omhoog, duwt hem de loods in en parkeert hem. Dezelfde rit als in spel/test_helling.cpp.
void AVletPawn::HellingFotos(float DeltaSeconds)
{
	WalIn = vletspel::Invoer();
	const double Toen = ProefWacht;
	ProefWacht += DeltaSeconds;
	ProefTijd += DeltaSeconds;
	const vletspel::Meters& M = Spel->meters();
	const vletspel::HellingBeeld& H = Spel->helling();
	const FVector2D Boot = OpTerrein(Spel->boot().plek), Ik = OpTerrein(Spel->loper());
	const auto Verder = [this]() { ProefStap++; ProefTijd = 0.0; };
	const auto Nu = [&](double Tijd) { return ProefTijd - DeltaSeconds < Tijd && ProefTijd >= Tijd; };
	const auto Loop = [&](double A, double D)
	{
		const double DA = A - Ik.X, DD = D - Ik.Y;
		if (FMath::Sqrt(DA * DA + DD * DD) < 0.2) return Verder();
		WalIn.lopen.vooruit = 1.0;
		WalIn.lopen.kijk = Kijkend(DA, DD);
	};
	const auto Duw = [&](double A, double D)
	{
		const double DA = A - Boot.X, DD = D - Boot.Y;
		if (FMath::Sqrt(DA * DA + DD * DD) < 0.25) return Verder();
		// het sleepoog zit aan -x van de kar
		const double Hoek = FMath::Atan2(-(H.kar.x.x * Langs[0] + H.kar.x.z * Langs[1]), H.kar.x.x * Uit[0] + H.kar.x.z * Uit[1]);
		const double Mis = FMath::UnwindRadians(FMath::Atan2(DA, -DD) - Hoek);
		WalIn.lopen.opzij = Mis > 0.03 ? -1.0 : Mis < -0.03 ? 1.0 : 0.0;
		WalIn.lopen.vooruit = FMath::Abs(Mis) < 0.12 ? 1.0 : 0.0;
	};
	const double Opzij = Ik.X > 20.9 ? 23.6 : 17.4;
	if (Klus.bFoto && Toen < 20.0 && ProefWacht >= 20.0) GeefVlet(0.6);
	switch (ProefStap)
	{
	case 0:
		if (ProefWacht < 25.0) break;      // eerst alles laten laden
		{
			const Punt P = OpKaart(20.9, 7.0);
			Spel->zet_start(P.x, P.z, FMath::RadiansToDegrees(FMath::Atan2(-Uit[0], Uit[1])));
		}
		bKijkKlaar = false;
		Verder();
		break;
	case 1:
		if (Nu(0.3)) WalIn.zwaard = WalIn.hijs_groot = WalIn.hijs_fok = true;
		if (ProefTijd > 0.5) WalIn.grootschoot = -1.0;
		if (M.vast != 0) Verder();
		break;
	case 2:
		if (Nu(3.0)) Foto(TEXT("loods_1_op_de_kar"));
		if (!Nu(3.5)) break;
		WalIn.in_uit = true;
		Verder();
		break;
	case 3: Loop(Opzij, -8.0); break;
	case 4: Loop(Opzij, -14.8); break;
	case 5: Loop(21.1, -15.0); break;
	case 6:
		if (Nu(0.2)) WalIn.gebruiken = true;
		if (Nu(1.0)) WalIn.lopen.springen = true;      // om hulp roepen
		if (ProefTijd > 1.5) WalIn.lopen.vooruit = 1.0;
		if (Nu(4.0)) Foto(TEXT("loods_2_alleen_trekken"));
		if (Nu(14.0)) Foto(TEXT("loods_3_samen_trekken"));
		if (Boot.Y < -16.85 && ProefTijd > 14.5 && !H.bezig) Verder();
		break;
	case 7: Loop(22.8, -17.5); break;
	case 8:
		if (Nu(0.2)) WalIn.gebruiken = true;
		if (Nu(1.5)) Foto(TEXT("loods_4_mast_eraf"));
		if (Nu(2.0)) Verder();
		break;
	case 9: Duw(17.8, -15.7); break;
	case 10:
		if (Nu(1.0)) Foto(TEXT("loods_5_door_de_deur"));
		Duw(10.2, -15.7);
		break;
	case 11:
		if (Nu(0.2)) WalIn.gebruiken = true;
		if (ProefTijd > 1.0 && H.bok[1].zichtbaar && !H.bezig) Verder();
		break;
	case 12: Loop(12.7, -12.0); break;      // achter de boot langs
	case 13: Loop(12.65, -14.5); break;
	case 14: Loop(9.8, -15.4); break;
	default:
		if (Klus.bFoto && ProefWacht < 350.0) return KlusFotos(DeltaSeconds);
		KijkRichting = Kijkend(-1.0, 0.15);
		KijkHoogte = 0.12;
		KijkRust = 0.0;
		if (ProefTijd > 3.5) KijkRichting = Kijkend(-0.8, -1.0);      // naar de werkbank
		if (Nu(3.0)) Foto(TEXT("loods_6_geparkeerd"));
		if (Nu(6.0)) Foto(TEXT("loods_7_klussers"));
		break;
	}
	if ((ProefStap > 14 && ProefTijd > 7.0) || (ProefStap <= 14 && ProefWacht >= 280.0))
	{
		UE_LOG(LogVlet, Display, TEXT("Foto's van de loods klaar na %.0f s, bij stap %d, boot op %.1f, %.1f"), ProefWacht, ProefStap, Boot.X, Boot.Y);
		Stoppen();
	}
}
