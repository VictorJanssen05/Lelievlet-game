// Geluid: de lussen van wind, water en de motor, de klap tegen een steiger en voetstappen. Hoe hard iets klinkt staat in zeilkern/spel/geluid.cpp.
#include "VletPawn.h"

#include "Components/AudioComponent.h"
#include "Kismet/GameplayStatics.h"
#include "Misc/CommandLine.h"
#include "Misc/Parse.h"
#include "Sound/SoundAttenuation.h"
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
	// zonder richting krijgt een geluid geen galm, en onder een brug hoor je juist je eigen motor galmen
	Klanken.Eigen = NewObject<USoundAttenuation>(this);
	Klanken.Eigen->Attenuation.bAttenuate = false;
	Klanken.Eigen->Attenuation.bSpatialize = true;
	Klanken.Eigen->Attenuation.NonSpatializedRadiusEnd = 100.0f;
	Klanken.Eigen->Attenuation.NonSpatializedRadiusStart = 400.0f;
	const auto Lus = [&](const TCHAR* Naam, bool bMotor = false)
	{
		UAudioComponent* Speler = NewObject<UAudioComponent>(this);
		Speler->SetupAttachment(Wortel);
		Speler->bAllowSpatialization = bMotor;
		if (bMotor) Speler->AttenuationSettings = Klanken.Eigen;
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
	MotorLaag = Lus(TEXT("rib_laag"), true);
	MotorHoog = Lus(TEXT("rib_hoog"), true);
	Diesel = Lus(TEXT("diesel_klein"), true);
	Hoorn = Lus(TEXT("hoorn_klein"), true);
	for (const TCHAR* Naam : { TEXT("diesel_groot_laag"), TEXT("diesel_groot_hoog"), TEXT("hoorn_groot") }) SchipGeluid.Add(Lus(Naam, true));
	for (const TCHAR* Naam : { TEXT("viertakt_laag"), TEXT("viertakt_hoog") }) Klanken.Viertakt.Add(Lus(Naam, true));
	for (const TCHAR* Naam : { TEXT("bots_zacht_1"), TEXT("bots_zacht_2"), TEXT("bots_zacht_3") }) Klappen.Tikken.Add(Laad(Naam));
	Klappen.Dreun = Laad(TEXT("bots_hard_1"));
	for (const TCHAR* Grond : { TEXT("hout"), TEXT("steen"), TEXT("gras") })      // zelfde volgorde als vletspel::Ondergrond
	{
		for (int32 Nr = 1; Nr <= 4; Nr++) Klappen.Stappen.Add(Laad(*FString::Printf(TEXT("stap_%s_%d"), Grond, Nr)));
	}
	// een proefvaart draait terwijl iemand anders op de computer werkt: dan stil, behalve met -geluid
	if (bProefvaart || bMenuFoto) bGeluid = FParse::Param(FCommandLine::Get(), TEXT("geluid"));
	MaakKlanken();
	const auto Er = [](const TArray<TObjectPtr<USoundWave>>& Lijst) { return Lijst.FilterByPredicate([](const TObjectPtr<USoundWave>& T) { return T != nullptr; }).Num(); };
	const int32 Aantal = (WindGeluid->Sound ? 1 : 0) + (WaterGeluid->Sound ? 1 : 0) + (MotorLaag->Sound ? 1 : 0) + (MotorHoog->Sound ? 1 : 0) + (Diesel->Sound ? 1 : 0) + (Hoorn->Sound ? 1 : 0) + SchipGeluid.FilterByPredicate([](const TObjectPtr<UAudioComponent>& S) { return S->Sound != nullptr; }).Num() + Klanken.Viertakt.FilterByPredicate([](const TObjectPtr<UAudioComponent>& S) { return S->Sound != nullptr; }).Num() + Er(Klappen.Tikken) + Er(Klappen.Stappen) + (Klappen.Dreun ? 1 : 0);
	UE_LOG(LogVlet, Display, TEXT("Geluid: %d van 27 opnames geladen"), Aantal);
}

void AVletPawn::SpeelGeluid(float DeltaSeconds)
{
	const vletspel::Meters& M = Spel->meters();
	const bool bZacht = M.stootwillen && M.motor_soort.empty();      // de stootwillen vangen de klap op; die hoor je zelf ook (klanken.cpp)
	Geluid.volg(DeltaSeconds, M.schijn_ms, M.vaart_ms, bZacht ? 0.5 * M.klap_ms : M.klap_ms);
	const bool bAan = bGeluid && !(bMenu && bOnderweg);      // stil in de pauze
	const auto Hard = [&](vletspel::Voorkeur V) { return bAan ? static_cast<float>(vletspel::volume(V)) : 0.0f; };
	SpeelKlus(DeltaSeconds);
	SpeelKlanken(DeltaSeconds);
	SpeelRadio(DeltaSeconds);
	const float Natuur = Hard(vletspel::VOL_NATUUR), Motor = Hard(vletspel::VOL_MOTOR), Draait = Motor * static_cast<float>(Klanken.Aanloop), Effect = Hard(vletspel::VOL_EFFECT);
	WindGeluid->SetVolumeMultiplier(Natuur * static_cast<float>(Geluid.wind));
	WaterGeluid->SetVolumeMultiplier(Natuur * static_cast<float>(Geluid.water));
	const vletspel::Klank Soort = vletspel::motorklank(M.motor_soort);
	const bool bDiesel = Soort == vletspel::Klank::DIESEL, bSchip = Soort == vletspel::Klank::SCHIP;
	const FVector Motorplek = Plek(Spel->vaartuig().plek);
	for (UAudioComponent* Speler : { MotorLaag.Get(), MotorHoog.Get(), Diesel.Get(), Hoorn.Get() }) Speler->SetWorldLocation(Motorplek);
	for (const TArray<TObjectPtr<UAudioComponent>>* Lijst : { &SchipGeluid, &Klanken.Viertakt }) for (UAudioComponent* Speler : *Lijst) Speler->SetWorldLocation(Motorplek);
	Geluid.motor(M.toeren, FMath::Abs(M.gas), Soort);
	Diesel->SetVolumeMultiplier(Draait * static_cast<float>(Geluid.diesel));
	Diesel->SetPitchMultiplier(static_cast<float>(Geluid.toon_diesel));
	const bool bStart = M.toeter && !LesSchermOpen();      // de start van een wedstrijd; in de pauze staat de tijd stil en zou hij blijven gaan
	Hoorn->SetVolumeMultiplier(bStart ? Effect * 0.6f : bDiesel && bHoorn ? Motor * 0.5f : 0.0f);
	const auto Lussen = [&](UAudioComponent* Laag, UAudioComponent* Hoog, bool bDeze)
	{
		Laag->SetVolumeMultiplier(bDeze ? Draait * static_cast<float>(Geluid.motor_laag) : 0.0f);
		Hoog->SetVolumeMultiplier(bDeze ? Draait * static_cast<float>(Geluid.motor_hoog) : 0.0f);
		if (!bDeze) return;
		Laag->SetPitchMultiplier(static_cast<float>(Geluid.toon_laag));
		Hoog->SetPitchMultiplier(static_cast<float>(Geluid.toon_hoog));
	};
	Lussen(MotorLaag, MotorHoog, Soort == vletspel::Klank::BUITENBOORD);
	Lussen(Klanken.Viertakt[0], Klanken.Viertakt[1], Soort == vletspel::Klank::VIERTAKT);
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
