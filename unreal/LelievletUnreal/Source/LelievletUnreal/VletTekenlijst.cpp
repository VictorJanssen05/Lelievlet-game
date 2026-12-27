// Lijnen, vlakken, vakjes, plaatjes en teksten uit de zeilkern met Slate tekenen.
#include "VletTekenlijst.h"

#include "Brushes/SlateRoundedBoxBrush.h"
#include "Engine/Texture2D.h"
#include "Fonts/FontMeasure.h"
#include "Framework/Application/SlateApplication.h"
#include "Rendering/DrawElements.h"
#include "Rendering/SlateRenderer.h"
#include "Styling/CoreStyle.h"
#include "Styling/SlateBrush.h"
#include "VletLetter.h"
#include "VletPawn.h"

namespace
{
	FColor LijstKleur(uint32 K) { return FColor(K >> 24, (K >> 16) & 255, (K >> 8) & 255, K & 255); }
}

int32 TekenLijst(const std::vector<vletspel::MeterDing>& Lijst, const TWeakObjectPtr<AVletPawn>& Vlet, float S, const FGeometry& Vlak, FSlateWindowElementList& Uit, int32 Laag)
{
	if (!Vlet.IsValid()) return Laag;
	const FSlateRenderTransform& Naar = Vlak.GetAccumulatedRenderTransform();
	const FSlateResourceHandle Egaal = FSlateApplication::Get().GetRenderer()->GetResourceHandle(*FCoreStyle::Get().GetBrush("GenericWhiteBox"));
	const TSharedRef<FSlateFontMeasure> Meet = FSlateApplication::Get().GetRenderer()->GetFontMeasureService();
	for (const vletspel::MeterDing& D : Lijst)
	{
		Laag++;
		const FColor Kleur = LijstKleur(D.kleur);
		const FLinearColor Tint = FLinearColor::FromSRGBColor(Kleur);
		const std::vector<float>& P = D.punten;
		if (D.soort == vletspel::MeterDing::LIJN)
		{
			TArray<FVector2f> Punten;
			for (size_t I = 0; I + 1 < P.size(); I += 2) Punten.Add(FVector2f(P[I], P[I + 1]) * S);
			FSlateDrawElement::MakeLines(Uit, Laag, Vlak.ToPaintGeometry(), MoveTemp(Punten), ESlateDrawEffect::None, Tint, true, D.maat * S);
		}
		else if (D.soort == vletspel::MeterDing::VLAK || D.soort == vletspel::MeterDing::STROOK)
		{
			TArray<FSlateVertex> Hoeken;
			TArray<SlateIndex> Volgorde;
			for (size_t I = 0; I + 1 < P.size(); I += 2)
			{
				Hoeken.Add(FSlateVertex::Make<ESlateVertexRounding::Disabled>(Naar, FVector2f(P[I], P[I + 1]) * S, FVector2f(0.5f, 0.5f), Kleur));
				const int32 N = Hoeken.Num() - 1;
				const int32 Begin = D.soort == vletspel::MeterDing::STROOK ? N - 2 : 0;      // een strook gaat verder waar hij was, een waaier begint steeds bij het eerste punt
				if (N >= 2) Volgorde.Append({ static_cast<SlateIndex>(Begin), static_cast<SlateIndex>(N - 1), static_cast<SlateIndex>(N) });
			}
			FSlateDrawElement::MakeCustomVerts(Uit, Laag, Egaal, Hoeken, Volgorde, nullptr, 0, 0);
		}
		else if (D.soort == vletspel::MeterDing::VAKKEN)
		{
			TArray<FSlateVertex> Hoeken;
			TArray<SlateIndex> Volgorde;
			Hoeken.Reserve(static_cast<int32>(D.kleuren.size()) * 4);
			Volgorde.Reserve(static_cast<int32>(D.kleuren.size()) * 6);
			for (size_t V = 0; V < D.kleuren.size(); V++)
			{
				const float* R = &P[V * 4];
				const FColor VakKleur = LijstKleur(D.kleuren[V]);
				const SlateIndex Eerste = static_cast<SlateIndex>(Hoeken.Num());
				for (const FVector2f& Hoek : { FVector2f(R[0], R[1]), FVector2f(R[2], R[1]), FVector2f(R[2], R[3]), FVector2f(R[0], R[3]) })
					Hoeken.Add(FSlateVertex::Make<ESlateVertexRounding::Disabled>(Naar, Hoek * S, FVector2f(0.5f, 0.5f), VakKleur));
				for (const int32 H : { 0, 1, 2, 0, 2, 3 }) Volgorde.Add(Eerste + static_cast<SlateIndex>(H));
			}
			if (Hoeken.Num() > 0) FSlateDrawElement::MakeCustomVerts(Uit, Laag, Egaal, Hoeken, Volgorde, nullptr, 0, 0);
		}
		else if (D.soort == vletspel::MeterDing::VAK)
		{
			const FSlateRoundedBoxBrush Vak(FSlateColor(FLinearColor::White), D.maat * S, FSlateColor(FLinearColor::Transparent), 0.0f);
			FSlateDrawElement::MakeBox(Uit, Laag, Vlak.ToPaintGeometry(FVector2f(P[2], P[3]) * S, FSlateLayoutTransform(FVector2f(P[0], P[1]) * S)), &Vak, ESlateDrawEffect::None, Tint);
		}
		else if (D.soort == vletspel::MeterDing::PLAATJE)
		{
			UTexture2D* Plaatje = Vlet->MenuPlaatje(UTF8_TO_TCHAR(D.tekst.c_str()));
			if (!Plaatje) continue;
			FSlateBrush Vorm;
			Vorm.SetResourceObject(Plaatje);
			Vorm.ImageSize = FVector2D(P[2], P[3]);
			FSlateDrawElement::MakeBox(Uit, Laag, Vlak.ToPaintGeometry(FVector2f(P[2], P[3]) * S, FSlateLayoutTransform(FVector2f(P[0], P[1]) * S)), &Vorm, ESlateDrawEffect::None, FLinearColor::White);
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
