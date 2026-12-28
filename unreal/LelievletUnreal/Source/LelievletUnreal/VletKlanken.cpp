// Speelt af wat je om je heen hoort: riet, vogels, oever, jachthaven, zeilen en andere motorboten. Hoe hard en waar staat in zeilkern/spel/klanken.cpp.
#include "VletPawn.h"

#include "Camera/CameraComponent.h"
#include "Components/AudioComponent.h"
#include "Kismet/GameplayStatics.h"
#include "Sound/ReverbEffect.h"
#include "Sound/SoundAttenuation.h"
#include "Sound/SoundWave.h"
#include "VletHulp.h"
#include "klanken.h"

namespace
{
	constexpr float DOF = 900.0f;       // Hz: hoger komt er in een kajuit niet door
	constexpr float STIL = 0.002f;      // zachter hoor je niet: dan staat de lus stil en kost hij niets
}

void AVletPawn::MaakKlanken()
{
	Klanken.Richting = NewObject<USoundAttenuation>(this);
	Klanken.Richting->Attenuation.bAttenuate = false;
	Klanken.Richting->Attenuation.bSpatialize = true;
	// beton en natte steen: korte, heldere galm
	Klanken.Galm = NewObject<UReverbEffect>(this);
	Klanken.Galm->Gain = 0.6f;
	Klanken.Galm->GainHF = 0.7f;
	Klanken.Galm->DecayTime = 2.2f;
	Klanken.Galm->DecayHFRatio = 0.6f;
	Klanken.Galm->ReflectionsGain = 0.5f;
	Klanken.Galm->ReflectionsDelay = 0.012f;
	Klanken.Galm->LateGain = 1.2f;
	Klanken.Galm->LateDelay = 0.02f;
	int32 Wil = 0;
	const auto Laad = [&](const FString& Naam)
	{
		if (const TObjectPtr<USoundWave>* Al = Klanken.Opnames.Find(Naam)) return Al->Get();      // twee lussen met dezelfde opname
		Wil++;
		USoundWave* Opname = LoadObject<USoundWave>(nullptr, *FString::Printf(TEXT("/Game/Plas/geluid/%s.%s"), *Naam, *Naam));
		if (Opname) Klanken.Opnames.Add(Naam, Opname);
		else UE_LOG(LogVlet, Warning, TEXT("Klank '%s' ontbreekt"), *Naam);
		return Opname;
	};
	const auto Lus = [&](USoundWave* Opname, bool bKant)
	{
		UAudioComponent* Speler = NewObject<UAudioComponent>(this);
		Speler->SetupAttachment(Wortel);
		Speler->bAutoActivate = false;
		Speler->bAllowSpatialization = bKant;
		if (bKant) Speler->AttenuationSettings = Klanken.Richting;
		Speler->SetSound(Opname);
		Speler->SetVolumeMultiplier(0.0f);
		Speler->RegisterComponent();
		return Speler;
	};
	for (const char* Naam : vletspel::LUS_OPNAME)
	{
		USoundWave* Opname = Laad(UTF8_TO_TCHAR(Naam));
		Klanken.Rond.Add(Lus(Opname, false));
		Klanken.Kant.Add(Lus(Opname, true));
	}
	const auto Los = [&](const char* Naam, int32 Aantal)
	{
		for (int32 Nr = 1; Nr <= Aantal; Nr++) Laad(FString::Printf(TEXT("%s_%d"), UTF8_TO_TCHAR(Naam), Nr));
	};
	for (const vletspel::LosseKlank& L : vletspel::LOSSE_KLANKEN) Los(L.naam, L.aantal);
	for (const vletspel::VogelSoort& V : vletspel::VOGELS) Los(V.naam, V.aantal);
	UE_LOG(LogVlet, Display, TEXT("Klanken: %d van %d opnames geladen"), Klanken.Opnames.Num(), Wil);
}

void AVletPawn::SpeelKlanken(float DeltaSeconds)
{
	if (Klanken.Rond.Num() != vletspel::LUSSEN) return;
	const FVector Oog = Camera->GetComponentLocation();
	const vletspel::Klanken& K = Spel->klanken({ Oog.X * 0.01, Oog.Z * 0.01, Oog.Y * 0.01 }, Dag);
	const bool bAan = bGeluid && !(bMenu && bOnderweg);      // stil in de pauze
	Klanken.Aanloop = K.aanloop();
	Ruimte(static_cast<float>(K.galm()), K.dof());
	const auto Hard = [bAan](vletspel::KlankGroep Groep)
	{
		if (!bAan) return 0.0f;
		return static_cast<float>(vletspel::volume(Groep == vletspel::K_NATUUR ? vletspel::VOL_NATUUR : Groep == vletspel::K_MOTOR ? vletspel::VOL_MOTOR : vletspel::VOL_EFFECT));
	};
	const auto Zet = [](UAudioComponent* Speler, float Sterkte, float Toon)
	{
		if (!Speler->Sound) return;
		if (Sterkte < STIL)
		{
			if (Speler->IsPlaying()) Speler->Stop();
			return;
		}
		Speler->SetVolumeMultiplier(Sterkte);
		Speler->SetPitchMultiplier(Toon);
		if (!Speler->IsPlaying()) Speler->Play();
	};
	for (int32 Nr = 0; Nr < vletspel::LUSSEN; Nr++)
	{
		const vletspel::LusKlank& L = K.lus(Nr);
		const float Sterkte = Hard(vletspel::lus_groep(Nr)) * static_cast<float>(L.sterkte), Toon = static_cast<float>(L.toon), Deel = static_cast<float>(L.kant);
		if (Deel > 0.0f) Klanken.Kant[Nr]->SetWorldLocation(Plek(L.plek));
		Zet(Klanken.Rond[Nr], Sterkte * (1.0f - Deel), Toon);
		Zet(Klanken.Kant[Nr], Sterkte * Deel, Toon);
	}
	for (const vletspel::EenKlank& E : K.los())
	{
		const float Sterkte = Hard(E.groep) * static_cast<float>(E.sterkte);
		USoundWave* Opname = Klanken.Opnames.FindRef(FString::Printf(TEXT("%s_%d"), UTF8_TO_TCHAR(E.naam), E.nr));
		if (Opname && Sterkte >= STIL) UGameplayStatics::PlaySoundAtLocation(this, Opname, Plek(E.plek), Sterkte, static_cast<float>(E.toon), 0.0f, Klanken.Richting);
	}
	// bij een proefvaart met -geluid: wat er te horen hoort te zijn, om naast de beelden te leggen
	Klanken.Verslag -= DeltaSeconds;
	if (!MetFotos() || !bAan || Klanken.Verslag > 0.0) return;
	Klanken.Verslag = 5.0;
	FString Regel;
	for (int32 Nr = 0; Nr < vletspel::LUSSEN; Nr++) if (K.lus(Nr).sterkte > 0.01) Regel += FString::Printf(TEXT(" %s %.2f"), UTF8_TO_TCHAR(vletspel::LUS_OPNAME[Nr]), K.lus(Nr).sterkte);
	UE_LOG(LogVlet, Display, TEXT("Te horen:%s"), *Regel);
}

/// Galm onder een brug en in een diepe kolk, en alles dof als je binnen zit. Alleen iets doen als het verandert.
void AVletPawn::Ruimte(float Galm, bool bDof)
{
	static const FName GALM(TEXT("Ruimte"));
	Galm = FMath::RoundToFloat(Galm * 5.0f) / 5.0f;
	if (Galm != Klanken.GalmNu)
	{
		if (Galm > 0.0f) UGameplayStatics::ActivateReverbEffect(this, Klanken.Galm, GALM, 1.0f, Galm, 0.4f);
		else UGameplayStatics::DeactivateReverbEffect(this, GALM);
		Klanken.GalmNu = Galm;
	}
	if (bDof == Klanken.bDof) return;
	Klanken.bDof = bDof;
	const auto Zet = [bDof](UAudioComponent* Speler)
	{
		if (!Speler) return;
		Speler->SetLowPassFilterEnabled(bDof);
		Speler->SetLowPassFilterFrequency(bDof ? DOF : 20000.0f);
	};
	for (UAudioComponent* Speler : { WindGeluid.Get(), WaterGeluid.Get(), MotorLaag.Get(), MotorHoog.Get(), Diesel.Get() }) Zet(Speler);
	for (const TArray<TObjectPtr<UAudioComponent>>* Lijst : { &SchipGeluid, &Klanken.Viertakt, &Klanken.Rond, &Klanken.Kant }) for (UAudioComponent* Speler : *Lijst) Zet(Speler);
}
