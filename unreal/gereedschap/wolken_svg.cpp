// Tekent spraakwolken als svg, om ze zonder Unreal te bekijken. In deze map: g++ -std=c++20 wolken_svg.cpp ../zeilkern/spel/wolken.cpp ../zeilkern/spel/tekenlijst.cpp ../zeilkern/spel/voorkeuren.cpp ../zeilkern/spel/toetsen.cpp ../zeilkern/spel/pad_namen.cpp -o /tmp/wolken && /tmp/wolken > /tmp/wolken.svg
#include "../zeilkern/spel/wolken.h"
#include "svg.h"

int main() {
	schrijf_svg(stdout, vletspel::spraakwolken({{"Erik: Wie heeft die lijnen hier laten liggen?", 620.0, 640.0}, {"Zo hard? Ik had hem al drie keer omgelegd en een koprol gemaakt.", 700.0, 560.0}, {"Rotterdam: help!", 1900.0, 700.0}}, 1920.0));
	return 0;
}
