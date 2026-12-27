// De module van het spel aanmelden bij Unreal, en meteen op de goede kaart beginnen.
#include "GameMapsSettings.h"
#include "Misc/CommandLine.h"
#include "Misc/ConfigCacheIni.h"
#include "Misc/CoreDelegates.h"
#include "Misc/PackageName.h"
#include "Misc/Parse.h"
#include "Modules/ModuleManager.h"
#include "VletHulp.h"
#include "../../../zeilkern/spel/gebied.h"

/// Wie de vorige keer in Harderhaven stopte, begint daar ook weer: zonder dit laadt eerst de hele plas en daarna pas Harderhaven.
class FLelievletModule : public FDefaultGameModuleImpl
{
	virtual void StartupModule() override { Wacht = FCoreDelegates::GetOnPostEngineInit().AddStatic(&FLelievletModule::KiesLevel); }
	virtual void ShutdownModule() override { FCoreDelegates::GetOnPostEngineInit().Remove(Wacht); }

	static void KiesLevel()
	{
		// foto's en proefvaarten beginnen altijd op de plas; AVletPawn::LeesGebied brengt ze waar ze moeten zijn
		const FString Regel = FString(FCommandLine::Get()).ToLower();
		if (GIsEditor || Regel.Contains(TEXT("foto")) || Regel.Contains(TEXT("proefvaart")) || Regel.Contains(TEXT("laadfilm")) || Regel.Contains(TEXT("-harderhaven"))) return;
		int32 Plek = 0;
		GConfig->GetInt(TEXT("Vlet.Menu"), TEXT("Plek"), Plek, GGameUserSettingsIni);      // zie AVletPawn::BewaarKeuzes
		if (Plek <= 0 || Plek >= static_cast<int32>(UE_ARRAY_COUNT(vletspel::STARTPLEKKEN))) return;
		const FString Level = FString(TEXT("/Game/Plas/")) + UTF8_TO_TCHAR(vletspel::GEBIEDEN[vletspel::STARTPLEKKEN[Plek].gebied].level);
		if (!FPackageName::DoesPackageExist(Level)) return;
		UE_LOG(LogVlet, Display, TEXT("Begin op %s"), *Level);
		UGameMapsSettings::SetGameDefaultMap(Level);
	}

	FDelegateHandle Wacht;
};

IMPLEMENT_PRIMARY_GAME_MODULE(FLelievletModule, LelievletUnreal, "LelievletUnreal");
