// Land dat lager ligt dan het water vlak ernaast (LakeData.droog): de tunnelbak van het aquaduct. Daar tekenen we geen water en
// geen grond; de weg en de wanden zijn een eigen model.
uniform vec4 u_droog[2];               // midden, richting langs
uniform vec2 u_droog_dwars[2];         // richting dwars, hoeft niet haaks te staan
uniform vec2 u_droog_half[2];          // halve maten langs en dwars; 0: niet gebruikt

bool droog(vec2 p) {
	for (int i = 0; i < 2; i++) {
		vec2 d = p - u_droog[i].xy;
		vec2 l = u_droog[i].zw;
		vec2 b = u_droog_dwars[i];
		float det = l.x * b.y - l.y * b.x;
		if (u_droog_half[i].x > 0.0 && abs(d.x * b.y - d.y * b.x) < u_droog_half[i].x * abs(det) && abs(l.x * d.y - l.y * d.x) < u_droog_half[i].y * abs(det)) {
			return true;
		}
	}
	return false;
}
