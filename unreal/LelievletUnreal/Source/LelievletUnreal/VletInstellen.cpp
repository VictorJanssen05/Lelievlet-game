// Instellingen in Unreal: het scherm openen, bewaren, en welke toets bij een actie hoort. De lijst met acties staat in zeilkern/spel/toetsen.cpp,
// de voorkeuren in spel/voorkeuren.cpp en het scherm in spel/instel_scherm.cpp.
#include "VletPawn.h"

#include "GameFramework/PlayerController.h"
#include "InputCoreTypes.h"
#include "Misc/ConfigCacheIni.h"
#include "VletHulp.h"
#include "toetsen.h"

namespace
{
	const TCHAR* const INSTEL_VAK = TEXT("Vlet.Instellingen");
	const TCHAR* const INSTEL_REGEL = TEXT("Regel");

	/// De toetsen van een actie. Alleen opnieuw opgezocht als de speler iets veranderde.
	const TArray<FKey>& Knoppen(vletspel::Actie A)
	{
		static TArray<TArray<FKey>> Lijst;
		static int32 Versie = -1;
		if (Versie != vletspel::toetsen_versie())
		{
			Versie = vletspel::toetsen_versie();
			Lijst.Reset();
			for (int32 I = 0; I < vletspel::ACTIES; I++)
			{
				TArray<FKey>& Een = Lijst.AddDefaulted_GetRef();
				for (const std::string& Naam : vletspel::toetsen_van(static_cast<vletspel::Actie>(I)))
				{
					const FKey Knop{ FName(UTF8_TO_TCHAR(Naam.c_str())) };
					if (Knop.IsValid()) Een.Add(Knop);
					else UE_LOG(LogVlet, Warning, TEXT("Toets '%s' bestaat niet"), UTF8_TO_TCHAR(Naam.c_str()));
				}
			}
		}
		return Lijst[A];
	}
}

/// 1 zolang een toets van deze actie ingedrukt is, anders 0.
double AVletPawn::Houdt(vletspel::Actie A) const
{
	const APlayerController* Speler = Cast<APlayerController>(GetController());
	if (Speler) for (const FKey& K : Knoppen(A)) if (Speler->IsInputKeyDown(K)) return 1.0;
	return 0.0;
}

/// Alleen in het beeld waarin de toets omlaag gaat.
bool AVletPawn::Drukt(vletspel::Actie A) const
{
	if (Paneel.drukt(A)) return true;      // op zijn knop in beeld geklikt
	const APlayerController* Speler = Cast<APlayerController>(GetController());
	if (Speler) for (const FKey& K : Knoppen(A)) if (Speler->WasInputKeyJustPressed(K)) return true;
	return false;
}

/// Voor foto's en proefvaarten blijft alles op de standaard.
bool AVletPawn::MetFotos() const { return bProefvaart || bMenuFoto || bLesFoto || bWalFoto || bPadFoto || bUitlegFoto || !SamenFoto.IsEmpty(); }

void AVletPawn::LeesInstellingen()
{
	FString Regel;
	if (!MetFotos()) GConfig->GetString(INSTEL_VAK, INSTEL_REGEL, Regel, GGameUserSettingsIni);
	vletspel::lees_instellingen(TCHAR_TO_UTF8(*Regel));
	InstelBewaard = vletspel::instel_regel();
}

void AVletPawn::OpenInstellingen()
{
	if (!bMenu) return;
	HaalMenuWeg();
	Spel->open_instellingen();
}

/// Elk beeld dat het scherm open is.
void AVletPawn::BewaarInstellingen()
{
	const std::string Nu = vletspel::instel_regel();
	if (Nu == InstelBewaard) return;
	InstelBewaard = Nu;
	bGeluid = true;      // wie aan de schuiven zit, wil het horen
	if (MetFotos()) return;
	GConfig->SetString(INSTEL_VAK, INSTEL_REGEL, UTF8_TO_TCHAR(Nu.c_str()), GGameUserSettingsIni);
	GConfig->Flush(false, GGameUserSettingsIni);
}
