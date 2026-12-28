// -avontuursluisfoto: de Avontuur vaart zelf van de plas door het Kralingseverlaat naar de Boezem, met foto's onderweg. Het varen staat in spel/sluisschipper.cpp.
#include "VletPawn.h"

#include "Misc/FileHelper.h"
#include "VletHulp.h"
#include "sluisschipper.h"

void AVletPawn::AvontuurSluisFotos(float DeltaSeconds)
{
	using vletspel::SluisSchipper;
	constexpr double BEGIN = 20.0, LANGST = 600.0;      // s: eerst alles laden; en nooit langer dan dit
	static TUniquePtr<SluisSchipper> Kapitein;
	static int32 FotoNr = 0;                              // zoveel foto's zijn er al
	WalIn = vletspel::Invoer();
	ProefWacht += DeltaSeconds;
	if (ProefWacht < BEGIN) return;
	if (!Kapitein)
	{
		TArray<uint8> Ruw;
		const FString Pad = GegevensPad(TEXT("route.json"));
		if (Pad.IsEmpty() || !FFileHelper::LoadFileToArray(Ruw, *Pad) || Spel->motorboten().size() <= static_cast<size_t>(SluisSchipper::NR)) return Stoppen();
		Kapitein = MakeUnique<SluisSchipper>(std::string(reinterpret_cast<const char*>(Ruw.GetData()), static_cast<size_t>(Ruw.Num())), true, false, true);
		Kapitein->begin(*Spel);
		return;
	}
	WalIn = Kapitein->stap(*Spel, DeltaSeconds);
	if (ProefWacht > BEGIN + 2.0 && ProefWacht - DeltaSeconds <= BEGIN + 2.0) WalIn.stuurhut = !Spel->meters().stuurhut_laag;      // de brug voor de sluis is 2,5 m hoog

	// elke foto hoort bij een plek in de vaarrichting (m vanaf de deuren aan de Boezem), of bij zoveel seconden in een fase
	struct FMoment { SluisSchipper::Fase Fase; double Langs, Sinds, Graden, Hoogte, Afstand; const TCHAR* Naam; };      // graden: van welke kant de camera kijkt, 180 is van achteren
	static const FMoment Momenten[] = {
		{ SluisSchipper::ERIN, 62.0, 0.0, 180.0, 0.35, 26.0, TEXT("avontuur_sluis_1_ervoor") }, { SluisSchipper::ERIN, 30.0, 0.0, 15.0, 0.50, 22.0, TEXT("avontuur_sluis_2_invaren") },
		{ SluisSchipper::VASTMAKEN, 99.0, 4.5, 60.0, 0.55, 18.0, TEXT("avontuur_sluis_3_vastgemaakt") }, { SluisSchipper::SCHUTTEN, 99.0, 20.0, 90.0, 0.60, 22.0, TEXT("avontuur_sluis_4_opzij") },
		{ SluisSchipper::SCHUTTEN, 99.0, 32.0, 180.0, 0.40, 22.0, TEXT("avontuur_sluis_5_achter") }, { SluisSchipper::LOSMAKEN, 99.0, 5.0, 150.0, 0.90, 24.0, TEXT("avontuur_sluis_6_deuren_open") },
		{ SluisSchipper::ERUIT, -4.0, 0.0, 20.0, 0.40, 24.0, TEXT("avontuur_sluis_7_uitvaren") }, { SluisSchipper::ERUIT, -30.0, 0.0, 165.0, 0.35, 28.0, TEXT("avontuur_sluis_8_erdoor") },
	};
	const int32 Aantal = static_cast<int32>(UE_ARRAY_COUNT(Momenten));
	if (FotoNr < Aantal)
	{
		const FMoment& M = Momenten[FotoNr];
		const vletspel::Houding B = Spel->vaartuig();
		Stand = ECamera::Vrij;
		KijkRichting = FMath::Atan2(-B.x.z, B.x.x) + FMath::DegreesToRadians(M.Graden);
		KijkHoogte = M.Hoogte;
		KijkAfstand = M.Afstand;
		KijkRust = 0.0;
		if (Kapitein->fase > M.Fase || (Kapitein->fase == M.Fase && Kapitein->langs < M.Langs && Kapitein->sinds > M.Sinds))
		{
			Foto(M.Naam);
			UE_LOG(LogVlet, Display, TEXT("%s: %.1f m langs, %.2f m naast het midden, klap %.2f m/s, %.1f fps"), M.Naam, Kapitein->langs, Kapitein->dwars, Spel->meters().klap_ms, Fps);
			FotoNr++;
			ProefStap = 0;
		}
		if (ProefWacht < BEGIN + LANGST) return;
		UE_LOG(LogVlet, Warning, TEXT("De Avontuur kwam niet door de sluis: %.1f m langs"), Kapitein->langs);
	}
	else if (++ProefStap < 90) return;      // de laatste foto eerst laten opslaan
	UE_LOG(LogVlet, Display, TEXT("Foto's van de Avontuur in de sluis klaar, %d stuks"), FotoNr);
	Kapitein.Reset();
	FotoNr = 0;
	Stoppen();
}
