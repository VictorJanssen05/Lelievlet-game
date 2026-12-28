// -bootfoto: de zeilen, de bakke fok, lak en hout van dichtbij, een rif, en elke vlag bij weinig en bij veel wind. Ook met -harderhaven.
// -bootfoto -schaduwproef: dezelfde blik op de zeilen met telkens een andere instelling voor de schaduw, met de beeldsnelheid in het logboek.
#include "VletPawn.h"

#include "Camera/CameraComponent.h"
#include "Engine/DirectionalLight.h"
#include "EngineUtils.h"
#include "HAL/IConsoleManager.h"
#include "Misc/CommandLine.h"
#include "Misc/Parse.h"
#include "VletHulp.h"

namespace
{
	constexpr double BEGIN = 20.0, VLAGGEN = 62.0, PER_VLAG = 4.0;      // s
	constexpr int32 RONDES = 2;

	struct FSchaduw { const TCHAR* Naam; const TCHAR* Knop; float Waarde; };
	const FSchaduw Schaduwen[] = {
		{ TEXT("gewoon"), nullptr, 0.0f },
		{ TEXT("vast_aantal_stralen"), TEXT("r.Shadow.Virtual.SMRT.AdaptiveRayCount"), 0.0f },
		{ TEXT("doek_smalle_zon"), TEXT("r.Shadow.Virtual.SubsurfaceShadowMinSourceAngle"), 1.3f },
		{ TEXT("geen_schermstraal"), TEXT("r.Shadow.Virtual.ScreenRayLength"), 0.0f },
		{ TEXT("fijner_bewegend"), TEXT("r.Shadow.Virtual.ResolutionLodBiasDirectionalMoving"), -1.0f },
		{ TEXT("16_stralen"), TEXT("r.Shadow.Virtual.SMRT.RayCountDirectional"), 16.0f },
		{ TEXT("altijd_beweging"), TEXT("r.Velocity.ForceOutput"), 1.0f },
		{ TEXT("nog_eens_gewoon"), nullptr, 0.0f },      // verschilt de beeldsnelheid hier van de eerste, dan zegt een klein verschil niets
	};
	constexpr double PER_SCHADUW = 9.0, WENNEN = 4.0;      // s
}

void AVletPawn::BootFotos(float DeltaSeconds)
{
	WalIn = vletspel::Invoer();
	const double Toen = ProefWacht;
	ProefWacht += DeltaSeconds;
	const auto Nu = [&](double Tijd) { return Toen < Tijd && ProefWacht >= Tijd; };
	const double T = ProefWacht;
	if (Nu(BEGIN)) { BeginPlek(); Spel->zet_windkracht(4.0); }
	if (T < BEGIN) return;
	WalIn.automaat = true;
	WalIn.koers_doel = Spel->meters().wind_uit + 75.0;
	static const bool bSchaduw = FParse::Param(FCommandLine::Get(), TEXT("schaduwproef"));
	if (bSchaduw) { SchaduwProef(T, Toen); return; }
	struct FBlik { double Tot, Graden, Hoogte, Afstand; const TCHAR* Naam; };      // graden: van welke kant de camera kijkt, 180 is van achteren
	const FBlik Blikken[] = {
		{ 28.0, 90.0, 0.10, 7.5, TEXT("boot_1_zeilen_bakboord") }, { 31.0, 270.0, 0.10, 7.5, TEXT("boot_2_zeilen_stuurboord") },
		{ 34.0, 155.0, 0.20, 5.0, TEXT("boot_3_achterlijk") }, { 40.0, 35.0, 0.25, 6.0, TEXT("boot_4_fok_bak") },
		{ 43.0, 300.0, 0.30, 6.0, TEXT("boot_5_fok_bak_andere_kant") }, { 48.0, ZonKant(60.0), 0.12, 4.2, TEXT("boot_6_lak") },
		{ 51.0, 200.0, 0.75, 3.0, TEXT("boot_7_hout") }, { 60.0, ZonKant(80.0), 0.12, 6.0, TEXT("boot_8_rif") },
	};
	WalIn.fok_over = Nu(34.5) || Nu(43.5);
	if (Nu(51.2)) BeginPlek();      // na een minuut varen ligt er een steiger met boten tussen de camera en het rif
	WalIn.rif_stap = Nu(51.5) ? 2 : 0;
	const vletspel::Houding B = Spel->vaartuig();
	Stand = ECamera::Vrij;
	KijkRust = 0.0;
	for (const FBlik& P : Blikken)
	{
		if (Toen >= P.Tot) continue;
		KijkRichting = FMath::Atan2(-B.x.z, B.x.x) + FMath::DegreesToRadians(P.Graden);
		KijkHoogte = P.Hoogte;
		KijkAfstand = P.Afstand;
		if (Nu(P.Tot)) Foto(P.Naam);
		break;
	}
	const int32 Aantal = static_cast<int32>(Spel->vlaggen().size());
	for (int32 Nr = 0; Nr < Aantal * RONDES; Nr++)
	{
		const double Van = VLAGGEN + PER_VLAG * Nr;
		if (Nu(Van)) Spel->zet_windkracht(Nr < Aantal ? 2.0 : 6.0);
		if (Nu(Van + PER_VLAG - 0.5)) Foto(*FString::Printf(TEXT("vlag_%d_%s"), Nr % Aantal + 1, Nr < Aantal ? TEXT("weinig_wind") : TEXT("veel_wind")));
	}
	if (Nu(VLAGGEN + PER_VLAG * Aantal * RONDES + 1.0))
	{
		UE_LOG(LogVlet, Display, TEXT("Foto's van de boot en de vlaggen klaar, %.1f fps"), Fps);
		Stoppen();
	}
}

/// Dezelfde hoek van de boeg af, maar aan de kant waar de zon op de romp schijnt.
double AVletPawn::ZonKant(double Graden) const
{
	const FVector Stuurboord = Richting(Spel->vaartuig().z);
	for (TActorIterator<ADirectionalLight> Zon(GetWorld()); Zon; ++Zon)
		if (FVector::DotProduct(-Zon->GetActorForwardVector(), Stuurboord) > 0.0) return 360.0 - Graden;
	return Graden;
}

/// Zet om de beurt een instelling voor de schaduw om, maakt een foto van elke kant en schrijft de beeldsnelheid op.
void AVletPawn::SchaduwProef(double Tijd, double Toen)
{
	static FString Was;
	static double Som = 0.0;
	static int32 Beelden = 0;
	const int32 Nr = FMath::FloorToInt32((Tijd - BEGIN) / PER_SCHADUW), Vorige = Toen < BEGIN ? -1 : FMath::FloorToInt32((Toen - BEGIN) / PER_SCHADUW);
	const double In = Tijd - BEGIN - Nr * PER_SCHADUW, InToen = Vorige == Nr ? Toen - BEGIN - Nr * PER_SCHADUW : 0.0;
	const auto Knop = [](int32 I) { return Schaduwen[I].Knop ? IConsoleManager::Get().FindConsoleVariable(Schaduwen[I].Knop) : nullptr; };
	if (Nr != Vorige)
	{
		if (Vorige >= 0)
		{
			UE_LOG(LogVlet, Display, TEXT("Schaduwproef %s: %.1f fps"), Schaduwen[Vorige].Naam, Som > 0.0 ? Beelden / Som : 0.0);
			if (IConsoleVariable* K = Knop(Vorige)) K->Set(*Was, ECVF_SetByConsole);
		}
		if (Nr >= UE_ARRAY_COUNT(Schaduwen)) { Stoppen(); return; }
		if (IConsoleVariable* K = Knop(Nr))
		{
			Was = K->GetString();
			K->Set(*FString::SanitizeFloat(Schaduwen[Nr].Waarde), ECVF_SetByConsole);
			UE_LOG(LogVlet, Display, TEXT("Schaduwproef %s: %s van %s naar %s"), Schaduwen[Nr].Naam, Schaduwen[Nr].Knop, *Was, *K->GetString());
		}
		else if (Schaduwen[Nr].Knop) UE_LOG(LogVlet, Warning, TEXT("Schaduwproef: %s bestaat niet"), Schaduwen[Nr].Knop);
		Som = 0.0;
		Beelden = 0;
		BeginPlek();      // elke instelling vanaf dezelfde plek, anders vergelijk je de achtergrond
	}
	const vletspel::Houding B = Spel->vaartuig();
	const double Halverwege = 0.5 * (WENNEN + PER_SCHADUW);
	Stand = ECamera::Vrij;
	KijkRust = 0.0;
	KijkRichting = FMath::Atan2(-B.x.z, B.x.x) + FMath::DegreesToRadians(In < Halverwege ? 270.0 : 90.0);
	KijkHoogte = 0.10;
	KijkAfstand = 6.0;
	if (In > WENNEN) { Som += Tijd - Toen; Beelden++; }
	const auto Nu = [&](double Moment) { return InToen < Moment && In >= Moment; };
	if (Nu(Halverwege - 0.1)) Foto(*FString::Printf(TEXT("schaduw_%d_%s_stuurboord"), Nr + 1, Schaduwen[Nr].Naam));
	if (Nu(PER_SCHADUW - 0.1)) Foto(*FString::Printf(TEXT("schaduw_%d_%s_bakboord"), Nr + 1, Schaduwen[Nr].Naam));
}

/// Tijdens -bootfoto kijkt de camera van opzij naar een vlag; geeft nee als het gewoon de camera van de boot moet zijn.
bool AVletPawn::VlagCamera()
{
	const std::vector<vletspel::VlagBeeld>& Vlaggen = Spel->vlaggen();
	const int32 Nr = FMath::FloorToInt32((ProefWacht - VLAGGEN) / PER_VLAG), Aantal = static_cast<int32>(Vlaggen.size());
	if (!bBootFoto || Nr < 0 || Nr >= Aantal * RONDES) return false;
	const vletspel::VlagBeeld& Vlag = Vlaggen[Nr % Aantal];
	if (!Vlag.zichtbaar || Vlag.punten.empty()) return false;
	const double Wind = FMath::DegreesToRadians(Spel->meters().wind_uit);
	const FVector Stok = Plek(Vlag.punten[0]), Mee = Richting({ -FMath::Sin(Wind), 0.0, FMath::Cos(Wind) });
	const FVector Doel = Stok + Mee * 60.0 - FVector::UpVector * 50.0, Van = Doel + FVector::CrossProduct(Mee, FVector::UpVector) * 420.0 - FVector::UpVector * 70.0;
	Camera->SetWorldLocationAndRotation(Van, FRotationMatrix::MakeFromXZ(Doel - Van, FVector::UpVector).ToQuat());
	return true;
}
