function alfa = kelvinhoek(Fh)
%KELVINHOEK  Halve openingshoek van het kielzog [graden].
%
%   alfa = kelvinhoek(Fh)       Fh = diepte-Froudegetal V/sqrt(g h)
%
%   Diep water (Fh klein):  alfa = asin(1/3) = 19.47 graden
%   Fh -> 1              :  alfa -> 90 graden
%   Fh > 1               :  alfa = asin(1/Fh)   (geen dwarsgolven)
%
%   Werkwijze: elke golfrichting theta die stil kan staan achter de boot
%   (c = V cos theta) transporteert energie met de groepssnelheid cg.
%   De energie komt terecht onder een hoek alfa met
%       tan(alfa) = n sin(theta) cos(theta) / (1 - n cos^2(theta)),
%   n = cg/c (1/2 op diep water, -> 1 op ondiep water).
%   De buitenrand van het kielzog is de grootste alfa.

    alfa = zeros(size(Fh));
    th = linspace(1e-4, pi/2 - 1e-4, 4000);
    g = 9.81;  h = 1;                       % alleen Fh telt
    for i = 1:numel(Fh)
        if Fh(i) <= 1e-3, alfa(i) = asind(1/3); continue; end
        V  = Fh(i) * sqrt(g*h);
        k  = golfgetal_stil(V*cos(th), h);
        kh = k*h;
        n  = 0.5 * (1 + 2*kh ./ sinh(2*kh));
        n(kh > 20) = 0.5;
        a  = atan2d(n.*sin(th).*cos(th), 1 - n.*cos(th).^2);
        alfa(i) = max(a(isfinite(a)));
    end
end
