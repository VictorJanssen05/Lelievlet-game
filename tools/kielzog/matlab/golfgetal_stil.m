function k = golfgetal_stil(cx, h)
%GOLFGETAL_STIL  Golfgetal van een golf die stilstaat t.o.v. de boot.
%
%   k = golfgetal_stil(cx, h)
%
%   cx   golfsnelheid die nodig is om met de boot mee te lopen:
%        cx = V * cos(theta), theta = hoek van de golf t.o.v. vaarrichting
%   h    waterdiepte [m] (Inf = diep)
%
%   Lost op:  g k tanh(k h) = (cx k)^2   (dispersierelatie, c = cx)
%   Diep water:  k = g / cx^2   ->  golflengte = 2 pi cx^2 / g
%   Als cx^2 >= g h bestaat er geen oplossing (golf kan niet zo snel
%   in ondiep water): k = NaN.

    g = 9.81;
    k = g ./ cx.^2;
    if isinf(h), return; end
    geldig = cx.^2 < g*h;
    for it = 1:100                         % Newton
        t  = tanh(k*h);
        F  = g*t - cx.^2 .* k;
        dF = g*h*(1 - t.^2) - cx.^2;
        k  = k - F ./ dF;
    end
    k(~geldig | k <= 0) = NaN;
end
