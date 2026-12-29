// Wat je in het startmenu kiest: boot, plek, wind, tijd en beeld. Uitvoeren, onthouden, en het menu openen en sluiten.
#include "VletPawn.h"

#include "Engine/Engine.h"
#include "Engine/GameViewportClient.h"
#include "Engine/Texture2D.h"
#include "Engine/World.h"
#include "Framework/Application/SlateApplication.h"
#include "GameFramework/GameModeBase.h"
#include "GameFramework/PlayerController.h"
#include "ImageUtils.h"
#include "Kismet/GameplayStatics.h"
#include "Kismet/KismetSystemLibrary.h"
#include "Misc/CommandLine.h"
#include "Misc/ConfigCacheIni.h"
#include "Misc/Parse.h"
#include "Scalability.h"
#include "VletHulp.h"
#include "VletMenu.h"
#include "VletMeters.h"
#include "../../../zeilkern/spel/gebied.h"

namespace
{
	enum { BOOT, PLEK, WIND, TIJD, BEELD };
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
		{ TEXT("Tijd"), TEXT("zon"), { TEXT("Overdag"), TEXT("Avondzon"), TEXT("Schemering"), TEXT("Donker"), TEXT("Zonsopkomst"), TEXT("Ochtend") } },
		{ TEXT("Beeld"), TEXT("camera"), { TEXT("Snel"), TEXT("Gewoon"), TEXT("Mooi") } },
	};
}

/// Zo heet de keuze in de instellingen: elk gebied onthoudt zijn eigen boot. De plek heette tot versie 59 "Plek" en tot 61 "Startplek"; toen waren het andere plekken.
const TCHAR* AVletPawn::KeuzeSleutel(int32 Nr) const { return Nr == BOOT && Gebied > 0 ? TEXT("Bootje") : Nr == PLEK ? TEXT("Beginplek") : Keuzes()[Nr].Naam; }

int32 AVletPawn::KeuzeStand(int32 Nr) const
{
	switch (Nr)
	{
	case BOOT: return MotorNu() >= 0 ? Vloot().aantal + MotorNu() : !bGeladen ? BootNr : Spel->samen() ? Spel->boot_nr() : Spel->gekozen_boot();      // van de steiger stap je ook zonder menu in een andere
	case PLEK: return PlekNr;
	case WIND: return bGeladen ? FMath::Clamp(FMath::RoundToInt32(Spel->meters().windkracht) - LICHTSTE_WIND, 0, Keuzes()[WIND].Standen.Num() - 1) : 0;
	case TIJD: return DagKeuze;
	default: return BeeldNr;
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
	case BOOT: KiesBoot(Waarde); break;
	case PLEK: KiesPlek(Waarde); break;
	case WIND: Spel->zet_windkracht(LICHTSTE_WIND + Waarde); break;
	case TIJD: ZetDag(Waarde); break;
	default: ZetBeeld(Waarde); break;
	}
}

/// De motorboot die bij de keuzes staat, of -1. Tijdens het varen is dat die waar je in zit; een extra RIB heet ook RIB.
int32 AVletPawn::MotorNu() const
{
	if (!bGeladen || !bOnderweg || bNieuweTocht) return MotorKeuze;
	return Spel->aan_stuur() < static_cast<int32>(UE_ARRAY_COUNT(vletspel::GEBIEDEN[Gebied].motorboten)) ? Spel->aan_stuur() : 0;
}

/// Eerst de zeilboten, dan de motorboten. Van of naar een motorboot is een nieuwe tocht vanaf de gekozen plek.
void AVletPawn::KiesBoot(int32 Nr)
{
	const bool bWasMotor = MotorNu() >= 0;
	const int32 Motor = FMath::Max(Nr - Vloot().aantal, -1);
	if (Motor < 0) ZetBoot(Nr);
	if (Motor < 0 && !bWasMotor) return;
	if (Spel->in_les())
	{
		BerichtTekst = TEXT("Stop eerst met deze les of wedstrijd");
		BerichtTijd = 4.0;
		return;
	}
	MotorKeuze = Motor;
	if (Spel->samen())
	{
		bNieuweTocht = true;
		return;
	}
	bOnderweg = false;
	if (!PlekElders()) BeginPlek();
}

void AVletPawn::ZetBeeld(int32 Nr)
{
	// hoog is de stand waarin de plas gemaakt is
	BeeldNr = Nr;
	Scalability::FQualityLevels Niveau;
	Niveau.SetFromSingleQualityLevel(Nr == 0 ? 0 : Nr == 1 ? 1 : 3);
	if (Nr == 2) Niveau.ResolutionQuality = 0.0f;      // 0 = de scherpte die Unreal zelf bij het scherm kiest; vol uitgerekend kost een derde van de fps
	if (Nr == 2) Niveau.GlobalIlluminationQuality = 2;      // de hoogste stand van het weerkaatste licht is bedoeld voor 30 beelden per seconde
	Scalability::SetQualityLevels(Niveau);
}

void AVletPawn::LeesKeuzes()
{
	MaakKeuzes();
	BootNr = Vloot().eerste;
	// een proefvaart is altijd hetzelfde, wat er in het menu ook gekozen was
	const bool bOnthouden = !MetFotos();
	const auto Lees = [&](int32 Nr, int32& Waarde)
	{
		if (bOnthouden) GConfig->GetInt(VAK, KeuzeSleutel(Nr), Waarde, GGameUserSettingsIni);
		Waarde = FMath::Clamp(Waarde, 0, Keuzes()[Nr].Standen.Num() - 1);
	};
	Lees(BOOT, BootNr);
	if (FParse::Value(FCommandLine::Get(), TEXT("-boot="), BootNr)) BootNr = FMath::Clamp(BootNr - 1, 0, Keuzes()[BOOT].Standen.Num() - 1);      // -boot=7 is de eerste schouw
	if (BootNr >= Vloot().aantal)
	{
		MotorKeuze = BootNr - Vloot().aantal;
		BootNr = Vloot().eerste;
	}
	// kom je net van de andere kaart, dan houd je je zeilboot, je RIB of de Baldur; de andere motorboten zijn er maar op een kaart
	const AGameModeBase* Spelregels = GetWorld()->GetAuthGameMode();
	const FString Mee = Spelregels ? UGameplayStatics::ParseOption(Spelregels->OptionsString, TEXT("motor")) : FString();
	if (!Mee.IsEmpty()) MotorKeuze = FMath::Clamp(FCString::Atoi(*Mee), -1, 1);
	if (bOnthouden && !bPlekVast) PlekNr = vletspel::PLEK_MAASGROEP;      // op de steiger van Maasgroep 18, zoals in het Godot-spel
	if (!bPlekVast) Lees(PLEK, PlekNr);
	if (PlekNr >= Keuzes()[PLEK].Standen.Num()) PlekNr = 0;      // dat level zit er niet in
	if (!bOnthouden) BeginWind = 2;      // op de foto's al sinds het begin windkracht 4, dan blijven ze te vergelijken
	Lees(WIND, BeginWind);
	Lees(TIJD, DagKeuze);
	Lees(BEELD, BeeldNr);
	if (FParse::Param(FCommandLine::Get(), TEXT("haven")) || (bWalFoto && !bFpsProef && !bMotorFoto && !bRouteFoto && Gebied == 0 && !PlekElders())) PlekNr = vletspel::PLEK_MAASGROEP;
	bHaven = PlekNr == vletspel::PLEK_MAASGROEP;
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
	if (MetFotos()) return;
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
	if (GEngine) GEngine->ForceGarbageCollection(false);      // nu merkt niemand die 50 ms; tijdens het varen bijna nooit meer (DefaultEngine.ini)
}

void AVletPawn::SluitMenu()
{
	if (!bMenu) return;
	if (PlekElders()) return Reis(PlekNr, TEXT("varen"));      // de andere kaart is nog niet geladen
	bMenu = false;
	if (!bOnderweg || bNieuweTocht)
	{
		bNieuweTocht = false;
		BeginPlek();
		Stand = ECamera::Volgen;
		KijkAfstand = VaartuigAfstand();
		if (Spel->te_voet()) KijkSteiger();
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
		bLesMuis = false;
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
	const bool bMotor = Spel->aan_stuur() >= 0;      // die ligt stil: hij heeft geen stuurautomaat
	const vletspel::Houding B = Spel->vaartuig();
	Stand = ECamera::Volgen;
	KijkRichting = FMath::Atan2(-B.x.z, B.x.x) + 0.9;
	KijkHoogte = 0.12;
	KijkAfstand = bMotor ? VaartuigAfstand() : 11.0;
	KijkRust = 0.0;
	if (!bKijkKlaar) KijkDoel = { B.plek.x, B.plek.y + 1.3, B.plek.z };
	bKijkKlaar = true;
	return In;
}
