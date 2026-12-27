// De meters tijdens het varen. Wat er staat en waar, komt uit de zeilkern (meterbeeld.cpp); dit tekent de lijst.
#pragma once

#include "CoreMinimal.h"
#include "Widgets/DeclarativeSyntaxSupport.h"
#include "Widgets/SLeafWidget.h"

class AVletPawn;

class SVletMeters : public SLeafWidget
{
public:
	SLATE_BEGIN_ARGS(SVletMeters) {}
	SLATE_END_ARGS()

	void Construct(const FArguments& InArgs, AVletPawn* InVlet);
	virtual int32 OnPaint(const FPaintArgs& Args, const FGeometry& Vlak, const FSlateRect& Uitsnede, FSlateWindowElementList& Uit, int32 Laag, const FWidgetStyle& Stijl, bool bAan) const override;
	// terwijl je een naam typt krijgt dit vlak de toetsen (VletSamen.cpp)
	virtual bool SupportsKeyboardFocus() const override;
	virtual FReply OnKeyChar(const FGeometry& Vlak, const FCharacterEvent& Letter) override;
	virtual FReply OnKeyDown(const FGeometry& Vlak, const FKeyEvent& Toets) override;
	virtual FVector2D ComputeDesiredSize(float Schaal) const override { return FVector2D::ZeroVector; }

private:
	TWeakObjectPtr<AVletPawn> Vlet;
};
