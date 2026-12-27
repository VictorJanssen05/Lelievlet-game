// Tekent een tekenlijst uit de zeilkern (tekenlijst.h) met Slate.
#pragma once

#include <vector>

#include "CoreMinimal.h"
#include "Layout/Geometry.h"
#include "tekenlijst.h"

class AVletPawn;
class FSlateWindowElementList;

/// S = beeldpunten per eenheid van de lijst (de lijst is 1080 hoog). Geeft de laag terug waar hij gebleven is.
int32 TekenLijst(const std::vector<vletspel::MeterDing>& Lijst, const TWeakObjectPtr<AVletPawn>& Vlet, float S, const FGeometry& Vlak, FSlateWindowElementList& Uit, int32 Laag);
