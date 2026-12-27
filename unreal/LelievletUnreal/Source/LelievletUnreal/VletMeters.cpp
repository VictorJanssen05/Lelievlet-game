// De meters, en daaroverheen het scherm van de zeillessen. Het tekenen zelf staat in VletTekenlijst.cpp.
#include "VletMeters.h"

#include "VletPawn.h"
#include "VletTekenlijst.h"
#include "bedien_paneel.h"
#include "meterbeeld.h"

void SVletMeters::Construct(const FArguments& InArgs, AVletPawn* InVlet)
{
	Vlet = InVlet;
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
	if (Vlet->LesOpen() && Vlet->LesSchermOpen()) return TekenLijst(Vlet->LesBeeld(), Vlet, S, Vlak, Uit, Laag);
	vletspel::MeterVraag Vraag;
	Vraag.breed = Maat.X / S;
	Vraag.uitleg = Vlet->ToonHulp();
	Vraag.controller = Vlet->MetController();
	Vraag.pad_open = Vlet->PadBeeld().size() > 0;
	Vraag.bericht = TCHAR_TO_UTF8(*Vlet->Bericht());
	Vraag.fps = FMath::RoundToInt32(Vlet->BeeldenPerSeconde());

	Vraag.les = Vlet->LesOpen();
	Vraag.schuiven = Vlet->Bedienpaneel().aan();
	Laag = TekenLijst(Vlet->NamenBeeld(), Vlet, S, Vlak, Uit, Laag);
	Laag = TekenLijst(Vlet->UitlegBeeld(), Vlet, S, Vlak, Uit, Laag);
	if (!Vraag.pad_open) Laag = TekenLijst(Vlet->Kaartje(Vraag.breed), Vlet, S, Vlak, Uit, Laag);
	Laag = TekenLijst(vletspel::meterbeeld(*M, Vraag), Vlet, S, Vlak, Uit, Laag);
	Laag = TekenLijst(Vlet->Bedienpaneel().beeld(*M), Vlet, S, Vlak, Uit, Laag);
	Laag = TekenLijst(vletspel::meetpaneel(Vlet->Uitleg(), Vraag.breed), Vlet, S, Vlak, Uit, Laag);
	if (Vlet->LesOpen()) Laag = TekenLijst(Vlet->LesBeeld(), Vlet, S, Vlak, Uit, Laag);
	return TekenLijst(Vlet->PadBeeld(), Vlet, S, Vlak, Uit, Laag);
}

bool SVletMeters::SupportsKeyboardFocus() const { return Vlet.IsValid() && Vlet->Typt(); }

FReply SVletMeters::OnKeyChar(const FGeometry& Vlak, const FCharacterEvent& Letter)
{
	if (Vlet.IsValid()) Vlet->TypLetter(Letter.GetCharacter());
	return FReply::Handled();
}

FReply SVletMeters::OnKeyDown(const FGeometry& Vlak, const FKeyEvent& Toets)
{
	return Vlet.IsValid() && Vlet->TypToets(Toets.GetKey(), Toets.IsRepeat()) ? FReply::Handled() : FReply::Unhandled();
}
