// Het vaargebied: welke kaart bij dit level hoort, en de reis naar de andere kaart (een ander level). De plekken staan in zeilkern/spel/gebied.h.
#include "VletPawn.h"

#include "Engine/GameViewportClient.h"
#include "Engine/World.h"
#include "GameFramework/GameModeBase.h"
#include "Kismet/GameplayStatics.h"
#include "Misc/CommandLine.h"
#include "Misc/PackageName.h"
#include "Misc/Parse.h"
#include "VletGroei.h"
#include "VletHulp.h"
#include "VletMenu.h"
#include "VletMeters.h"
#include "../../../zeilkern/spel/gebied.h"

namespace
{
	const TCHAR* const SAMEN = TEXT("samen,");      // en dan het spel waar je in gaat, zie VletSpel::samen_verder
	constexpr double BEDENKTIJD = 0.8;      // s: zo lang kun je in het menu nog verder klikken voor de andere kaart geladen wordt

	FString LevelPad(int32 Nr) { return FString(TEXT("/Game/Plas/")) + UTF8_TO_TCHAR(vletspel::GEBIEDEN[Nr].level); }
}

/// Aan het begin: in welk gebied staan we, en waarvoor kwamen we hier (de opties van Reis).
void AVletPawn::LeesGebied()
{
	const FString Level = GetWorld()->GetMapName();
	Gebied = 0;
	for (int32 I = 0; I < static_cast<int32>(UE_ARRAY_COUNT(vletspel::GEBIEDEN)); I++) if (Level.EndsWith(UTF8_TO_TCHAR(vletspel::GEBIEDEN[I].level))) Gebied = I;
	const AGameModeBase* Spelregels = GetWorld()->GetAuthGameMode();
	const FString Opties = Spelregels ? Spelregels->OptionsString : FString();
	ReisDoel = UGameplayStatics::ParseOption(Opties, TEXT("doel"));
	const FString PlekOptie = UGameplayStatics::ParseOption(Opties, TEXT("plek"));
	if (!PlekOptie.IsEmpty()) PlekNr = FMath::Clamp(FCString::Atoi(*PlekOptie), 0, static_cast<int32>(UE_ARRAY_COUNT(vletspel::STARTPLEKKEN)) - 1);
	else if (FParse::Param(FCommandLine::Get(), TEXT("harderhaven"))) PlekNr = vletspel::PLEK_HARDERHAVEN;
	bPlekVast = !PlekOptie.IsEmpty() || FParse::Param(FCommandLine::Get(), TEXT("harderhaven"));
}

/// De plekken waarvan het level in dit spel zit.
TArray<FString> AVletPawn::PlekNamen()
{
	TArray<FString> Namen;
	for (const vletspel::Startplek& P : vletspel::STARTPLEKKEN) if (FPackageName::DoesPackageExist(LevelPad(P.gebied))) Namen.Add(UTF8_TO_TCHAR(P.naam));
	return Namen;
}

const boten::Vloot& AVletPawn::Vloot() const { return *vletspel::GEBIEDEN[Gebied].vloot; }

bool AVletPawn::PlekElders() const { return vletspel::STARTPLEKKEN[PlekNr].gebied != Gebied; }

/// Laadt het level van deze plek. Doel: wat er daarna open moet, "lessen", "parkoersen", "mijnvlet", "varen", "samen," met een spel erachter, of niets.
void AVletPawn::Reis(int32 Nr, const TCHAR* Doel)
{
	PlekNr = Nr;
	WisselTijd = 0.0;
	if (bGeladen) BewaarKeuzes();
	const FString Mee = bGeladen && MotorNu() < 2 ? FString::Printf(TEXT("?motor=%d"), MotorNu()) : FString();      // LeesKeuzes
	const vletspel::Startplek& P = vletspel::STARTPLEKKEN[Nr];
	UE_LOG(LogVlet, Display, TEXT("Op weg naar %s"), UTF8_TO_TCHAR(P.naam));
	UGameplayStatics::OpenLevel(this, FName(*LevelPad(P.gebied)), true, FString::Printf(TEXT("plek=%d?doel=%s%s"), Nr, Doel, *Mee));
}

/// Een andere plek gekozen in het menu.
void AVletPawn::KiesPlek(int32 Nr)
{
	if (Spel->in_les())
	{
		BerichtTekst = TEXT("Stop eerst met deze les of wedstrijd");
		BerichtTijd = 4.0;
		return;
	}
	if (Spel->samen())
	{
		if (vletspel::STARTPLEKKEN[Nr].gebied != Gebied)      // iedereen ligt op dezelfde kaart
		{
			BerichtTekst = TEXT("Ga eerst uit het spel bij Samen zeilen");
			BerichtTijd = 4.0;
			return;
		}
		MotorKeuze = MotorNu();
		PlekNr = Nr;
		bNieuweTocht = true;
		return;
	}
	MotorKeuze = MotorNu();
	PlekNr = Nr;
	bOnderweg = false;      // een andere plek is een nieuwe tocht
	WisselTijd = PlekElders() ? BEDENKTIJD : 0.0;
	if (!PlekElders()) BeginPlek();
}

void AVletPawn::WerkReisBij(float DeltaSeconds)
{
	if (WisselTijd <= 0.0) return;
	WisselTijd -= DeltaSeconds;
	if (WisselTijd <= 0.0) Reis(PlekNr, TEXT("menu"));
}

/// Na het laden: open waar je voor kwam.
void AVletPawn::KomAan()
{
	OpenMenu();
	if (ReisDoel == TEXT("lessen")) OpenLessen();
	else if (ReisDoel == TEXT("parkoersen")) OpenParkoersen();
	else if (ReisDoel == TEXT("mijnvlet")) OpenMijnVlet();
	else if (ReisDoel == TEXT("varen")) SluitMenu();
	else if (ReisDoel.StartsWith(SAMEN))
	{
		OpenSamen();
		Spel->samen_verder(TCHAR_TO_UTF8(*ReisDoel.RightChop(FCString::Strlen(SAMEN))));
	}
}

/// Achter het startmenu vaart de boot altijd.
bool AVletPawn::AchterMenu() const { return !bGeladen || (bMenu && !bOnderweg); }

/// Waar de boot nu begint: achter het menu op open water, ook als je zo op de steiger of in een vaart begint.
int32 AVletPawn::BeginNr() const
{
	if (!AchterMenu() || MetFotos() || vletspel::STARTPLEKKEN[PlekNr].soort == vletspel::Startplek::RUIM) return PlekNr;
	return Gebied == 0 ? 0 : vletspel::PLEK_HARDERHAVEN;
}

void AVletPawn::BeginPlek()
{
	const vletspel::Startplek& P = vletspel::STARTPLEKKEN[BeginNr()];
	if (MetFotos()) Spel->zet_start(P.x, P.z, P.koers);
	else Spel->begin_op(BeginNr(), MotorKeuze);
	MenuTijd = 0.0;
	bKijkKlaar = false;
}

/// De koers vanaf de gekozen plek; zolang de andere kaart nog niet geladen is, die waar de boot op ligt.
double AVletPawn::PlekKoers() const { return PlekElders() ? Spel->meters().koers : vletspel::STARTPLEKKEN[BeginNr()].koers; }

void AVletPawn::EndPlay(const EEndPlayReason::Type Reden)
{
	// het menu en de meters horen bij het venster en blijven anders staan in het volgende level
	if (UGameViewportClient* Venster = GetWorld() ? GetWorld()->GetGameViewport() : nullptr)
	{
		if (Menu.IsValid()) Venster->RemoveViewportWidgetContent(Menu.ToSharedRef());
		if (MeterVlak.IsValid()) Venster->RemoveViewportWidgetContent(MeterVlak.ToSharedRef());
	}
	if (bGeladen)
	{
		// een spel dat je zelf openzette blijft alleen open als je er voor een andere kaart in gaat
		if (Reden != EEndPlayReason::LevelTransition) Spel->sluit_samen();
		BewaarEigen(0.0f, true);
		bGeladen = false;
	}
	KlaarSchade();
	if (Effecten.Groei) Effecten.Groei->Klaar();      // rekent misschien nog met de kaart van dit spel
	if (Effecten.HekBezig) Effecten.HekWerk.Wait();
	Effecten.HekBezig = nullptr;
	Effecten.HekBeeld.vergeet();
	if (Effecten.bSchroefBezig) Effecten.SchroefWerk.Wait();
	Effecten.bSchroefBezig = false;
	Spel.Reset();
	Super::EndPlay(Reden);
}
