// De meters tijdens het varen. Wat er staat en waar, komt uit de zeilkern (meterbeeld.cpp); dit tekent de lijst.
#pragma once

#include "CoreMinimal.h"
#include "Styling/SlateBrush.h"
#include "Widgets/DeclarativeSyntaxSupport.h"
#include "Widgets/SLeafWidget.h"

class AVletPawn;

class SVletMeters : public SLeafWidget
{
public:
	SLATE_BEGIN_ARGS(SVletMeters) {}
	SLATE_END_ARGS()

	void Construct(const FArguments& InArgs, const AVletPawn* InVlet);
	virtual int32 OnPaint(const FPaintArgs& Args, const FGeometry& Vlak, const FSlateRect& Uitsnede, FSlateWindowElementList& Uit, int32 Laag, const FWidgetStyle& Stijl, bool bAan) const override;
	virtual FVector2D ComputeDesiredSize(float Schaal) const override { return FVector2D::ZeroVector; }

private:
	TWeakObjectPtr<const AVletPawn> Vlet;
	FSlateBrush Wit;                   // egaal, voor de vlakken
};
