// Geluid: de lussen van wind, water en de motor, de klap tegen een steiger en voetstappen. Hoe hard iets klinkt staat in zeilkern/spel/geluid.cpp.
#include "VletPawn.h"

#include "Components/AudioComponent.h"
#include "Kismet/GameplayStatics.h"
#include "Misc/CommandLine.h"
#include "Misc/Parse.h"
#include "Sound/SoundWave.h"
#include "VletHulp.h"

void AVletPawn::MaakGeluid()
{
	const auto Laad = [](const TCHAR* Naam)
	{
		USoundWave* Opname = LoadObject<USoundWave>(nullptr, *FString::Printf(TEXT("/Game/Plas/geluid/%s.%s"), Naam, Naam));
		if (!Opname) UE_LOG(LogVlet, Warning, TEXT("Geluid '%s' ontbreekt"), Naam);
		return Opname;
	};
	const auto Lus = [&](const TCHAR* Naam)
	{
		UAudioComponent* Speler = NewObject<UAudioComponent>(this);
		Speler->SetupAttachment(Wortel);
		Speler->bAllowSpatialization = false;
		Speler->bAutoActivate = false;
		USoundWave* Opname = Laad(Naam);
		if (Opname) Opname->VirtualizationMode = EVirtualizationMode::PlayWhenSilent;      // anders stopt Unreal de lus zolang hij niet te horen is
		Speler->SetSound(Opname);
		Speler->SetVolumeMultiplier(0.0f);
		Speler->RegisterComponent();
		Speler->Play();
		return Speler;
	};
	WindGeluid = Lus(TEXT("wind"));
	WaterGeluid = Lus(TEXT("water"));
	MotorLaag = Lus(TEXT("rib_laag"));
	MotorHoog = Lus(TEXT("rib_hoog"));
	Diesel = Lus(TEXT("diesel_klein"));
	Hoorn = Lus(TEXT("hoorn_klein"));
	for (const TCHAR* Naam : { TEXT("diesel_groot_laag"), TEXT("diesel_groot_hoog"), TEXT("hoorn_groot") }) SchipGeluid.Add(Lus(Naam));
	for (const TCHAR* Naam : { TEXT("bots_zacht_1"), TEXT("bots_zacht_2"), TEXT("bots_zacht_3") }) Klappen.Tikken.Add(Laad(Naam));
	Klappen.Dreun = Laad(TEXT("bots_hard_1"));
	for (const TCHAR* Grond : { TEXT("hout"), TEXT("steen"), TEXT("gras") })      // zelfde volgorde als vletspel::Ondergrond
	{
		for (int32 Nr = 1; Nr <= 4; Nr++) Klappen.Stappen.Add(Laad(*FString::Printf(TEXT("stap_%s_%d"), Grond, Nr)));
	}
	Sluis.Water = Lus(TEXT("sluis_water"));
	Sluis.Deur = Lus(TEXT("sluis_deur"));
	Sluis.Klap = Laad(TEXT("sluis_klap_1"));
	// een proefvaart draait terwijl iemand anders op de computer werkt: dan stil, behalve met -geluid
	if (bProefvaart || bMenuFoto) bGeluid = FParse::Param(FCommandLine::Get(), TEXT("geluid"));
	MaakKlanken();
	const auto Er = [](const TArray<TObjectPtr<USoundWave>>& Lijst) { return Lijst.FilterByPredicate([](const TObjectPtr<USoundWave>& T) { return T != nullptr; }).Num(); };
	const int32 Aantal = (WindGeluid->Sound ? 1 : 0) + (WaterGeluid->Sound ? 1 : 0) + (MotorLaag->Sound ? 1 : 0) + (MotorHoog->Sound ? 1 : 0) + (Diesel->Sound ? 1 : 0) + (Hoorn->Sound ? 1 : 0) + SchipGeluid.FilterByPredicate([](const TObjectPtr<UAudioComponent>& S) { return S->Sound != nullptr; }).Num() + Er(Klappen.Tikken) + Er(Klappen.Stappen) + (Klappen.Dreun ? 1 : 0) + (Sluis.Water->Sound ? 1 : 0) + (Sluis.Deur->Sound ? 1 : 0) + (Sluis.Klap ? 1 : 0);
	UE_LOG(LogVlet, Display, TEXT("Geluid: %d van 28 opnames geladen"), Aantal);
}

void AVletPawn::SpeelGeluid(float DeltaSeconds)
{
	const vletspel::Meters& M = Spel->meters();
	Geluid.volg(DeltaSeconds, M.schijn_ms, M.vaart_ms, M.klap_ms);
	const bool bAan = bGeluid && !(bMenu && bOnderweg);      // stil in de pauze
	const auto Hard = [&](vletspel::Voorkeur V) { return bAan ? static_cast<float>(vletspel::volume(V)) : 0.0f; };
	SpeelKlus(DeltaSeconds);
	SpeelKlanken(DeltaSeconds);
	const float Natuur = Hard(vletspel::VOL_NATUUR), Motor = Hard(vletspel::VOL_MOTOR), Effect = Hard(vletspel::VOL_EFFECT);
	WindGeluid->SetVolumeMultiplier(Natuur * static_cast<float>(Geluid.wind));
	WaterGeluid->SetVolumeMultiplier(Natuur * static_cast<float>(Geluid.water));
	SpeelSluis(DeltaSeconds, bAan ? Natuur : 0.0f, Effect);
	const bool bDiesel = M.motor_soort == "thor", bSchip = M.motor_soort == "avontuur";
	Geluid.motor(M.toeren, FMath::Abs(M.gas), bSchip ? vletspel::Klank::SCHIP : bDiesel ? vletspel::Klank::DIESEL : vletspel::Klank::BUITENBOORD);
	Diesel->SetVolumeMultiplier(Motor * static_cast<float>(Geluid.diesel));
	Diesel->SetPitchMultiplier(static_cast<float>(Geluid.toon_diesel));
	const bool bStart = M.toeter && !LesSchermOpen();      // de start van een wedstrijd; in de pauze staat de tijd stil en zou hij blijven gaan
	Hoorn->SetVolumeMultiplier(bStart ? Effect * 0.6f : bDiesel && bHoorn ? Motor * 0.5f : 0.0f);
	const auto Lussen = [&](UAudioComponent* Laag, UAudioComponent* Hoog, bool bDeze)
	{
		Laag->SetVolumeMultiplier(bDeze ? Motor * static_cast<float>(Geluid.motor_laag) : 0.0f);
		Hoog->SetVolumeMultiplier(bDeze ? Motor * static_cast<float>(Geluid.motor_hoog) : 0.0f);
		if (!bDeze) return;
		Laag->SetPitchMultiplier(static_cast<float>(Geluid.toon_laag));
		Hoog->SetPitchMultiplier(static_cast<float>(Geluid.toon_hoog));
	};
	Lussen(MotorLaag, MotorHoog, !bSchip);
	Lussen(SchipGeluid[0], SchipGeluid[1], bSchip);
	SchipGeluid[2]->SetVolumeMultiplier(bSchip && bHoorn ? Motor * 0.6f : 0.0f);
	if (Effect <= 0.0f) return;
	// elke klap iets anders van toon en sterkte, zodat het niet mechanisch klinkt
	const auto Klap = [this, Effect](USoundWave* Opname, double Sterkte, float Toon)
	{
		if (!Opname || Sterkte <= 0.0) return;
		UGameplayStatics::PlaySound2D(this, Opname, Effect * Sterkte * FMath::FRandRange(0.8f, 1.25f), FMath::FRandRange(1.0f / Toon, Toon));
	};
	Klap(Klappen.Tikken[FMath::RandHelper(Klappen.Tikken.Num())], Geluid.tik, 1.08f);
	Klap(Klappen.Dreun, Geluid.dreun, 1.12f);
	Klap(Klappen.Stappen[M.stap_op * 4 + FMath::RandHelper(4)], M.stap, 1.08f);
}

/// De sluis: het water dat door de schuiven stroomt, de deuren die draaien, en de bons als ze dicht zijn.
void AVletPawn::SpeelSluis(float DeltaSeconds, float Natuur, float Effect)
{
	const vletspel::Meters& M = Spel->meters();
	const float Deur = static_cast<float>(M.sluis_deur);
	Sluis.Water->SetVolumeMultiplier(Natuur * static_cast<float>(M.sluis_water));
	Sluis.Water->SetPitchMultiplier(0.9f + 0.15f * static_cast<float>(M.sluis_water));      // lager als het minder hard stroomt
	Sluis.Deur->SetVolumeMultiplier(Effect * FMath::Min(Deur, Sluis.DeurHard + DeltaSeconds));      // niet met een tik beginnen
	if (Deur <= 0.0f && Sluis.DeurHard > 0.05f && Sluis.Klap && Effect > 0.0f) UGameplayStatics::PlaySound2D(this, Sluis.Klap, Effect * Sluis.DeurHard);
	Sluis.DeurHard = Deur <= 0.0f ? 0.0f : FMath::Min(Deur, Sluis.DeurHard + DeltaSeconds);
}
