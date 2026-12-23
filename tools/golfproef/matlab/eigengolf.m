function Z = eigengolf(x, y, V, romp, h)
%EIGENGOLF  Golfpatroon (Kelvin-kielzog) van een varende boot.
%
%   Z = eigengolf(x, y, V, romp, h)
%
%   x, y   gridvectoren in het assenstelsel van de boot [m]:
%          x vooruit (boeg op x = +L/2, hek op -L/2), y opzij
%   V      bootsnelheid [m/s]
%   romp   struct .L .B .T [m]
%   h      waterdiepte [m] (Inf = diep)
%   Z      waterhoogte [m], matrix numel(y) x numel(x)
%
%   Het kielzog is een som van golven die allemaal stilstaan t.o.v. de
%   boot. Een golf onder hoek theta met de vaarrichting moet met snelheid
%   V cos(theta) lopen; de dispersierelatie geeft dan zijn golflengte.
%     theta = 0     : dwarsgolven, golflengte 2 pi V^2/g
%     theta groter  : divergerende (schuine) golven, korter
%   De amplitude per richting komt uit de rompvorm (kochin.m), met
%   dezelfde normering als de golfweerstand, dus energie klopt.
%   Het patroon geldt voor constante snelheid en rechte koers.

    if nargin < 5 || isempty(h), h = Inf; end
    g  = 9.81;
    dx = min(abs(x(2) - x(1)), abs(y(2) - y(1)));
    W  = max(abs(y)) * 2;

    % --- alle richtingen die stil kunnen staan
    th = linspace(0, 0.999*pi/2, 20000);
    k  = golfgetal_stil(V * cos(th), h);
    ok = isfinite(k) & k < pi/(2*dx);       % >= 4 gridpunten per golflengte
    th = th(ok);  k = k(ok);
    ky = k .* sin(th);
    stijg = ky > [-Inf, cummax(ky(1:end-1))];
    th = th(stijg);  k = k(stijg);  ky = ky(stijg);

    % --- uniform in ky, zodat het patroon zich niet herhaalt binnen het grid
    dky = min(pi / W, max(ky) / 1500);
    kyg = ky(1) + dky/2 : dky : ky(end);
    thg = interp1(ky, th, kyg);
    kg  = interp1(ky, k,  kyg);
    kxg = kg .* cos(thg);
    dth = gradient(thg);

    % --- amplitude per component (deep-water normering, zie golfweerstand)
    H = kochin(kxg, kg, romp, h).';
    A = (2/pi) * kg.^2 .* cos(thg) .* H;

    % --- som als matrixproduct: Z = Re[ sum 2cos(ky y) * A e^{i kx x} ]
    Ey = 2 * cos(y(:) * kyg);               % Ny x M  (beide zijden)
    Ex = exp(1i * kxg(:) * x(:).');         % M x Nx
    Z  = real(Ey * ((1i * A(:) .* dth(:)) .* Ex));

    % --- alleen achter de boeg
    Z = Z .* (0.5 * (1 - tanh((x(:).' - romp.L/2) / (0.05*romp.L))));
end
