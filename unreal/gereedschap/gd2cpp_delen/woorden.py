"""Welke klassen meegaan en hoe woorden uit GDScript in C++ heten."""
import os

WORTEL = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
UIT = os.path.join(WORTEL, "unreal", "zeilkern", "bron")

# bestand, klasse, headers
KLASSEN = [
    ("scripts/core/golf_veld.gd", "GolfVeld", []),
    ("scripts/core/env_state.gd", "EnvState", ["GolfVeld"]),
    ("scripts/physics/hull_volume.gd", "HullVolume", ["ModelData"]),
    ("scripts/physics/hull_hydrostatics.gd", "HullHydrostatics", ["EnvState", "HullVolume"]),
    ("scripts/physics/sail_vlm.gd", "SailVLM", ["EnvState"]),
    ("scripts/physics/sail_cloth.gd", "SailCloth", ["ModelData", "SailVLM"]),
    ("scripts/core/boat_physics.gd", "BoatPhysics", ["HullHydrostatics", "LakeData", "SailCloth"]),
    ("scripts/physics/rib_physics.gd", "RibPhysics", ["BoatPhysics"]),
    ("scripts/physics/schip_botsing.gd", "SchipBotsing", ["LakeData"]),
    ("scripts/physics/thor_physics.gd", "ThorPhysics", ["EnvState", "SchipBotsing"]),
    ("scripts/physics/wachtschip_physics.gd", "WachtschipPhysics", ["EnvState", "SchipBotsing"]),
    ("scripts/physics/baldur_physics.gd", "BaldurPhysics", ["RibPhysics", "ThorPhysics"]),
    ("scripts/academy/root_cause_analyzer.gd", "RootCauseAnalyzer", ["BoatPhysics"]),
]
HEADER = {"GolfVeld": "golf_veld", "EnvState": "env_state", "HullVolume": "hull_volume", "HullHydrostatics": "hull_hydrostatics",
          "SailVLM": "sail_vlm", "SailCloth": "sail_cloth", "BoatPhysics": "boat_physics", "ModelData": "model_data", "LakeData": "lake_data", "RootCauseAnalyzer": "oorzaak_zoeker", "RibPhysics": "rib_physics",
          "SchipBotsing": "schip_botsing", "ThorPhysics": "thor_physics", "BaldurPhysics": "baldur_physics",
          "WachtschipPhysics": "wachtschip_physics"}
# hier rekent een andere boot anders: die functies zijn virtual
VIRTUEEL = {"RibPhysics": ["_build_points", "reset_state", "massa", "schroef", "stuw_vol", "lengte", "uitslag", "step", "_substep"]}
NAMEN = [k for _, k, _ in KLASSEN] + ["ModelData", "LakeData"]

TYPES = {"float": "double", "int": "int64_t", "bool": "bool", "String": "std::string", "Dictionary": "Variant", "Array": "Variant",
         "Variant": "Variant", "void": "void"}
PACKED = {"PackedFloat32Array": "double", "PackedFloat64Array": "double", "PackedInt32Array": "int64_t", "PackedByteArray": "int64_t",
          "PackedVector2Array": "Vector2", "PackedVector3Array": "Vector3"}
CALLABLES = {"amp_scale_cb": "double(double, double)", "shelter_cb": "double(double, double)", "fetch_cb": "double(double, double)",
             "golf_map_cb": "Vector2(double, double)", "golf_at_cb": "Vector2(double, double)", "vuile_wind_cb": "Vector2(double, double)", "water_override": "bool(double, double)",
             "raak_cb": "void(const Variant&, const Vector2&, const Vector2&, double, double, double, double, double)", "wal_cb": "void(bool, double, double, double)",
             "wind_fn": "Vector3(const Vector3&)"}
FUNCTIES = {"sin": "double", "cos": "double", "tan": "double", "sqrt": "double", "pow": "double", "exp": "double", "log": "double", "atan2": "double",
            "tanh": "double", "atan": "double", "asin": "double", "acos": "double", "absf": "double", "minf": "double", "maxf": "double",
            "clampf": "double", "lerpf": "double", "signf": "double", "floorf": "double", "ceilf": "double", "roundf": "double", "floor": "double",
            "deg_to_rad": "double", "rad_to_deg": "double", "fposmod": "double", "wrapf": "double", "move_toward": "double", "smoothstep": "double", "is_equal_approx": "bool", "basis_schaal": "Basis", "is_nan": "bool", "pow": "double", "angle_difference": "double",
            "mini": "int64_t", "maxi": "int64_t", "clampi": "int64_t"}
HERNOEM = {"floorf": "std::floor", "ceilf": "std::ceil", "roundf": "std::round", "floor": "std::floor", "float": "getal", "int": "geheel", "bool": "ja", "str": "tekst",
           "sin": "std::sin", "cos": "std::cos", "tan": "std::tan", "sqrt": "std::sqrt", "pow": "std::pow", "exp": "std::exp", "log": "std::log",
           "atan2": "std::atan2", "tanh": "std::tanh", "atan": "std::atan", "asin": "std::asin", "acos": "std::acos", "is_nan": "std::isnan"}
CONSTANTEN = {"PI": "GD_PI", "TAU": "GD_TAU", "INF": "GD_INF", "true": "true", "false": "false", "null": "nullptr"}
METHODEN = {"dot": "double", "length": "double", "length_squared": "double", "distance_to": "double", "distance_squared_to": "double",
            "cross": "Vector3", "rotated": "Vector3", "direction_to": "Vector3", "inverse": "Basis", "transposed": "Basis", "determinant": "double", "kolom": "Vector3", "orthonormalized": "Basis",
            "size": "int64_t", "is_empty": "bool", "has": "bool", "randf": "double", "is_valid": "bool"}
