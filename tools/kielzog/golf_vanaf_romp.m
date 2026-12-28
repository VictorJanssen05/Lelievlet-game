function Z = golf_vanaf_romp(x, y, V, romp, h)
% Hetzelfde golfpatroon als matlab/eigengolf.m (van Victor), maar elk stuk romp maakt alleen golven achter zich.
%
% eigengolf telt voor elk punt de golven van de hele romp op, ook van het stuk dat er nog aan moet komen. Achter het hek klopt dat, maar
% naast de romp staat er dan een tweede V die naar voren wijst. Golven lopen nooit voor hun bron uit: hier telt op plek x alleen de romp
% tussen x en de boeg mee. Achter het hek is dat de hele romp, dus daar is het patroon gelijk aan eigengolf.
%
% De integraal van kochin.m over dat stuk kan zonder te benaderen. De waterlijn is B/2 (1 - (2x/L)^2), de helling -4 B x / L^2, en
%   int s exp(-i kx s) ds = exp(-i kx s) (i s / kx + 1 / kx^2)
% Aan de boeg begint zo de ene golf en aan het hek de andere, allebei met een top. Wat er bij x zelf overblijft golft niet mee en is
% weggelaten. Elke golf komt over een klein stukje op, zoals bij de boeg in eigengolf.m.
    g = 9.81;  L = romp.L;
    dx = min(abs(x(2) - x(1)), abs(y(2) - y(1)));
    W = max(abs(y)) * 2;

    % de richtingen, precies zoals in eigengolf.m
    th = linspace(0, 0.999*pi/2, 20000);
    k = golfgetal_stil(V * cos(th), h);
    ok = isfinite(k) & k < pi/(2*dx);  th = th(ok);  k = k(ok);
    ky = k .* sin(th);
    stijg = ky > [-Inf, cummax(ky(1:end-1))];  th = th(stijg);  k = k(stijg);  ky = ky(stijg);
    dky = min(pi / W, max(ky) / 1500);
    kyg = ky(1) + dky/2 : dky : ky(end);
    thg = interp1(ky, th, kyg);
    kg = interp1(ky, k, kyg)(:);
    kx = kg .* cos(thg(:));

    zs = linspace(0, romp.T, 60);
    if isinf(h), diep = exp(-kg * zs); else, diep = cosh(kg * (h - zs)) ./ cosh(kg * h); end
    Iz = trapz(zs, (1 - (zs / romp.T).^2) .* diep, 2);
    A = (2/pi) * kg.^2 .* cos(thg(:)) .* Iz * (-4 * romp.B / L^2) .* gradient(thg)(:);

    oer = @(p) 1i * p ./ kx + 1 ./ kx.^2;
    zacht = min(0.05 * L, 0.4);                              % m
    vanaf = @(p) (exp(1i * kx * (x(:).' - p)) .* oer(p)) .* (0.5 * (1 - tanh((x(:).' - p) / zacht)));
    Z = real(2 * cos(y(:) * kyg) * (1i * A .* (vanaf(L/2) - vanaf(-L/2))));
end
