// Wat je in het startmenu kiest: boot, plek, wind, tijd, beeld en geluid. Uitvoeren, onthouden, en het menu openen en sluiten.
#include "VletPawn.h"

#include "Engine/GameViewportClient.h"
#include "Engine/Texture2D.h"
#include "Engine/World.h"
#include "Framework/Application/SlateApplication.h"
#include "GameFramework/PlayerController.h"
#include "ImageUtils.h"
#include "Kismet/KismetSystemLibrary.h"
#include "Misc/CommandLine.h"
#include "Misc/ConfigCacheIni.h"
#include "Misc/Parse.h"
#include "Scalability.h"
#include "VletHulp.h"
#include "VletMenu.h"
#include "VletMeters.h"
#include "../../../zeilkern/boten/vloot.h"

namespace
{
	enum { BOOT, PLEK, WIND, TIJD, BEELD, GELUID };
	constexpr int32 LICHTSTE_WIND = 2;                 // Beaufort bij de eerste stand
	constexpr double RONDJE = 60.0;                    // s, zo lang vaart de vlet achter het menu voor hij opnieuw begint
	const TCHAR* const VAK = TEXT("Vlet.Menu");
}

void AVletPawn::MaakKeuzes()
{
	KeuzeLijst = {
		{ TEXT("Boot"), TEXT("zeilboot"), BootNamen() },
		{ TEXT("Plek"), TEXT("anker"), PlekNamen() },
		{ TEXT("Wind"), TEXT("wind"), { TEXT("Weinig (2)"), TEXT("Gewoon (3)"), TEXT("Flink (4)"), TEXT("Hard (5)"), TEXT("Heel hard (6)") } },
		{ TEXT("Tijd"), TEXT("zon"), { TEXT("Overdag"), TEXT("Avondzon"), TEXT("Schemering"), TEXT("Donker") } },
		{ TEXT("Beeld"), TEXT("camera"), { TEXT("Snel"), TEXT("Gewoon"), TEXT("Mooi") } },
		{ TEXT("Geluid"), TEXT("hoorn"), { TEXT("Aan"), TEXT("Uit") } },
	};
}

/// Zo heet de keuze in de instellingen: elk gebied onthoudt zijn eigen boot.
const TCHAR* AVletPawn::KeuzeSleutel(int32 Nr) const { return Nr == BOOT && Gebied > 0 ? TEXT("Bootje") : Keuzes()[Nr].Naam; }

int32 AVletPawn::KeuzeStand(int32 Nr) const
{
	switch (Nr)
	{
	case BOOT: return bGeladen && Spel->samen() ? Spel->boot_nr() : BootNr;
	case PLEK: return PlekNr;
	case WIND: return bGeladen ? FMath::Clamp(FMath::RoundToInt32(Spel->meters().windkracht) - LICHTSTE_WIND, 0, Keuzes()[WIND].Standen.Num() - 1) : 0;
	case TIJD: return Dag;
	case BEELD: return BeeldNr;
	default: return bGeluid ? 0 : 1;
	}
}

void AVletPawn::Kies(int32 Nr, int32 Stap)
{
	const int32 N = Keuzes()[Nr].Standen.Num();
	ZetKeuze(Nr, (KeuzeStand(Nr) + Stap + N) % N);
}

void AVletPawn::ZetKeuze(int32 Nr, int32 Waarde)
{
	switch (Nr)
	{
	case BOOT: ZetBoot(Waarde); break;
	case PLEK: KiesPlek(Waarde); break;
	case WIND: Spel->zet_windkracht(LICHTSTE_WIND + Waarde); break;
	case TIJD: ZetDag(Waarde); break;
	case BEELD: ZetBeeld(Waarde); break;
	default: bGeluid = Waarde == 0; break;
	}
}

void AVletPawn::ZetBeeld(int32 Nr)
{
	// hoog is de stand waarin de plas gemaakt is
	BeeldNr = Nr;
	Scalability::FQualityLevels Niveau;
	Niveau.SetFromSingleQualityLevel(Nr == 0 ? 0 : Nr == 1 ? 1 : 3);
	if (Nr == 2) Niveau.ResolutionQuality = 0.0f;      // 0 = de scherpte die Unreal zelf bij het scherm kiest; vol uitgerekend kost een derde van de fps
	Scalability::SetQualityLevels(Niveau);
}

void AVletPawn::LeesKeuzes()
{
	MaakKeuzes();
	BootNr = Vloot().eerste;
	// een proefvaart is altijd hetzelfde, wat er in het menu ook gekozen was
	const bool bOnthouden = !bProefvaart && !bMenuFoto && !bLesFoto && !bWalFoto && SamenFoto.IsEmpty();
	const auto Lees = [&](int32 Nr, int32& Waarde)
	{
		if (bOnthouden) GConfig->GetInt(VAK, KeuzeSleutel(Nr), Waarde, GGameUserSettingsIni);
		Waarde = FMath::Clamp(Waarde, 0, Keuzes()[Nr].Standen.Num() - 1);
	};
	int32 Klank = 0;
	Lees(BOOT, BootNr);
	if (FParse::Value(FCommandLine::Get(), TEXT("-boot="), BootNr)) BootNr = FMath::Clamp(BootNr - 1, 0, Keuzes()[BOOT].Standen.Num() - 1);      // -boot=7 is de eerste schouw
	if (!bPlekVast) Lees(PLEK, PlekNr);
	if (PlekNr >= Keuzes()[PLEK].Standen.Num()) PlekNr = 0;      // dat level zit er niet in
	Lees(WIND, BeginWind);
	Lees(TIJD, Dag);
	Lees(BEELD, BeeldNr);
	Lees(GELUID, Klank);
	bGeluid = Klank == 0;
	if (FParse::Param(FCommandLine::Get(), TEXT("haven")) || (bWalFoto && !bMotorFoto && !bRouteFoto && Gebied == 0 && PlekNr != 2)) PlekNr = 1;
	bHaven = PlekNr == 1;
	// -kwaliteit=laag, midden of hoog
	if (FParse::Value(FCommandLine::Get(), TEXT("-kwaliteit="), Kwaliteit))
	{
		Kwaliteit = Kwaliteit.ToLower();
		BeeldNr = Kwaliteit == TEXT("laag") ? 0 : Kwaliteit == TEXT("midden") ? 1 : 2;
	}
	if (!bProefvaart || !Kwaliteit.IsEmpty()) ZetBeeld(BeeldNr);
}

void AVletPawn::BewaarKeuzes() const
{
	if (bProefvaart || bMenuFoto || bLesFoto || bWalFoto || !SamenFoto.IsEmpty()) return;
	for (int32 Nr = 0; Nr < Keuzes().Num(); Nr++) GConfig->SetInt(VAK, KeuzeSleutel(Nr), KeuzeStand(Nr), GGameUserSettingsIni);
	GConfig->Flush(false, GGameUserSettingsIni);
}

UTexture2D* AVletPawn::MenuPlaatje(const FString& Naam)
{
	if (const TObjectPtr<UTexture2D>* Al = MenuPlaatjes.Find(Naam)) return Al->Get();
	const FString Pad = GegevensPad(FString(TEXT("menu")) / Naam + TEXT(".png"));
	UTexture2D* Plaatje = Pad.IsEmpty() ? nullptr : FImageUtils::ImportFileAsTexture2D(Pad);
	if (!Plaatje) UE_LOG(LogVlet, Warning, TEXT("Menuplaatje %s ontbreekt"), *Naam);
	MenuPlaatjes.Add(Naam, Plaatje);
	return Plaatje;
}

void AVletPawn::MaakMeters()
{
	UGameViewportClient* Venster = GetWorld()->GetGameViewport();
	if (!Venster) return;
	MeterVlak = SNew(SVletMeters, this);
	Venster->AddViewportWidgetContent(MeterVlak.ToSharedRef(), 5);
}

void AVletPawn::OpenMenu()
{
	APlayerController* Speler = GetWorld()->GetFirstPlayerController();
	UGameViewportClient* Venster = GetWorld()->GetGameViewport();
	if (bMenu || !Speler || !Venster) return;
	bMenu = true;
	if (!Menu.IsValid()) Menu = SNew(SVletMenu, this);
	Venster->AddViewportWidgetContent(Menu.ToSharedRef(), 10);
	FInputModeUIOnly Bediening;
	Bediening.SetWidgetToFocus(Menu);
	Speler->SetInputMode(Bediening);
	Speler->SetShowMouseCursor(true);
}

void AVletPawn::SluitMenu()
{
	if (!bMenu) return;
	if (PlekElders()) return Reis(PlekNr, TEXT("varen"));      // de andere kaart is nog niet geladen
	bMenu = false;
	if (!bOnderweg)
	{
		BeginPlek();
		Stand = ECamera::Volgen;
		KijkAfstand = 12.0;
	}
	bOnderweg = true;
	HaalMenuWeg();
}

void AVletPawn::HaalMenuWeg()
{
	bMenu = false;
	if (UGameViewportClient* Venster = GetWorld()->GetGameViewport()) Venster->RemoveViewportWidgetContent(Menu.ToSharedRef());
	if (APlayerController* Speler = GetWorld()->GetFirstPlayerController())
	{
		Speler->SetInputMode(FInputModeGameOnly());
		Speler->SetShowMouseCursor(false);
		Speler->FlushPressedKeys();
	}
	BewaarKeuzes();
}

void AVletPawn::Stoppen()
{
	BewaarKeuzes();
	UKismetSystemLibrary::QuitGame(this, nullptr, EQuitPreference::Quit, false);
}

vletspel::Invoer AVletPawn::MenuVaart(float DeltaSeconds)
{
	// zonder focus doen toetsen en controller niets; in de Editor niet afpakken
	if (bMenu && !GetWorld()->IsPlayInEditor() && !Menu->HasAnyUserFocus()) FSlateApplication::Get().SetAllUserFocus(Menu);
	vletspel::Invoer In;
	if (bOnderweg) return In;      // pauze: alles staat stil
	MenuTijd += DeltaSeconds;
	if (MenuTijd > RONDJE && !PlekElders()) BeginPlek();
	In.automaat = true;
	In.koers_doel = PlekKoers();
	// schuin van voren aan lij, zoals in het hoofdmenu van het Godot-spel: de boeg wijst naar de knoppen
	const vletspel::Houding B = Spel->boot();
	Stand = ECamera::Volgen;
	KijkRichting = FMath::Atan2(-B.x.z, B.x.x) + 0.9;
	KijkHoogte = 0.12;
	KijkAfstand = 11.0;
	KijkRust = 0.0;
	if (!bKijkKlaar) KijkDoel = { B.plek.x, B.plek.y + 1.3, B.plek.z };
	bKijkKlaar = true;
	return In;
}
