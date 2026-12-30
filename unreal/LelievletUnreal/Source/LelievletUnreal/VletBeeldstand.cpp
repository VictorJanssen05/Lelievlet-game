// De beeldkwaliteit: Snel, Gewoon en Mooi. Snel is een eigen lichte stand voor laptops, met de hand samengesteld: het dure licht (Lumen, virtuele schaduw) gaat eruit, wat het
// beeld mooi houdt blijft: schaduw van de zon, gladde randen, golven en wolken. Het lichte water staat in Content/Python/plas/water_snel.py.
#include "VletPawn.h"

#include "HAL/IConsoleManager.h"
#include "Scalability.h"
#include "VletHulp.h"

namespace
{
	enum { SNEL, GEWOON, MOOI };
	constexpr float SCHERPTE = 60.0f;      // procent van het scherm, daarna netjes vergroot
	constexpr float KAART_LICHT = 120.0f;  // eigen meting van Unreal: 100 is een gewone videokaart uit 2013, een ingebouwde van nu haalt minder

	struct FKnop { const TCHAR* Naam; const TCHAR* Waarde; bool bAlleenSpelen; };
	const FKnop SnelKnoppen[] = {
		// gladde randen die ook het kleinere beeld vergroten; TSR (4) is mooier maar kostte op een snelle kaart al 2,6 ms
		{ TEXT("r.AntiAliasingMethod"), TEXT("2"), false },
		{ TEXT("r.TemporalAA.Upsampling"), TEXT("1"), false },
		// een gewone schaduwkaart van de zon, tot ongeveer 120 m
		{ TEXT("r.Shadow.Virtual.Enable"), TEXT("0"), false },
		{ TEXT("r.Shadow.CSM.MaxCascades"), TEXT("2"), false },
		{ TEXT("r.Shadow.MaxCSMResolution"), TEXT("1024"), false },
		{ TEXT("r.Shadow.DistanceScale"), TEXT("0.6"), false },
		// wolken: Unreal neemt er gewoon 96 monsters voor, dus pas daaronder scheelt het
		{ TEXT("r.VolumetricCloud.ViewRaySampleMaxCount"), TEXT("32"), false },
		{ TEXT("r.VolumetricCloud.Shadow.ViewRaySampleMaxCount"), TEXT("5"), false },
		{ TEXT("r.VolumetricCloud.ShadowMap.RaySampleMaxCount"), TEXT("32"), false },
		{ TEXT("r.VolumetricCloud.ShadowMap.MaxResolution"), TEXT("512"), false },
		// is de videokaart langer dan 30 ms bezig, dan zakt de scherpte vanzelf. Niet hoger dan 67: anders rekent een snellere kaart zich naar 30 fps toe
		{ TEXT("r.DynamicRes.MinScreenPercentage"), TEXT("42"), true },
		{ TEXT("r.DynamicRes.MaxScreenPercentage"), TEXT("67"), true },
		{ TEXT("r.DynamicRes.FrameTimeBudget"), TEXT("30"), true },
		{ TEXT("r.DynamicRes.OperationMode"), TEXT("2"), true },
		{ TEXT("t.MaxFPS"), TEXT("60"), true },      // meer maakt een laptop alleen maar warm
	};
	TArray<TPair<IConsoleVariable*, FString>> Terug;      // zoals het stond

	/// Met dezelfde voorrang als waarmee hij gezet was: lager weigert Unreal, en met een hogere kan een gewone beeldstand er daarna niet meer aan komen.
	void Zet(IConsoleVariable* Knop, const FString& Waarde)
	{
		const uint32 Was = static_cast<uint32>(Knop->GetFlags()) & static_cast<uint32>(ECVF_SetByMask);
		Knop->Set(*Waarde, static_cast<EConsoleVariableFlags>(FMath::Max(Was, static_cast<uint32>(ECVF_SetByScalability))));
	}
}

void AVletPawn::ZetBeeld(int32 Nr)
{
	const bool bWasSnel = !Terug.IsEmpty();
	for (const TPair<IConsoleVariable*, FString>& T : Terug) Zet(T.Key, T.Value);
	Terug.Reset();
	// hoog is de stand waarin de plas gemaakt is
	BeeldNr = Nr;
	Scalability::FQualityLevels Niveau;
	Niveau.SetFromSingleQualityLevel(Nr == MOOI ? 3 : 1);
	if (Nr == MOOI) Niveau.ResolutionQuality = 0.0f;      // 0 = de scherpte die Unreal zelf bij het scherm kiest; vol uitgerekend kost een derde van de fps
	if (Nr == MOOI) Niveau.GlobalIlluminationQuality = 2;      // de hoogste stand van het weerkaatste licht is bedoeld voor 30 beelden per seconde
	if (Nr == SNEL)
	{
		Niveau.ResolutionQuality = SCHERPTE;
		Niveau.GlobalIlluminationQuality = 0;
		Niveau.ReflectionQuality = 0;
	}
	Scalability::SetQualityLevels(Niveau, bWasSnel);      // na Snel alles opnieuw, ook wat voor Unreal gelijk lijkt gebleven
	if (Nr == SNEL)
	{
		for (const FKnop& K : SnelKnoppen)
		{
			if (K.bAlleenSpelen && MetFotos()) continue;      // bij het meten telt juist wat er zonder grens uitkomt
			IConsoleVariable* Knop = IConsoleManager::Get().FindConsoleVariable(K.Naam);
			if (!Knop)
			{
				UE_LOG(LogVlet, Warning, TEXT("Snel: %s bestaat niet"), K.Naam);
				continue;
			}
			Terug.Emplace(Knop, Knop->GetString());
			Zet(Knop, K.Waarde);
			UE_LOG(LogVlet, Display, TEXT("Snel: %s van %s naar %s"), K.Naam, *Terug.Last().Value, *Knop->GetString());
		}
	}
	ZetWaterStof();
}

/// De eerste keer, als er nog niets gekozen is: laat Unreal de videokaart meten (duurt ongeveer een seconde, achter het laadscherm).
int32 vletunreal::PassendBeeld()
{
	const float Kaart = Scalability::BenchmarkQualityLevels(10).GPUBenchmarkResults;
	const int32 Nr = Kaart > 0.0f && Kaart < KAART_LICHT ? SNEL : GEWOON;
	UE_LOG(LogVlet, Display, TEXT("Eerste start: videokaart scoort %.0f, beeld %s"), Kaart, Nr == SNEL ? TEXT("Snel") : TEXT("Gewoon"));
	return Nr;
}
