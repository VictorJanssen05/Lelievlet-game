// De zeillessen en parkoersen in Unreal: toetsen en muis naar het scherm van de lessen, en boeien, steigers en de drenkeling op het water.
#include "VletPawn.h"

#include "Camera/CameraComponent.h"
#include "Components/StaticMeshComponent.h"
#include "Engine/Engine.h"
#include "Engine/GameViewportClient.h"
#include "Engine/StaticMesh.h"
#include "GameFramework/PlayerController.h"
#include "InputCoreTypes.h"
#include "Misc/ConfigCacheIni.h"
#include "VletHulp.h"
#include "VletRedding.h"

namespace
{
	const TCHAR* const LES_VAK = TEXT("Vlet.Lessen");
	const TCHAR* const LES_REGEL = TEXT("Voortgang");
	const TCHAR* const SOORT_NAAM[vletspel::Voorwerp::SOORTEN] = { TEXT("les_boei_geel"), TEXT("les_boei_rood"), TEXT("les_boei_groen"), TEXT("les_boei_oranje"), TEXT("les_boei_wit"),
		TEXT("les_drenkeling"), TEXT("les_mikpunt"), TEXT("les_dek") };
	constexpr double DEK_LANG = 3.0;      // m, zo lang is les_dek
	constexpr double PAAL_OM = 4.0, PAAL_UIT = 0.8;      // m tussen de palen, en van het midden van de steiger
}

void AVletPawn::MaakSpullen()
{
	FString Regel;
	if (!bLesFoto) GConfig->GetString(LES_VAK, LES_REGEL, Regel, GGameUserSettingsIni);
	Voortgang = TCHAR_TO_UTF8(*Regel);
	Spel->zet_voortgang(Voortgang);
	if (!bLesFoto) Bouw.Lees(*Spel);
	DoelPijl = MaakModel(TEXT("les_pijl"), false);
	DoelPijl->SetUsingAbsoluteLocation(true);
	DoelPijl->SetUsingAbsoluteRotation(true);
	DoelPijl->SetUsingAbsoluteScale(true);
	DoelPijl->SetVisibility(false);
}

/// Wat er in het startmenu achter Zeillessen en Parkoersen staat.
FString AVletPawn::MenuStand(bool bParkoersen) const { return UTF8_TO_TCHAR(Spel->menu_stand(bParkoersen).c_str()); }

void AVletPawn::OpenLessen()
{
	if (!bMenu) return;
	if (Gebied > 0) return Reis(0, TEXT("lessen"));      // de lessen en parkoersen zijn op de plas
	HaalMenuWeg();
	bOnderweg = false;
	Stand = ECamera::Volgen;
	Spel->open_lessen();
}

void AVletPawn::OpenParkoersen()
{
	if (!bMenu) return;
	if (Gebied > 0) return Reis(0, TEXT("parkoersen"));
	HaalMenuWeg();
	bOnderweg = false;
	Stand = ECamera::Volgen;
	Spel->open_parkoersen();
}

void AVletPawn::ZetMuis(bool bAan)
{
	APlayerController* Speler = GetWorld()->GetFirstPlayerController();
	if (!Speler || bAan == bLesMuis) return;
	bLesMuis = bAan;
	if (bAan)
	{
		FInputModeGameAndUI Bediening;
		Bediening.SetHideCursorDuringCapture(false);
		Speler->SetInputMode(Bediening);
	}
	else Speler->SetInputMode(FInputModeGameOnly());
	Speler->SetShowMouseCursor(bAan);
}

vletspel::SchermInvoer AVletPawn::LeesScherm()
{
	vletspel::SchermInvoer In;
	const APlayerController* Speler = Cast<APlayerController>(GetController());
	if (!Speler) return In;
	const auto Tik = [&](std::initializer_list<FKey> Toetsen) { for (const FKey& K : Toetsen) if (Speler->WasInputKeyJustPressed(K)) return 1; return 0; };
	if (Typt())      // de toetsen komen dan binnen via TypLetter en TypToets
	{
		In.toets = NieuweToets;
		In.getypt = TCHAR_TO_UTF8(*Getypt);
		In.wis = Gewist;
		In.ok = bTypKlaar;
		In.terug = bTypTerug;
	}
	else In.ok = Tik({ EKeys::Enter, EKeys::SpaceBar, EKeys::Gamepad_FaceButton_Bottom }) != 0;
	if (LesSchermOpen() && !Typt())      // tijdens het varen zijn dit de toetsen van de boot
	{
		In.op = Tik({ EKeys::Down, EKeys::S, EKeys::Gamepad_DPad_Down, EKeys::Gamepad_LeftStick_Down }) - Tik({ EKeys::Up, EKeys::W, EKeys::Gamepad_DPad_Up, EKeys::Gamepad_LeftStick_Up });
		In.opzij = Tik({ EKeys::Right, EKeys::D, EKeys::Gamepad_DPad_Right, EKeys::Gamepad_LeftStick_Right }) - Tik({ EKeys::Left, EKeys::A, EKeys::Gamepad_DPad_Left, EKeys::Gamepad_LeftStick_Left });
		In.terug = Tik({ EKeys::Escape, EKeys::BackSpace, EKeys::Gamepad_FaceButton_Right }) != 0;
	}
	int32 Breed = 0, Hoog = 0;
	Speler->GetViewportSize(Breed, Hoog);
	float X = -1.0f, Y = -1.0f;
	if (Hoog > 0 && Speler->GetMousePosition(X, Y))
	{
		const FVector2D Nu(X * 1080.0 / Hoog, Y * 1080.0 / Hoog);
		In.muis = !Nu.Equals(MuisWas, 0.5);
		MuisWas = Nu;
		In.x = Nu.X;
		In.y = Nu.Y;
		In.klik = !PadStuur.wiel_met_muis() && Tik({ EKeys::LeftMouseButton }) != 0;
	}
	if (LesSchermOpen()) Bouw.Invoer(*Speler, In);
	return In;
}

/// Elk beeld, voor het varen. Zijn de lessen net dichtgegaan, dan komt het startmenu terug.
void AVletPawn::WerkLessenBij(float DeltaSeconds)
{
	if (!LesOpen())
	{
		if (!bLessen) return;
		bLessen = false;
		LesLijst.clear();
		ZetMuis(false);
		if (bInstellen)      // daar kom je uit het menu
		{
			bInstellen = false;
			OpenMenu();
			return;
		}
		if (Spel->vrij_verder()) bOnderweg = true;
		if (bOnderweg || Spel->samen()) return;      // samen zeilen: gewoon verder waar je bent
		OpenMenu();
		BeginPlek();      // na het menu: daar vaart de boot achter
		return;
	}
	bLessen = true;
	bInstellen = Spel->instellen() || Spel->eigen_open();
	int32 Breed = 1920, Hoog = 1080;
	if (const APlayerController* Speler = Cast<APlayerController>(GetController())) Speler->GetViewportSize(Breed, Hoog);
	FVector Kijk = Camera->GetForwardVector();
	if (FMath::Abs(Kijk.Z) > 0.95) Kijk = Camera->GetUpVector();      // recht van boven: wat boven in beeld ligt
	const vletspel::SchermInvoer In = LeesScherm();
	LesLijst = Spel->scherm(Hoog > 0 ? Breed * 1080.0 / Hoog : 1920.0, DeltaSeconds, In, bController, Kijk.X, Kijk.Y);
	ZetMuis(LesSchermOpen() || Paneel.aan());
	if (bInstellen) BewaarInstellingen();
	Bouw.Bewaar(*Spel);
	const std::string Nu = Spel->voortgang();
	if (Nu != Voortgang)
	{
		Voortgang = Nu;
		if (bLesFoto) return;
		GConfig->SetString(LES_VAK, LES_REGEL, UTF8_TO_TCHAR(Nu.c_str()), GGameUserSettingsIni);
		GConfig->Flush(false, GGameUserSettingsIni);
	}
}

void AVletPawn::TekenSpullen()
{
	int32 Versie = 0;
	const std::vector<vletspel::Voorwerp>& Lijst = Spel->voorwerpen(Versie);
	const auto Zet = [this](const TCHAR* Naam, const vletspel::Voorwerp& V)
	{
		UStaticMeshComponent* Deel = MaakModel(Naam);
		Deel->SetUsingAbsoluteLocation(true);
		Deel->SetUsingAbsoluteRotation(true);
		Deel->SetUsingAbsoluteScale(true);
		Deel->SetWorldLocationAndRotation(Plek(V.plek), FRotator(0.0, -FMath::RadiansToDegrees(V.draai), 0.0));
		Spullen.Add(Deel);
		return Deel;
	};
	if (Versie != SpullenVersie)
	{
		SpullenVersie = Versie;
		for (UStaticMeshComponent* Deel : Spullen) if (Deel) Deel->DestroyComponent();
		Spullen.Reset();
		// eerst één component per voorwerp, in dezelfde volgorde; daarna het dek en de palen van de steigers
		for (const vletspel::Voorwerp& V : Lijst)
		{
			UStaticMeshComponent* Deel = Zet(SOORT_NAAM[V.soort], V);
			if (V.soort == vletspel::Voorwerp::STEIGER || V.soort == vletspel::Voorwerp::DRENKELING) Deel->SetVisibility(false);      // het dek ligt hieronder, in stukken; de drenkeling is een mens (spel/drenkeling.cpp)
		}
		for (const vletspel::Voorwerp& V : Lijst)
		{
			if (V.soort != vletspel::Voorwerp::STEIGER) continue;
			const double C = FMath::Cos(V.draai), S = -FMath::Sin(V.draai);      // langs de steiger, in x en z van het spel
			const int32 Stukken = FMath::Max(1, FMath::RoundToInt32(V.lengte / DEK_LANG));      // dan blijven de planken even breed
			for (int32 Nr = 0; Nr < Stukken; Nr++)
			{
				const double K = ((Nr + 0.5) / Stukken - 0.5) * V.lengte;
				vletspel::Voorwerp Dek = V;
				Dek.plek = { V.plek.x + C * K, V.plek.y, V.plek.z + S * K };
				Zet(TEXT("les_dek"), Dek)->SetWorldScale3D(FVector(V.lengte / Stukken / DEK_LANG, 1.0, 1.0));
			}
			for (double K = -V.lengte * 0.5; K <= V.lengte * 0.5 + 0.01; K += PAAL_OM)
			{
				for (const double Kant : { -PAAL_UIT, PAAL_UIT })
				{
					vletspel::Voorwerp Paal = V;
					Paal.plek = { V.plek.x + C * K - S * Kant, V.plek.y, V.plek.z + S * K + C * Kant };
					Zet(TEXT("les_paal"), Paal);
				}
			}
		}
	}
	for (size_t I = 0; I < Lijst.size(); I++)
	{
		const vletspel::Voorwerp& V = Lijst[I];
		if (V.soort == vletspel::Voorwerp::STEIGER || V.soort == vletspel::Voorwerp::MIKPUNT) continue;
		Punt P = V.plek;
		P.y = Spel->waterhoogte(P.x, P.z);
		Spullen[static_cast<int32>(I)]->SetWorldLocation(Plek(P));
	}
	Punt Doel;
	const bool bDoel = Spel->doel(Doel);
	if (bDoel)
	{
		Doel.y = Spel->waterhoogte(Doel.x, Doel.z) + 2.6 + 0.25 * FMath::Sin(Spel->tijd() * 2.5);
		DoelPijl->SetWorldLocation(Plek(Doel));
		// van ver net zo goed te zien
		const double Ver = FVector::Dist(Camera->GetComponentLocation(), Plek(Doel)) * 0.01;
		DoelPijl->SetWorldScale3D(FVector(FMath::Clamp(Ver / 30.0, 1.0, 4.0)));
	}
	DoelPijl->SetVisibility(bDoel);
	const std::vector<vletspel::Punt> Keuzes = Spel->keuzes();
	while (KeusPijlen.Num() < static_cast<int32>(Keuzes.size()))
	{
		UStaticMeshComponent* Nieuw = MaakModel(TEXT("les_pijl"), false);
		Nieuw->SetUsingAbsoluteLocation(true);
		Nieuw->SetUsingAbsoluteRotation(true);
		Nieuw->SetUsingAbsoluteScale(true);
		Nieuw->SetWorldScale3D(FVector(0.3));
		KeusPijlen.Add(Nieuw);
	}
	for (int32 Nr = 0; Nr < KeusPijlen.Num(); Nr++)
	{
		const bool bZie = Nr < static_cast<int32>(Keuzes.size());
		KeusPijlen[Nr]->SetVisibility(bZie);
		if (!bZie) continue;
		vletspel::Punt Boven = Keuzes[Nr];
		Boven.y += 0.6;
		KeusPijlen[Nr]->SetWorldLocation(Plek(Boven));
	}
}

/// -lesfoto: elk soort les en een parkoers een stukje laten voordoen. -bouwfoto: zelf een parkoers maken (VletBouw.cpp).
void AVletPawn::LesFotos(float DeltaSeconds)
{
	if (vletredding::Aan())
	{
		const double Eerst = ProefWacht;
		ProefWacht += DeltaSeconds;
		if (ProefWacht > 19.0) OpenLessen();      // zolang het startmenu open staat, stuurt dat de boot
		if (FMath::FloorToInt(ProefWacht / 10.0) > FMath::FloorToInt(Eerst / 10.0))
			UE_LOG(LogVlet, Display, TEXT("Reddingfoto na %.0f s: %s, menu %d, pauze %d"), ProefWacht, *vletredding::Stand(*Spel), bMenu ? 1 : 0, Pauze() ? 1 : 0);
		const TCHAR* Naam = vletredding::Foto(DeltaSeconds, *Spel, KijkRichting);
		KijkRust = 0.0;
		KijkAfstand = 6.0;
		if (Naam && *Naam) Foto(Naam);
		else if (Naam) Stoppen();
		return;
	}
	Punt Doel;
	if (Spel->doel(Doel))      // de camera achter de boot, met het doel net naast het zeil in beeld
	{
		const Punt Hier = Spel->boot().plek;
		KijkRichting = FMath::Atan2(Hier.z - Doel.z, Doel.x - Hier.x) + UE_DOUBLE_PI + 0.25;
		KijkRust = 0.0;
	}
	const double Toen = ProefWacht;
	ProefWacht += DeltaSeconds;
	if (Bouw.bFoto)
	{
		if (Toen < 19.0 && ProefWacht >= 19.0) OpenParkoersen();
		const TCHAR* Naam = Bouw.Foto(Toen, ProefWacht, *Spel);
		if (Naam && *Naam) Foto(Naam);
		else if (Naam) Stoppen();
		return;
	}
	const auto Nu = [&](double Tijd) { return Toen < Tijd && ProefWacht >= Tijd; };
	if (Nu(20.0)) { Spel->zet_voortgang("W1-00=3 W1-01=3 W1-02=2"); OpenLessen(); }
	if (Nu(26.0)) Foto(TEXT("les_1_lijst"));
	if (Nu(28.0)) Spel->begin_les("W1-07", true);      // boei
	if (Nu(40.0)) Foto(TEXT("les_2_boei"));
	if (Nu(42.0)) Spel->pauzeer_les();
	if (Nu(43.0)) Foto(TEXT("les_3_pauze"));
	if (Nu(45.0)) Spel->begin_les("W1-08", true);      // steiger
	if (Nu(65.0)) Foto(TEXT("les_4_steiger"));
	if (Nu(67.0)) Spel->begin_les("W4-06", true);      // drenkeling
	if (Nu(80.0)) Foto(TEXT("les_5_drenkeling"));
	if (Nu(82.0)) { Spel->pauzeer_les(); }
	if (Nu(84.0)) Spel->begin_parkoers("T1-02", true);
	if (Nu(100.0)) Foto(TEXT("baan_1_varen"));
	if (Nu(103.0)) Spel->pauzeer_les();
	if (Nu(104.0)) Spel->open_parkoersen();
	if (Nu(106.0)) Foto(TEXT("baan_2_lijst"));
	if (Nu(108.0)) Spel->begin_parkoers("R-UPDOWN", false);
	if (Nu(113.0)) Foto(TEXT("race_1_start"));
	if (Nu(150.0)) Foto(TEXT("race_2_varen"));
	if (Nu(153.0)) Stoppen();
}
