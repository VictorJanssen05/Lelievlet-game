// Hoe het startmenu eruitziet en hoe je het bedient: muis, toetsenbord en controller.
#include "VletMenu.h"

#include "Engine/Texture2D.h"
#include "InputCoreTypes.h"
#include "Styling/CoreStyle.h"
#include "VletLetter.h"
#include "VletPawn.h"
#include "Widgets/Images/SImage.h"
#include "Widgets/Input/SButton.h"
#include "Widgets/Layout/SBorder.h"
#include "Widgets/Layout/SBox.h"
#include "Widgets/Layout/SScaleBox.h"
#include "Widgets/Layout/SSpacer.h"
#include "Widgets/SBoxPanel.h"
#include "Widgets/SOverlay.h"
#include "Widgets/Text/STextBlock.h"

namespace
{
	// dezelfde kleuren als scripts/ui/menu_stijl.gd
	FLinearColor Verf(const TCHAR* Hex, float Dekking = 1.0f)
	{
		FLinearColor K = FLinearColor::FromSRGBColor(FColor::FromHex(Hex));
		K.A = Dekking;
		return K;
	}
	const TCHAR* const WIT = TEXT("FFF8EC");
	const TCHAR* const DIM = TEXT("A9C0CF");
	const TCHAR* const GEEL = TEXT("FFC24D");
	constexpr int32 PAREN = 4, REGELS = 8;                 // zoveel knoppen onder de keuzes; vanaf PAREN staan ze met zijn tweeën naast elkaar
	constexpr float BREED = 614.0f, HOOG = 1080.0f;      // 32% van een scherm van 1920 x 1080; schaalt mee met de hoogte
}

SVletMenu::SVletMenu()
	: Achtergrond(Verf(TEXT("0C1C29"), 0.88f))
	, Knop(FSlateColor(Verf(TEXT("17364A"))), 18.0f, FSlateColor(Verf(TEXT("17364A"))), 4.0f)
	, KnopGekozen(FSlateColor(Verf(TEXT("20485F"))), 18.0f, FSlateColor(Verf(GEEL)), 4.0f)
	, Rood(FSlateColor(Verf(TEXT("C93D2E"))), 18.0f, FSlateColor(Verf(TEXT("C93D2E"))), 4.0f)
	, RoodGekozen(FSlateColor(Verf(TEXT("DB4A39"))), 18.0f, FSlateColor(Verf(GEEL)), 4.0f)
{
	Kaal = FCoreStyle::Get().GetWidgetStyle<FButtonStyle>("NoBorder");
}

TSharedRef<SWidget> SVletMenu::MaakPlaatje(const TCHAR* Naam, float Maat)
{
	const TSharedPtr<FSlateBrush> Vorm = MakeShared<FSlateBrush>();
	Vorm->SetResourceObject(Vlet->MenuPlaatje(Naam));
	Vorm->ImageSize = FVector2D(Maat, Maat);
	Vorm->DrawAs = Vorm->GetResourceObject() ? ESlateBrushDrawType::Image : ESlateBrushDrawType::NoDrawType;
	Plaatjes.Add(Vorm);
	return SNew(SBox).WidthOverride(Maat).HeightOverride(Maat)[SNew(SImage).Image(Vorm.Get())];
}

void SVletMenu::Construct(const FArguments& InArgs, AVletPawn* InVlet)
{
	Vlet = InVlet;
	Aantal = Vlet->Keuzes().Num();
	Gekozen = Aantal;
	const TSharedRef<SVerticalBox> Kolom = SNew(SVerticalBox);
	Kolom->AddSlot().AutoHeight().Padding(8.0f, 0.0f, 0.0f, 12.0f)
	[
		SNew(STextBlock).Text(FText::FromString(TEXT("Lelievlet"))).Font(VletLetter(true, 52.0f)).ColorAndOpacity(Verf(WIT))
	];
	for (int32 I = 0; I < Aantal; I++) Kolom->AddSlot().AutoHeight().Padding(0.0f, 0.0f, 0.0f, 10.0f)[MaakKeuze(I)];
	Kolom->AddSlot().FillHeight(1.0f)[SNew(SSpacer)];
	Kolom->AddSlot().AutoHeight().Padding(0.0f, 0.0f, 0.0f, 12.0f)[MaakGroot()];
	Kolom->AddSlot().AutoHeight().Padding(0.0f, 0.0f, 0.0f, 12.0f)[MaakKlein(Aantal + 1, TEXT("boten"), TEXT("Samen zeilen"))];
	Kolom->AddSlot().AutoHeight().Padding(0.0f, 0.0f, 0.0f, 12.0f)[MaakKlein(Aantal + 2, TEXT("roer"), TEXT("Zeillessen"))];
	Kolom->AddSlot().AutoHeight().Padding(0.0f, 0.0f, 0.0f, 12.0f)[MaakKlein(Aantal + 3, TEXT("beker"), TEXT("Parkoersen"))];
	const auto Paar = [this](int32 Nr, const TCHAR* Links, const TCHAR* LinksNaam, const TCHAR* Rechts, const TCHAR* RechtsNaam)
	{
		return SNew(SHorizontalBox)
			+ SHorizontalBox::Slot().FillWidth(1.0f).Padding(0.0f, 0.0f, 6.0f, 0.0f)[MaakKlein(Nr, Links, LinksNaam, true)]
			+ SHorizontalBox::Slot().FillWidth(1.0f).Padding(6.0f, 0.0f, 0.0f, 0.0f)[MaakKlein(Nr + 1, Rechts, RechtsNaam, true)];
	};
	Kolom->AddSlot().AutoHeight().Padding(0.0f, 0.0f, 0.0f, 12.0f)[Paar(Aantal + PAREN, TEXT("zeilboot"), TEXT("Mijn Vlet"), TEXT("zeiler"), TEXT("Jouw zeiler"))];
	Kolom->AddSlot().AutoHeight()[Paar(Aantal + PAREN + 2, TEXT("kompas"), TEXT("Instellingen"), TEXT("stoppen"), TEXT("Stoppen"))];

	ChildSlot
	[
		SNew(SScaleBox).Stretch(EStretch::ScaleToFitY).HAlign(HAlign_Left).VAlign(VAlign_Fill)
		[
			SNew(SBox).WidthOverride(BREED).HeightOverride(HOOG)
			[
				SNew(SBorder).BorderImage(&Achtergrond).Padding(FMargin(36.0f, 34.0f))[Kolom]
			]
		]
	];
}

TSharedRef<SWidget> SVletMenu::MaakPijl(int32 Nr, int32 Stap)
{
	return SNew(SButton).ButtonStyle(&Kaal).ContentPadding(FMargin(14.0f, 4.0f)).IsFocusable(false).VAlign(VAlign_Center)
		.OnClicked_Lambda([this, Nr, Stap]() { Gekozen = Nr; Kies(Nr, Stap); return FReply::Handled(); })
		[
			SNew(STextBlock).Text(FText::FromString(Stap < 0 ? TEXT("\u2039") : TEXT("\u203A"))).Font(VletLetter(true, 44.0f)).ColorAndOpacity(Verf(GEEL))
		];
}

TSharedRef<SWidget> SVletMenu::MaakKeuze(int32 Nr)
{
	const FVletKeuze& Keuze = Vlet->Keuzes()[Nr];
	return SNew(SBox).HeightOverride(80.0f)
	[
		SNew(SBorder).Padding(FMargin(20.0f, 0.0f, 6.0f, 0.0f)).VAlign(VAlign_Center)
			.BorderImage_Lambda([this, Nr]() -> const FSlateBrush* { return Gekozen == Nr ? &KnopGekozen : &Knop; })
		[
			SNew(SHorizontalBox)
			+ SHorizontalBox::Slot().FillWidth(1.0f).VAlign(VAlign_Center)
			[
				SNew(SButton).ButtonStyle(&Kaal).ContentPadding(FMargin(0.0f)).IsFocusable(false)
					.OnHovered_Lambda([this, Nr]() { Gekozen = Nr; })
					.OnClicked_Lambda([this, Nr]() { Gekozen = Nr; Kies(Nr, 1); return FReply::Handled(); })
				[
					SNew(SHorizontalBox)
					+ SHorizontalBox::Slot().AutoWidth().VAlign(VAlign_Center).Padding(0.0f, 0.0f, 22.0f, 0.0f)[MaakPlaatje(Keuze.Plaatje, 56.0f)]
					+ SHorizontalBox::Slot().FillWidth(1.0f).VAlign(VAlign_Center)
					[
						SNew(SVerticalBox)
						+ SVerticalBox::Slot().AutoHeight()
						[
							SNew(STextBlock).Text(FText::FromString(Keuze.Naam)).Font(VletLetter(false, 17.0f)).ColorAndOpacity(Verf(DIM))
						]
						+ SVerticalBox::Slot().AutoHeight()
						[
							SNew(STextBlock).Font(VletLetter(true, 27.0f)).ColorAndOpacity(Verf(WIT))
								.Text_Lambda([this, Nr]() { return FText::FromString(Vlet.IsValid() ? Vlet->Keuzes()[Nr].Standen[Vlet->KeuzeStand(Nr)] : TEXT("")); })
						]
					]
				]
			]
			+ SHorizontalBox::Slot().AutoWidth().VAlign(VAlign_Center)[MaakPijl(Nr, -1)]
			+ SHorizontalBox::Slot().AutoWidth().VAlign(VAlign_Center)[MaakPijl(Nr, 1)]
		]
	];
}

TSharedRef<SWidget> SVletMenu::MaakGroot()
{
	return SNew(SBox).HeightOverride(100.0f)
	[
		SNew(SBorder).Padding(0.0f).BorderImage_Lambda([this]() -> const FSlateBrush* { return Gekozen == Aantal ? &RoodGekozen : &Rood; })
		[
			SNew(SButton).ButtonStyle(&Kaal).ContentPadding(FMargin(26.0f, 0.0f)).IsFocusable(false).VAlign(VAlign_Center)
				.OnHovered_Lambda([this]() { Gekozen = Aantal; })
				.OnClicked_Lambda([this]() { Gekozen = Aantal; Druk(); return FReply::Handled(); })
			[
				SNew(SHorizontalBox)
				+ SHorizontalBox::Slot().AutoWidth().VAlign(VAlign_Center).Padding(0.0f, 0.0f, 22.0f, 0.0f)[MaakPlaatje(TEXT("verder"), 54.0f)]
				+ SHorizontalBox::Slot().FillWidth(1.0f).VAlign(VAlign_Center)
				[
					SNew(STextBlock).Font(VletLetter(true, 36.0f)).ColorAndOpacity(Verf(WIT))
						.Text_Lambda([this]() { return FText::FromString(Vlet.IsValid() && Vlet->PlekElders() ? TEXT("Even laden") : Vlet.IsValid() && Vlet->Onderweg() ? TEXT("Verder varen") : TEXT("Uitvaren")); })
				]
			]
		]
	];
}

TSharedRef<SWidget> SVletMenu::MaakKlein(int32 Nr, const TCHAR* Plaatje, const TCHAR* Naam, bool bHalf)
{
	return SNew(SBox).HeightOverride(56.0f)
	[
		SNew(SBorder).Padding(0.0f).BorderImage_Lambda([this, Nr]() -> const FSlateBrush* { return Gekozen == Nr ? &KnopGekozen : &Knop; })
		[
			SNew(SButton).ButtonStyle(&Kaal).ContentPadding(FMargin(bHalf ? 8.0f : 26.0f, 0.0f)).IsFocusable(false).VAlign(VAlign_Center)
				.OnHovered_Lambda([this, Nr]() { Gekozen = Nr; })
				.OnClicked_Lambda([this, Nr]() { Gekozen = Nr; Druk(); return FReply::Handled(); })
			[
				SNew(SHorizontalBox)
				+ SHorizontalBox::Slot().AutoWidth().VAlign(VAlign_Center).Padding(8.0f, 0.0f, bHalf ? 14.0f : 30.0f, 0.0f)[MaakPlaatje(Plaatje, 38.0f)]
				+ SHorizontalBox::Slot().FillWidth(1.0f).VAlign(VAlign_Center)
				[
					SNew(STextBlock).Text(FText::FromString(Naam)).Font(VletLetter(true, bHalf ? 21.0f : 24.0f)).ColorAndOpacity(Verf(WIT))
				]
				+ SHorizontalBox::Slot().AutoWidth().VAlign(VAlign_Center).Padding(8.0f, 0.0f, 20.0f, 0.0f)
				[
					SNew(STextBlock).Font(VletLetter(false, 19.0f)).Visibility(bHalf ? EVisibility::Collapsed : EVisibility::HitTestInvisible)
						.Text_Lambda([this, Nr]() { return FText::FromString(Stand(Nr)); })
						.ColorAndOpacity_Lambda([this, Nr]() { return FSlateColor(Verf(Stand(Nr) == TEXT("Begin hier") ? GEEL : DIM)); })
				]
			]
		]
	];
}

/// Hoe ver je bent met de lessen en de parkoersen; bij de andere knoppen niets.
FString SVletMenu::Stand(int32 Nr) const
{
	return Vlet.IsValid() && (Nr == Aantal + 2 || Nr == Aantal + 3) ? Vlet->MenuStand(Nr == Aantal + 3) : FString();
}

void SVletMenu::Kies(int32 Nr, int32 Stap)
{
	if (Vlet.IsValid()) Vlet->Kies(Nr, Stap);
}

/// Een regel omhoog (-1) of omlaag (1). Binnen een paar blijf je aan dezelfde kant.
void SVletMenu::Verder(int32 Stap)
{
	const int32 Eerste = Aantal + PAREN, Alle = Aantal + REGELS;
	const bool bPaar = Gekozen >= Eerste;
	int32 Nr = Gekozen + (bPaar ? Stap * 2 : Stap);
	if (bPaar && Nr < Eerste) Nr = Eerste - 1;
	Gekozen = Nr < 0 ? Alle - 2 : Nr >= Alle ? 0 : Nr;
}

void SVletMenu::Opzij(int32 Stap)
{
	if (Gekozen < Aantal) Kies(Gekozen, Stap);
	else if (Gekozen >= Aantal + PAREN) Gekozen = Aantal + PAREN + ((Gekozen - Aantal - PAREN) ^ 1);
}

void SVletMenu::Druk()
{
	if (!Vlet.IsValid()) return;
	if (Gekozen < Aantal) Vlet->Kies(Gekozen, 1);
	else if (Gekozen == Aantal) Vlet->SluitMenu();
	else if (Gekozen == Aantal + 1) Vlet->OpenSamen();
	else if (Gekozen == Aantal + 2) Vlet->OpenLessen();
	else if (Gekozen == Aantal + 3) Vlet->OpenParkoersen();
	else if (Gekozen == Aantal + PAREN) Vlet->OpenMijnVlet();
	else if (Gekozen == Aantal + PAREN + 1) Vlet->OpenZeiler();
	else if (Gekozen == Aantal + PAREN + 2) Vlet->OpenInstellingen();
	else Vlet->Stoppen();
}

FReply SVletMenu::OnMouseButtonDown(const FGeometry& Vlak, const FPointerEvent& Muis)
{
	return FReply::Handled().SetUserFocus(SharedThis(this));      // naast de knoppen klikken mag de toetsen niet uitzetten
}

FReply SVletMenu::OnKeyDown(const FGeometry& Vlak, const FKeyEvent& Toets)
{
	const FKey K = Toets.GetKey();
	const auto Is = [&](std::initializer_list<FKey> Lijst) { for (const FKey& L : Lijst) if (K == L) return true; return false; };
	if (Is({ EKeys::Up, EKeys::W, EKeys::Gamepad_DPad_Up, EKeys::Gamepad_LeftStick_Up })) Verder(-1);
	else if (Is({ EKeys::Down, EKeys::S, EKeys::Gamepad_DPad_Down, EKeys::Gamepad_LeftStick_Down })) Verder(1);
	else if (Is({ EKeys::Left, EKeys::A, EKeys::Gamepad_DPad_Left, EKeys::Gamepad_LeftStick_Left })) Opzij(-1);
	else if (Is({ EKeys::Right, EKeys::D, EKeys::Gamepad_DPad_Right, EKeys::Gamepad_LeftStick_Right })) Opzij(1);
	else if (Toets.IsRepeat()) return FReply::Handled();
	else if (Is({ EKeys::Enter, EKeys::SpaceBar, EKeys::Gamepad_FaceButton_Bottom })) Druk();
	else if (Is({ EKeys::Escape, EKeys::Gamepad_FaceButton_Right, EKeys::Gamepad_Special_Right })) { if (Vlet.IsValid() && Vlet->Onderweg()) Vlet->SluitMenu(); }
	else return FReply::Unhandled();
	return FReply::Handled();
}
