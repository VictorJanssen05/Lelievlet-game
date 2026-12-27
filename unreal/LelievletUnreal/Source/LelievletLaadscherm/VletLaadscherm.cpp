// Het laadscherm: een film of een foto van het vaargebied met een balk eronder, zolang Unreal een level laadt (scripts/ui/laadscherm.gd).
// Tijdens het laden staat het spel stil. Slate tekent dit scherm dan op een eigen draad: gebruik er niets van het spel, alleen wat hier is klaargezet.
#include "VletLaadscherm.h"

#include "Brushes/SlateColorBrush.h"
#include "Brushes/SlateDynamicImageBrush.h"
#include "Framework/Application/SlateApplication.h"
#include "HAL/PlatformTime.h"
#include "ImageCore.h"
#include "ImageUtils.h"
#include "Misc/ConfigCacheIni.h"
#include "Misc/CoreDelegates.h"
#include "Misc/Paths.h"
#include "MoviePlayer.h"
#include "UObject/UObjectGlobals.h"
#include "VletGegevens.h"
#include "VletLetter.h"
#include "Widgets/Images/SImage.h"
#include "Widgets/Layout/SBox.h"
#include "Widgets/Layout/SScaleBox.h"
#include "Widgets/SBoxPanel.h"
#include "Widgets/SLeafWidget.h"
#include "Widgets/SOverlay.h"
#include "Widgets/Text/STextBlock.h"
#include "gebied.h"

namespace
{
	const TCHAR* const VAK = TEXT("Laadscherm");      // in GameUserSettings.ini staat hoe lang elk level de vorige keer duurde
	const TCHAR* const START = TEXT("Start");         // de naam daarin voor het opstarten van het programma, met het eerste level erbij
	constexpr double EERSTE_KEER = 25.0;              // s, als we dat nog niet weten
	constexpr double BIJNA = 0.95;                    // verder komt de balk niet voordat het echt klaar is
	const FLinearColor NACHT(FColor(12, 28, 41)), SPOOR(FColor(38, 62, 80)), ORANJE(FColor(255, 173, 92)), ZACHT(FColor(206, 221, 234));

	double Begonnen = 0.0, Verwacht = EERSTE_KEER;
	FString Level;
	TSharedPtr<FSlateDynamicImageBrush> Foto;

	/// 0 tot 1. Duurt het langer dan de vorige keer, dan kruipt de balk verder zonder ooit vol te raken.
	double HoeVer()
	{
		const double T = (FPlatformTime::Seconds() - Begonnen) / FMath::Max(1.0, Verwacht);
		return T < 0.8 ? T : BIJNA - (BIJNA - 0.8) * FMath::Exp(-(T - 0.8) / (BIJNA - 0.8));
	}

	/// De balk zelf.
	class SLaadBalk : public SLeafWidget
	{
	public:
		SLATE_BEGIN_ARGS(SLaadBalk) {}
		SLATE_END_ARGS()
		void Construct(const FArguments&) { SetCanTick(false); ForceVolatile(true); }
		virtual FVector2D ComputeDesiredSize(float) const override { return FVector2D(440.0, 10.0); }
		virtual int32 OnPaint(const FPaintArgs&, const FGeometry& Vlak, const FSlateRect&, FSlateWindowElementList& Uit, int32 Laag, const FWidgetStyle&, bool) const override
		{
			const FVector2f Maat(Vlak.GetLocalSize());
			FSlateDrawElement::MakeBox(Uit, Laag, Vlak.ToPaintGeometry(), &Wit, ESlateDrawEffect::None, SPOOR);
			FSlateDrawElement::MakeBox(Uit, Laag + 1, Vlak.ToPaintGeometry(FVector2f(Maat.X * static_cast<float>(HoeVer()), Maat.Y), FSlateLayoutTransform()), &Wit, ESlateDrawEffect::None, ORANJE);
			return Laag + 1;
		}

	private:
		FSlateColorBrush Wit{ FLinearColor::White };
	};

	/// Onderin wordt het beeld donker, dan blijft de tekst leesbaar op het water.
	class SVerloop : public SLeafWidget
	{
	public:
		SLATE_BEGIN_ARGS(SVerloop) {}
		SLATE_END_ARGS()
		void Construct(const FArguments&) { SetCanTick(false); }
		virtual FVector2D ComputeDesiredSize(float) const override { return FVector2D::ZeroVector; }
		virtual int32 OnPaint(const FPaintArgs&, const FGeometry& Vlak, const FSlateRect&, FSlateWindowElementList& Uit, int32 Laag, const FWidgetStyle&, bool) const override
		{
			const FVector2f Maat(Vlak.GetLocalSize());
			constexpr int32 STROKEN = 64;
			const float Hoog = Maat.Y * 0.45f / STROKEN;
			for (int32 I = 0; I < STROKEN; I++)
			{
				const FPaintGeometry Strook = Vlak.ToPaintGeometry(FVector2f(Maat.X, Hoog), FSlateLayoutTransform(FVector2f(0.0f, Maat.Y - Hoog * (STROKEN - I))));
				FSlateDrawElement::MakeBox(Uit, Laag, Strook, &Wit, ESlateDrawEffect::None, NACHT.CopyWithNewOpacity(0.85f * (I + 1) / STROKEN));
			}
			return Laag;
		}

	private:
		FSlateColorBrush Wit{ FLinearColor::White };
	};

	/// Een foto uit de map menu als plaatje dat Slate ook zonder het spel kan tekenen.
	TSharedPtr<FSlateDynamicImageBrush> LeesFoto(const FString& Naam)
	{
		const FString Pad = VletGegevensPad(TEXT("menu") / Naam);
		FImage Beeld;
		if (Pad.IsEmpty() || !FImageUtils::LoadImage(*Pad, Beeld)) return nullptr;
		Beeld.ChangeFormat(ERawImageFormat::BGRA8, EGammaSpace::sRGB);
		return FSlateDynamicImageBrush::CreateWithImageData(FName(*Pad), FVector2D(Beeld.SizeX, Beeld.SizeY), TArray<uint8>(Beeld.RawData));
	}

	/// Met een film speelt Unreal die zelf af, onder dit scherm.
	TSharedRef<SWidget> MaakScherm(const FString& Titel, bool bFilm)
	{
		const TSharedRef<SOverlay> Scherm = SNew(SOverlay);
		static const FSlateColorBrush Donker(NACHT);
		if (!bFilm) Scherm->AddSlot()[SNew(SImage).Image(&Donker)];
		if (!bFilm && Foto) Scherm->AddSlot()[SNew(SScaleBox).Stretch(EStretch::ScaleToFill).Clipping(EWidgetClipping::ClipToBounds)[SNew(SImage).Image(Foto.Get())]];
		Scherm->AddSlot()[SNew(SVerloop)];
		Scherm->AddSlot().HAlign(HAlign_Center).VAlign(VAlign_Bottom).Padding(0.0f, 0.0f, 0.0f, 70.0f)
		[
			SNew(SVerticalBox)
			+ SVerticalBox::Slot().AutoHeight().HAlign(HAlign_Center).Padding(0.0f, 0.0f, 0.0f, 18.0f)[SNew(STextBlock).Text(FText::FromString(Titel)).Font(VletLetter(true, 24.0f)).ColorAndOpacity(FLinearColor::White)]
			+ SVerticalBox::Slot().AutoHeight().HAlign(HAlign_Center).Padding(0.0f, 0.0f, 0.0f, 14.0f)[SNew(SLaadBalk)]
			+ SVerticalBox::Slot().AutoHeight().HAlign(HAlign_Center)
			[
				SNew(STextBlock).Font(VletLetter(false, 14.0f)).ColorAndOpacity(ZACHT)
				.Text_Lambda([]() { return FText::FromString(FString::Printf(TEXT("De boten worden klaargelegd   ·   %d%%"), FMath::FloorToInt32(100.0 * HoeVer()))); })
			]
		];
		return Scherm;
	}

	const vletspel::Gebied& Kaart()
	{
		for (const vletspel::Gebied& G : vletspel::GEBIEDEN) if (Level == UTF8_TO_TCHAR(G.level)) return G;
		return vletspel::GEBIEDEN[0];
	}

	/// Zet het scherm klaar voor dit level; Unreal toont het zodra het laden begint.
	void ZetKlaar(const FString& Pad)
	{
		if (!IsMoviePlayerEnabled() || !GetMoviePlayer() || !FSlateApplication::IsInitialized()) return;
		if (GetMoviePlayer()->IsMovieCurrentlyPlaying()) return;      // het eerste level: het scherm van het opstarten staat er nog en loopt door
		vletlaad::StopWacht();
		Level = FPaths::GetBaseFilename(Pad);
		Begonnen = FPlatformTime::Seconds();
		Verwacht = EERSTE_KEER;
		GConfig->GetDouble(VAK, *Level, Verwacht, GGameUserSettingsIni);
		const vletspel::Gebied& G = Kaart();
		const FString Film = UTF8_TO_TCHAR(G.laadfilm);
		const bool bFilm = !Film.IsEmpty() && FPaths::FileExists(FPaths::ProjectContentDir() / TEXT("Movies") / Film + TEXT(".mp4"));      // opnemen: VletLaadfilm.cpp
		Foto = LeesFoto(UTF8_TO_TCHAR(G.laadfoto));      // na een film staat de foto er tot het beeld af is
		FLoadingScreenAttributes Scherm;
		Scherm.bAutoCompleteWhenLoadingCompletes = true;
		Scherm.bMoviesAreSkippable = false;
		if (bFilm)
		{
			Scherm.MoviePaths.Add(Film);
			Scherm.PlaybackType = MT_Looped;
		}
		Scherm.WidgetLoadingScreen = MaakScherm(UTF8_TO_TCHAR(G.laadtitel), bFilm);
		GetMoviePlayer()->SetupLoadingScreen(Scherm);
	}

	void Geladen(UWorld*)
	{
		if (!vletlaad::Wacht()) vletlaad::Klaar();
	}

	FDelegateHandle Voor, Na;
}

TSharedRef<SWidget> vletlaad::MaakFotoScherm() { return MaakScherm(UTF8_TO_TCHAR(Kaart().laadtitel), false); }

/// Onthoud hoe lang het duurde: daar loopt de balk de volgende keer naar.
void vletlaad::Klaar()
{
	if (Level.IsEmpty()) return;
	GConfig->SetDouble(VAK, *Level, FPlatformTime::Seconds() - Begonnen, GGameUserSettingsIni);
	GConfig->Flush(false, GGameUserSettingsIni);
	Level.Reset();
}

void vletlaad::Begin()
{
	if (IsRunningCommandlet() || IsRunningDedicatedServer() || GIsEditor) return;
	Voor = FCoreUObjectDelegates::PreLoadMap.AddStatic(&ZetKlaar);
	Na = FCoreUObjectDelegates::PostLoadMapWithWorld.AddStatic(&Geladen);
	ZetKlaar(START);      // Unreal toont dit scherm meteen in het nieuwe venster
}

void vletlaad::Einde()
{
	FCoreUObjectDelegates::PreLoadMap.Remove(Voor);
	FCoreUObjectDelegates::PostLoadMapWithWorld.Remove(Na);
	StopWacht();
	Foto.Reset();
}
