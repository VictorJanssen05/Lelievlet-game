function [Fn, Fh, V_romp] = froude(V, L, h)
%FROUDE  Froude-getallen van een varende boot.
%
%   [Fn, Fh, V_romp] = froude(V, L, h)
%
%   V       bootsnelheid [m/s]   (knopen * 0.5144)
%   L       waterlijnlengte [m]
%   h       waterdiepte [m]  (Inf of weglaten = diep water)
%
%   Fn      lengte-Froudegetal  V / sqrt(g L)
%           bepaalt het golfpatroon langs de romp:
%             Fn ~ 0.3  : meerdere golftoppen langs de romp
%             Fn ~ 0.4  : rompsnelheid, golflengte = waterlijnlengte,
%                         boot ligt in een eigen golfdal
%             Fn > 0.45 : boot moet "over de boeggolf heen" (planeren)
%   Fh      diepte-Froudegetal  V / sqrt(g h)
%           bepaalt de hoek van het kielzog (zie kelvinhoek.m):
%             Fh < 0.6  : gewoon Kelvin-patroon (19.47 graden)
%             Fh -> 1   : kritisch, hoek -> 90 graden, veel weerstand
%             Fh > 1    : superkritisch, geen dwarsgolven meer
%   V_romp  rompsnelheid [m/s] bij Fn = 0.4  (~ 2.43*sqrt(L) knopen)

    if nargin < 3 || isempty(h), h = Inf; end
    g = 9.81;
    Fn = V ./ sqrt(g .* L);
    Fh = V ./ sqrt(g .* h);
    V_romp = 0.4 .* sqrt(g .* L);
end
