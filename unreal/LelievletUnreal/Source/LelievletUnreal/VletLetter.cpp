// De letters van het spel, een keer ingelezen uit Bron/menu of Content/Data/menu.
#include "VletLetter.h"

#include "Fonts/CompositeFont.h"
#include "Styling/CoreStyle.h"
#include "VletPawn.h"

FSlateFontInfo VletLetter(bool bDik, float Maat)
{
	static TSharedPtr<const FCompositeFont> Vormen[2];
	TSharedPtr<const FCompositeFont>& Vorm = Vormen[bDik ? 1 : 0];
	if (!Vorm.IsValid())
	{
		const FString Pad = AVletPawn::GegevensPad(bDik ? TEXT("menu/fredoka-600.ttf") : TEXT("menu/fredoka-500.ttf"));
		if (Pad.IsEmpty()) return FCoreStyle::GetDefaultFontStyle("Bold", Maat);
		Vorm = MakeShared<FStandaloneCompositeFont>(NAME_None, Pad, EFontHinting::Default, EFontLoadingPolicy::LazyLoad);
	}
	return FSlateFontInfo(Vorm, Maat);
}
