// Overgang tussen volledige bomen (dichtbij) en fotokaartjes (verder weg), zie BosDichtbij.
// Beide tekenen met hetzelfde patroon op het scherm, elk precies de andere helft: geen gaten en niets dubbel.
uniform vec3 u_oog = vec3(0.0);           // de camera van de speler (de spiegelcamera van het water telt niet)
uniform float u_dichtbij = -1000.0;       // straal met volledige bomen; negatief = uit
uniform float u_marge = 10.0;             // over zoveel meter vloeien ze in elkaar over

// 0 = volledige boom, 1 = fotokaartje
float bos_ver(vec3 voet) {
	return smoothstep(u_dichtbij, u_dichtbij + u_marge, distance(voet.xz, u_oog.xz));
}

float bos_patroon(vec2 px) {
	return fract(52.9829189 * fract(dot(px, vec2(0.06711056, 0.00583715))));
}
