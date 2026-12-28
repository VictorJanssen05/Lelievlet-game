// Het startmenu: een kolom met grote knoppen links, het spel blijft ernaast in beeld. Wat er te kiezen is, staat in VletKeuzes.cpp.
#pragma once

#include "Brushes/SlateColorBrush.h"
#include "Brushes/SlateRoundedBoxBrush.h"
#include "CoreMinimal.h"
#include "Styling/SlateTypes.h"
#include "Widgets/DeclarativeSyntaxSupport.h"
#include "Widgets/SCompoundWidget.h"

class AVletPawn;

class SVletMenu : public SCompoundWidget
{
public:
	SLATE_BEGIN_ARGS(SVletMenu) {}
	SLATE_END_ARGS()

	SVletMenu();
	void Construct(const FArguments& InArgs, AVletPawn* InVlet);
	virtual bool SupportsKeyboardFocus() const override { return true; }
	virtual FReply OnKeyDown(const FGeometry& Vlak, const FKeyEvent& Toets) override;
	virtual FReply OnMouseButtonDown(const FGeometry& Vlak, const FPointerEvent& Muis) override;

private:
	TSharedRef<SWidget> MaakKeuze(int32 Nr);
	TSharedRef<SWidget> MaakPijl(int32 Nr, int32 Stap);
	TSharedRef<SWidget> MaakGroot();
	TSharedRef<SWidget> MaakKlein(int32 Nr, const TCHAR* Plaatje, const TCHAR* Naam, bool bHalf = false);
	TSharedRef<SWidget> MaakPlaatje(const TCHAR* Naam, float Maat);
	void Druk();                       // op de gekozen regel
	void Kies(int32 Nr, int32 Stap);
	FString Stand(int32 Nr) const;
	void Verder(int32 Stap);
	void Opzij(int32 Stap);

	TWeakObjectPtr<AVletPawn> Vlet;
	int32 Gekozen = 0;                 // eerst de keuzes van boven naar beneden, dan uitvaren, samen zeilen, zeillessen, parkoersen, mijn vlet, jouw zeiler, instellingen en stoppen
	int32 Aantal = 0;                  // keuzes
	FSlateColorBrush Achtergrond;
	FSlateRoundedBoxBrush Knop, KnopGekozen, Rood, RoodGekozen;
	FButtonStyle Kaal;
	TArray<TSharedPtr<FSlateBrush>> Plaatjes;
};
