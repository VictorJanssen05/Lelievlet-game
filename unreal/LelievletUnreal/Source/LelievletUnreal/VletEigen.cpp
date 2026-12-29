// Mijn Vlet en Jouw zeiler in Unreal: de schermen openen, het profiel bewaren, en de camera die rond je boot of je zeiler draait. De schermen
// zelf staan in de zeilkern (spel/vlet_scherm.cpp en spel/zeiler_scherm.cpp), de verf in VletEigenVerf.cpp.
#include "VletPawn.h"

#include "Camera/CameraComponent.h"
#include "GameFramework/PlayerController.h"
#include "HAL/FileManager.h"
#include "InputCoreTypes.h"
#include "Misc/FileHelper.h"
#include "Misc/Paths.h"
#include "ProceduralMeshComponent.h"
#include "VletHulp.h"

namespace
{
	constexpr double WACHT = 1.5, ZEKER = 120.0;      // s na een verandering; en zo vaak voor de uren en de afstand
	constexpr double KOLOM = 614.0;                   // zo breed is het scherm links, op 1080 hoog

	/// Kijkpunt in de boot (m), richting (0 = van voren, + = stuurboord), hoogte en afstand; zoals KIJK in scripts/ui/menu_vaart.gd.
	struct FBlik { FVector Punt; double Hoek, Hoogte, Afstand; };
	const FBlik BLIKKEN[] = {
		{ FVector(0.0, 1.7, 0.0), -2.15, 0.10, 11.5 },
		{ FVector(1.75, 0.50, -0.4), -0.95, 0.12, 3.6 },
		{ FVector(-0.7, 3.6, 0.0), -1.75, 0.02, 7.2 },
		{ FVector(-0.2, 1.45, 0.0), -1.8, 0.16, 3.1 },
		{ FVector(-1.70, 1.05, 0.42), 0.95, 0.12, 2.8 },      // de stuurman, van voren aan de kant waar hij zit
	};

	FString ProfielPad() { return FPaths::ConvertRelativePathToFull(FPaths::ProjectSavedDir()) / TEXT("Profiel") / TEXT("vletprofiel.txt"); }

	bool LeesBestand(const FString& Pad, std::string& Uit)
	{
		TArray<uint8> Ruw;
		if (!FPaths::FileExists(Pad) || !FFileHelper::LoadFileToArray(Ruw, *Pad)) return false;
		Uit.assign(reinterpret_cast<const char*>(Ruw.GetData()), static_cast<size_t>(Ruw.Num()));
		return true;
	}

	/// Eerst helemaal opschrijven, dan pas de vorige vervangen: gaat de stroom eraf, dan is er altijd een goede.
	bool SchrijfBestand(const FString& Pad, const std::string& Tekst)
	{
		const FString Nieuw = Pad + TEXT(".tmp"), Oud = Pad + TEXT(".bak");
		const TArrayView<const uint8> Bytes(reinterpret_cast<const uint8*>(Tekst.data()), static_cast<int32>(Tekst.size()));
		if (!FFileHelper::SaveArrayToFile(Bytes, *Nieuw)) return false;
		IFileManager& Schijf = IFileManager::Get();
		if (FPaths::FileExists(Pad) && !Schijf.Move(*Oud, *Pad, true)) return false;
		return Schijf.Move(*Pad, *Nieuw, true);
	}
}

/// Het profiel van de vorige keer. Is het bestand beschadigd, dan het nieuwste andere dat wel klopt.
void AVletPawn::LeesEigen()
{
	bool bGevonden = false, bStuk = false;
	if (!MetFotos())
	{
		for (const TCHAR* Eind : { TEXT(""), TEXT(".tmp"), TEXT(".bak") })
		{
			std::string Tekst;
			if (!LeesBestand(ProfielPad() + Eind, Tekst)) continue;
			if (Spel->zet_profiel(Tekst))
			{
				bGevonden = true;
				break;
			}
			bStuk = true;
			UE_LOG(LogVlet, Warning, TEXT("Profiel %s is beschadigd"), *(ProfielPad() + Eind));
		}
	}
	if (bStuk && !bGevonden) IFileManager::Get().Copy(*(ProfielPad() + TEXT(".stuk")), *ProfielPad());      // nooit zomaar weggooien
	Spel->profiel(&Eigen.Versie);
	Eigen.Bewaard = Spel->profiel_tekst();
	if (!MetFotos()) Spel->kleed_nieuweling(FMath::RandHelper(1000));      // telt als een verandering, dus wordt zo bewaard
	KeuzeLijst[0].Standen = BootNamen();
}

/// Elk beeld: na een verandering even wachten en dan bewaren, en om de twee minuten voor de uren en de afstand.
void AVletPawn::BewaarEigen(float DeltaSeconds, bool bNu)
{
	int32 Nu = 0;
	Spel->profiel(&Nu);
	if (Nu != Eigen.Versie)
	{
		Eigen.Versie = Nu;
		if (Eigen.Wacht < 0.0) Eigen.Wacht = WACHT;
		KleedZeiler(Schipper, Spel->profiel().zeiler);
		KeuzeLijst[0].Standen = BootNamen();
	}
	const vletspel::EigenBeeld Beeld = Spel->eigen_beeld();
	if (const int32 Waar = Beeld.er ? Beeld.plek : -1; Waar != Eigen.Plek)      // bij samen zeilen op de plek die de server geeft
	{
		Eigen.Plek = Waar;
		KeuzeLijst[0].Standen = BootNamen();
	}
	Eigen.Zeker += DeltaSeconds;
	const bool bTijd = Eigen.Wacht >= 0.0 && (Eigen.Wacht -= DeltaSeconds) < 0.0;
	if (!bNu && !bTijd && Eigen.Zeker < ZEKER) return;
	Eigen.Wacht = -1.0;
	Eigen.Zeker = 0.0;
	if (MetFotos()) return;
	const std::string Tekst = Spel->profiel_tekst();
	if (Tekst == Eigen.Bewaard) return;
	if (SchrijfBestand(ProfielPad(), Tekst)) Eigen.Bewaard = Tekst;
	else UE_LOG(LogVlet, Warning, TEXT("Het profiel kon niet bewaard worden in %s"), *ProfielPad());
}

void AVletPawn::OpenMijnVlet()
{
	if (!bMenu) return;
	if (Gebied > 0 && !Spel->samen()) return Reis(0, TEXT("mijnvlet"));      // je eigen vlet ligt bij Maasgroep 18
	if (!bOnderweg && MotorKeuze >= 0)      // achter het menu lag een motorboot
	{
		MotorKeuze = -1;
		BeginPlek();
	}
	HaalMenuWeg();
	Spel->open_mijn_vlet(!bOnderweg);
	if (!bOnderweg && !Spel->samen()) BootNr = Spel->boot_nr();
}

void AVletPawn::OpenZeiler()
{
	if (!bMenu) return;
	HaalMenuWeg();
	Spel->open_zeiler();
}

/// Zolang een van de twee schermen open is, draait de camera daaromheen; slepen of de rechterstick draait, het muiswiel zoomt.
bool AVletPawn::KijkEigen(float DeltaSeconds)
{
	if (!Spel->eigen_open())
	{
		if (Eigen.Kijk >= 0) bKijkKlaar = false;
		Eigen.Kijk = -1;
		return false;
	}
	const int32 Wat = static_cast<int32>(Spel->eigen_beeld().kijk);
	FBlik Blik = BLIKKEN[Wat];
	const bool bBakboord = Wat == vletspel::EigenBeeld::ZEILER && !Spel->aan_stuurboord();
	if (bBakboord != Eigen.bBakboord && Wat == Eigen.Kijk) Eigen.Hoek = -Eigen.Hoek;      // hij verzit: mee naar de andere kant, anders hangt het zeil voor zijn gezicht
	Eigen.bBakboord = bBakboord;
	if (bBakboord)
	{
		Blik.Punt.Z = -Blik.Punt.Z;
		Blik.Hoek = -Blik.Hoek;
	}
	const bool bMeteen = Eigen.Kijk < 0;
	if (Wat != Eigen.Kijk)
	{
		Eigen.Kijk = Wat;
		Eigen.Hoek = Blik.Hoek;
		Eigen.Hoogte = Blik.Hoogte;
		Eigen.Afstand = Blik.Afstand;
	}
	if (const APlayerController* Speler = Cast<APlayerController>(GetController()))
	{
		int32 Breed = 0, Hoog = 0;
		Speler->GetViewportSize(Breed, Hoog);
		float X = 0.0f, Y = 0.0f;
		const bool bMuis = Hoog > 0 && Speler->GetMousePosition(X, Y);
		const FVector2D Muis(X * 1080.0 / FMath::Max(1, Hoog), Y * 1080.0 / FMath::Max(1, Hoog));
		if (bMuis && Speler->WasInputKeyJustPressed(EKeys::LeftMouseButton)) Eigen.bSleept = Muis.X > KOLOM;
		if (!Speler->IsInputKeyDown(EKeys::LeftMouseButton)) Eigen.bSleept = false;
		FVector2D Draai = Eigen.bSleept ? (Muis - Eigen.Muis) * 0.006 : FVector2D::ZeroVector;
		Eigen.Muis = Muis;
		const FVector2D Stick(Speler->GetInputAnalogKeyState(EKeys::Gamepad_RightX), Speler->GetInputAnalogKeyState(EKeys::Gamepad_RightY));      // omlaag is plus; Unreal heeft deze as al omgedraaid
		if (Stick.Size() > 0.2) Draai += Stick * DeltaSeconds * 1.8;
		Eigen.Hoek -= Draai.X;
		Eigen.Hoogte = FMath::Clamp(Eigen.Hoogte + Draai.Y, -0.03, 1.2);
		const double Wiel = Speler->WasInputKeyJustPressed(EKeys::MouseScrollUp) ? 0.9 : Speler->WasInputKeyJustPressed(EKeys::MouseScrollDown) ? 1.11 : 1.0;
		Eigen.Afstand = FMath::Clamp(Eigen.Afstand * Wiel, 1.6, 16.0);
	}
	const double Deel = bMeteen ? 1.0 : 1.0 - FMath::Exp(-DeltaSeconds * (Eigen.bSleept ? 9.0 : 3.0));
	Eigen.NuPunt = FMath::Lerp(Eigen.NuPunt, Blik.Punt, Deel);
	Eigen.NuHoek = FMath::Lerp(Eigen.NuHoek, Eigen.Hoek, Deel);
	Eigen.NuHoogte = FMath::Lerp(Eigen.NuHoogte, Eigen.Hoogte, Deel);
	Eigen.NuAfstand = FMath::Lerp(Eigen.NuAfstand, Eigen.Afstand, Deel);

	// alleen de koers van de boot telt mee: helling en deining blijven zo te zien
	const vletspel::Houding B = Spel->boot();
	const double Lang = FMath::Max(0.01, FMath::Sqrt(B.x.x * B.x.x + B.x.z * B.x.z)), Cx = B.x.x / Lang, Cz = B.x.z / Lang;
	const auto Buiten = [&](double Voor, double Op, double Opzij) { return Punt{ B.plek.x + Cx * Voor - Cz * Opzij, B.plek.y + Op, B.plek.z + Cz * Voor + Cx * Opzij }; };
	const FVector P = Eigen.NuPunt;
	const double C = FMath::Cos(Eigen.NuHoogte) * Eigen.NuAfstand;
	const Punt Doel = Buiten(P.X, P.Y, P.Z);
	Punt Oog = Buiten(P.X + FMath::Cos(Eigen.NuHoek) * C, P.Y + FMath::Sin(Eigen.NuHoogte) * Eigen.NuAfstand, P.Z + FMath::Sin(Eigen.NuHoek) * C);
	Oog.y = FMath::Max(Oog.y, Spel->waterhoogte(Oog.x, Oog.z) + 0.45);
	if (Camera->FieldOfView != KIJKHOEK) Camera->SetFieldOfView(KIJKHOEK);      // hier niet die van de speler: de afstanden zijn hierop gekozen
	const FQuat Opzij(FVector::UpVector, -0.24);      // naast de kolom, zoals bij het startmenu
	Camera->SetWorldLocationAndRotation(Plek(Oog), Opzij * FRotationMatrix::MakeFromXZ(Plek(Doel) - Plek(Oog), FVector::UpVector).ToQuat());
	return true;
}

/// -vletfoto: een eigen vlet met naam, nummer en kleur, van dichtbij en van ver, en je zeiler in andere kleren.
void AVletPawn::EigenFotos(float DeltaSeconds)
{
	const double Toen = ProefWacht;
	ProefWacht += DeltaSeconds;
	const auto Nu = [&](double Tijd) { return Toen < Tijd && ProefWacht >= Tijd; };
	WalIn = vletspel::Invoer();
	WalIn.automaat = true;
	WalIn.koers_doel = PlekKoers();
	const auto Klik = [&](const char* Tekst)      // op de knop met deze tekst
	{
		vletspel::SchermInvoer Tik;
		for (const vletspel::MeterDing& M : LesLijst) if (M.tekst == Tekst) { Tik.klik = true; Tik.x = M.punten[0] + 4.0; Tik.y = M.punten[1] + 10.0; }
		if (!Tik.klik) UE_LOG(LogVlet, Warning, TEXT("Knop '%s' staat er niet"), UTF8_TO_TCHAR(Tekst));
		LesLijst = Spel->scherm(1920.0, 0.0, Tik, false, 1.0, 0.0);
	};
	const auto Typ = [&](const char* Tekst, int Wis)
	{
		vletspel::SchermInvoer Tik;
		Tik.getypt = Tekst;
		Tik.wis = Wis;
		Tik.ok = true;
		LesLijst = Spel->scherm(1920.0, 0.0, Tik, false, 1.0, 0.0);
	};
	if (Nu(25.0)) Spel->open_mijn_vlet();
	if (Nu(29.0)) Foto(TEXT("vlet_1_ontvangst"));
	if (Nu(30.0)) { Klik("Bijvoorbeeld Zilvermeeuw"); Typ("Zilvermeeuw", 0); Typ("2087", 4); }
	if (Nu(33.0)) Foto(TEXT("vlet_2_nummer"));
	if (Nu(34.0)) Klik("Neem je vlet in ontvangst");
	if (Nu(37.0)) Foto(TEXT("vlet_3_paspoort"));
	if (Nu(38.0)) { Klik("Naam, nummer en beslag"); Klik("Zilvermeeuw"); }
	if (Nu(42.0)) Foto(TEXT("vlet_4_naam"));
	if (Nu(43.0)) { Typ("", 0); Klik("Annuleren"); Klik("Terug"); Spel->open_zeiler(); }
	if (Nu(47.0)) Foto(TEXT("zeiler_1_begin"));
	if (Nu(48.0)) { Klik("Kleding"); Klik("Willekeurig"); }
	if (Nu(51.0)) Foto(TEXT("zeiler_2_anders"));
	if (Nu(52.0)) { Klik("Willekeurig"); Klik("Willekeurig"); }
	if (Nu(55.0)) Foto(TEXT("zeiler_3_weer_anders"));
	if (Nu(56.0)) Klik("Klaar");
	if (Nu(60.0)) Foto(TEXT("vlet_5_menu"));
	if (Nu(62.0)) Stoppen();
}
