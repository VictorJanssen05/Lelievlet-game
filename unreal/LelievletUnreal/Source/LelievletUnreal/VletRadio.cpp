// Speelt de radio in de botenloods af. Welk nummer, hoe hard en of het dof klinkt staat in zeilkern/spel/klus_radio.cpp.
#include "VletPawn.h"

#include "Components/AudioComponent.h"
#include "Sound/SoundAttenuation.h"
#include "Sound/SoundWave.h"
#include "VletHulp.h"
#include "klus_beeld.h"
#include "voorkeuren.h"

namespace
{
	constexpr float DOOR_DE_WAND = 420.0f;      // Hz: buiten hoor je door de dichte deuren vooral de bas
	constexpr float STIL = 0.002f;
}

void AVletPawn::SpeelRadio(float DeltaSeconds)
{
	const vletspel::RadioBeeld& R = Spel->klus().radio;
	if (!Klanken.Radio)
	{
		if (R.sterkte <= 0.0) return;
		Klanken.Radio = NewObject<UAudioComponent>(this);
		Klanken.Radio->SetupAttachment(Wortel);
		Klanken.Radio->bAutoActivate = false;
		Klanken.Radio->bAllowSpatialization = true;
		Klanken.Radio->AttenuationSettings = Klanken.Richting;
		Klanken.Radio->SetVolumeMultiplier(0.0f);
		Klanken.Radio->RegisterComponent();
		Klanken.bRadioAan = R.aan;
	}
	if (R.aan != Klanken.bRadioAan)      // aan of uit blijft zo tot de volgende keer spelen
	{
		Klanken.bRadioAan = R.aan;
		const bool bWas = bGeluid;
		BewaarInstellingen();
		bGeluid = bWas;
	}
	UAudioComponent* Speler = Klanken.Radio;
	const bool bPauze = bMenu && bOnderweg;
	const float Wil = bGeluid && !bPauze ? static_cast<float>(vletspel::volume(vletspel::VOL_MUZIEK) * R.sterkte) : 0.0f;
	const float Nu = FMath::FInterpTo(Speler->VolumeMultiplier, Wil, DeltaSeconds, 6.0f);      // niet ineens zachter als er een deur dichtgaat
	Speler->SetVolumeMultiplier(Nu);
	Speler->SetPaused(bPauze);
	if (R.sterkte <= 0.0)
	{
		if (Nu < STIL && Speler->IsPlaying()) Speler->Stop();
		return;
	}
	if (R.keer == Klanken.RadioKeer) return Demp(R.dof);
	Klanken.RadioKeer = R.keer;
	const FString Naam = FString::Printf(TEXT("radio_%d"), R.nummer + 1);
	USoundWave* Opname = LoadObject<USoundWave>(nullptr, *FString::Printf(TEXT("/Game/Plas/geluid/%s.%s"), *Naam, *Naam));
	if (!Opname) UE_LOG(LogVlet, Warning, TEXT("Klank '%s' ontbreekt"), *Naam);
	Speler->Stop();
	Speler->SetSound(Opname);
	Speler->SetWorldLocation(Plek(R.plek));
	if (Opname) Speler->Play();
	Demp(R.dof);
}

void AVletPawn::Demp(bool bDof)
{
	Klanken.Radio->SetLowPassFilterEnabled(bDof);
	Klanken.Radio->SetLowPassFilterFrequency(bDof ? DOOR_DE_WAND : 20000.0f);
}
