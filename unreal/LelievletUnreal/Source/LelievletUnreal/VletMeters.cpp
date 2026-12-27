// Lijnen, vlakken, vakjes en teksten uit meterbeeld.cpp met Slate tekenen.
#include "VletMeters.h"

#include "Brushes/SlateRoundedBoxBrush.h"
#include "Fonts/FontMeasure.h"
#include "Framework/Application/SlateApplication.h"
#include "Rendering/DrawElements.h"
#include "Rendering/SlateRenderer.h"
#include "Styling/CoreStyle.h"
#include "VletLetter.h"
#include "VletPawn.h"
#include "meterbeeld.h"

namespace
{
	FColor Verf(uint32 K) { return FColor(K >> 24, (K >> 16) & 255, (K >> 8) & 255, K & 255); }
}

void SVletMeters::Construct(const FArguments& InArgs, const AVletPawn* InVlet)
{
	Vlet = InVlet;
	Wit = *FCoreStyle::Get().GetBrush("GenericWhiteBox");
	SetCanTick(false);
	SetVisibility(EVisibility::HitTestInvisible);
	ForceVolatile(true);               // elk beeld opnieuw
}

int32 SVletMeters::OnPaint(const FPaintArgs& Args, const FGeometry& Vlak, const FSlateRect& Uitsnede, FSlateWindowElementList& Uit, int32 Laag, const FWidgetStyle& Stijl, bool bAan) const
{
	const vletspel::Meters* M = Vlet.IsValid() ? Vlet->Meters() : nullptr;
	const auto Groottes = Vlak.GetLocalSize();
	const FVector2f Maat(static_cast<float>(Groottes.X), static_cast<float>(Groottes.Y));
	if (!M || Vlet->MenuOpen() || Maat.Y < 1.0f) return Laag;
	const float S = Maat.Y / 1080.0f;
	vletspel::MeterVraag Vraag;
	Vraag.breed = Maat.X / S;
	Vraag.uitleg = Vlet->ToonHulp();
	Vraag.controller = Vlet->MetController();
	Vraag.bericht = TCHAR_TO_UTF8(*Vlet->Bericht());
	Vraag.fps = FMath::RoundToInt32(Vlet->BeeldenPerSeconde());

	const FSlateRenderTransform& Naar = Vlak.GetAccumulatedRenderTransform();
	const FSlateResourceHandle Egaal = FSlateApplication::Get().GetRenderer()->GetResourceHandle(Wit);
	const TSharedRef<FSlateFontMeasure> Meet = FSlateApplication::Get().GetRenderer()->GetFontMeasureService();
	for (const vletspel::MeterDing& D : vletspel::meterbeeld(*M, Vraag))
	{
		Laag++;
		const FColor Kleur = Verf(D.kleur);
		const FLinearColor Tint = FLinearColor::FromSRGBColor(Kleur);
		const std::vector<float>& P = D.punten;
		if (D.soort == vletspel::MeterDing::LIJN)
		{
			TArray<FVector2f> Punten;
			for (size_t I = 0; I + 1 < P.size(); I += 2) Punten.Add(FVector2f(P[I], P[I + 1]) * S);
			FSlateDrawElement::MakeLines(Uit, Laag, Vlak.ToPaintGeometry(), MoveTemp(Punten), ESlateDrawEffect::None, Tint, true, D.maat * S);
		}
		else if (D.soort == vletspel::MeterDing::VLAK)
		{
			TArray<FSlateVertex> Hoeken;
			TArray<SlateIndex> Volgorde;
			for (size_t I = 0; I + 1 < P.size(); I += 2)
			{
				Hoeken.Add(FSlateVertex::Make<ESlateVertexRounding::Disabled>(Naar, FVector2f(P[I], P[I + 1]) * S, FVector2f(0.5f, 0.5f), Kleur));
				const int32 N = Hoeken.Num() - 1;
				if (N >= 2) Volgorde.Append({ static_cast<SlateIndex>(0), static_cast<SlateIndex>(N - 1), static_cast<SlateIndex>(N) });
			}
			FSlateDrawElement::MakeCustomVerts(Uit, Laag, Egaal, Hoeken, Volgorde, nullptr, 0, 0);
		}
		else if (D.soort == vletspel::MeterDing::VAK)
		{
			const FSlateRoundedBoxBrush Vak(FSlateColor(FLinearColor::White), D.maat * S, FSlateColor(FLinearColor::Transparent), 0.0f);
			FSlateDrawElement::MakeBox(Uit, Laag, Vlak.ToPaintGeometry(FVector2f(P[2], P[3]) * S, FSlateLayoutTransform(FVector2f(P[0], P[1]) * S)), &Vak, ESlateDrawEffect::None, Tint);
		}
		else
		{
			const FSlateFontInfo Letter = VletLetter(true, D.maat * 0.75f * S);
			const FString Tekst = UTF8_TO_TCHAR(D.tekst.c_str());
			const auto Gemeten = Meet->Measure(Tekst, Letter);
			const FVector2f Groot(static_cast<float>(Gemeten.X), static_cast<float>(Gemeten.Y));
			const float X = P[0] * S - (D.uitlijnen < 0 ? 0.0f : D.uitlijnen > 0 ? Groot.X : Groot.X * 0.5f);
			FSlateDrawElement::MakeText(Uit, Laag, Vlak.ToPaintGeometry(Groot, FSlateLayoutTransform(FVector2f(X, P[1] * S))), Tekst, Letter, ESlateDrawEffect::None, Tint);
		}
	}
	return Laag;
}
