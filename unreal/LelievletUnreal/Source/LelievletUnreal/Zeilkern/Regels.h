// Voor de zeilkern: reken precies zoals in Godot (Unreal rekent standaard sneller maar minder precies), en geen
// Unreal-waarschuwingen over code die uit GDScript vertaald is.
#pragma once
#ifdef _MSC_VER
#pragma float_control(precise, on)
#pragma fp_contract(off)
#pragma warning(disable : 4100 4127 4189 4244 4245 4267 4305 4456 4457 4458 4459 4505 4701 4702 4703 4838 4996)
#endif
