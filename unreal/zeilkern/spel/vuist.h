// Een vuist om iets langs, zoals een touw of een riem: hoe zijn hand staat, met zijn vingers dicht. Voor Verzet::Hand::zoals (wal/lijf.h).
#pragma once
#include <array>
#include <vector>

#include "../wal/lijf.h"

namespace vletspel {

/// Draait hand k (0 links, 1 rechts) van deze houding, met zijn vingers mee: van zijn pols naar zijn handpalm wijst naar heen, en zijn duim zoveel
/// mogelijk naar duim. deel: hoe ver, 0..1.
void draai_vuist(const Lijf& lijf, std::vector<float>& houding, int k, const std::array<double, 3>& heen, const std::array<double, 3>& duim, double deel = 1.0);

}  // namespace vletspel
