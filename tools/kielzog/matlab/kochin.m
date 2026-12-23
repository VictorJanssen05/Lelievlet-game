function H = kochin(kx, k, romp, h)
%KOCHIN  "Golfmakend vermogen" van de romp per golfcomponent.
%
%   H = kochin(kx, k, romp, h)
%
%   kx   golfgetal in vaarrichting (vector)
%   k    totaal golfgetal (vector, zelfde lengte)
%   romp struct met .L (lengte), .B (breedte), .T (diepgang) [m]
%   h    waterdiepte (Inf = diep)
%
%   Dunne-romp-theorie (Michell): de romp duwt water opzij met een
%   sterkte die evenredig is met de helling van de romp dy/dx.
%   H = integraal over de romp van dy/dx * exp(-i kx x) * diepte-factor.
%   Golven die precies "passen" bij boeg en hek versterken elkaar
%   (heuvels in de weerstand), andere doven uit (dalen).
%
%   Rompvorm (Wigley):  y = B/2 * (1-(2x/L)^2) * (1-(z/T)^2)
%   Pas rompvorm_x / rompvorm_z hieronder aan voor een andere romp.

    L = romp.L;  B = romp.B;  T = romp.T;
    kx = kx(:);  k = k(:);
    nx = max(400, ceil(2 * max(kx) * L));
    xs = linspace(-L/2, L/2, nx);           % hek -> boeg
    zs = linspace(0, T, 60);

    [~, dXdx] = rompvorm_x(xs, L);
    Zf = rompvorm_z(zs, T);

    Ix = trapz(xs, (B/2) * dXdx .* exp(-1i * kx * xs), 2);
    if isinf(h)
        diep = exp(-k * zs);
    else
        diep = cosh(k * (h - zs)) ./ cosh(k * h);
    end
    Iz = trapz(zs, Zf .* diep, 2);
    H  = Ix .* Iz;
end

function [X, dXdx] = rompvorm_x(x, L)
    X    = 1 - (2*x/L).^2;                  % waterlijn, 0 bij boeg en hek
    dXdx = -8*x / L^2;
end

function Z = rompvorm_z(z, T)
    Z = 1 - (z/T).^2;                       % spant, 0 op de kiel
end
