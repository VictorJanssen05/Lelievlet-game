% Rekent het kielzog van elke boot uit met de bestanden in matlab/ en zet het in kielzog_<boot>.bin.
% Draaien vanuit tools/golfproef:  octave-cli maak_kielzog.m [boot]
%
% Laag voor laag een vaart (elke laag 10 % sneller). Per laag het halve golfpatroon (het is links en rechts gelijk):
% x van -60 tot +4 m (vooruit; bij een lange boot tot voorbij de boeg), y van 0 tot 24 m, elke 0,125 m.
%
% De hoogte is niet gekozen. De golven nemen per meter vaart precies de energie mee die de boot in de natuurkunde van
% het spel aan golfweerstand kwijt is (tools/reken_golfhoogte.gd). Energie gaat met het kwadraat van de hoogte. Meer dan
% Michell (golfweerstand.m) kan een romp niet in golven kwijt: bij lage vaart is de rest wervels achter de spiegel.
% Een golf die ergens steiler wordt dan 30 graden (Stokes) breekt: de kortste golfjes erin verdwijnen dan als schuim. Dat is
% het vegen: elke laag wordt net zover geveegd tot hij nergens steiler is. Die energie is weg, de rest wordt er niet
% hoger van.
addpath('matlab');
%        naam      L     B     water m3  v0   lagen  vaart en golfweerstand (N)
boten = {'rib',     2.3,  1.26, 0.175,   1.3, 26, [1.0 1.5 2.0 2.5 3.0 4.0 5.0 6.0 6.98 9.0 11.0; 68.9 104.6 141.4 180.2 210.5 271.8 308.6 339.8 374.1 357.8 397.3];
         'baldur',  3.8,  1.45, 0.55,    1.3, 26, [1.0 1.5 2.0 2.5 3.0 4.0 4.93 5.88 6.94 9.0 11.0; 89.6 179.4 299.6 443.1 601.0 657.6 600.1 550.4 483.6 450.6 444.3];
         'vlet',    4.7,  1.55, 0.9,     0.9, 16, [0.8 1.0 1.25 1.5 1.75 2.0 2.25 2.5 2.75 3.0 3.5; 0.7 2.0 5.1 10.3 19.3 34.0 58.4 118.7 259.8 510.4 1223.1];
         'thor',    6.35, 2.38, 3.48,    1.1, 14, [1.5 2.0 2.5 3.0 3.3 3.62; 23.9 75.2 245.0 649.5 1066.7 1666.3];
         'avontuur',23.6, 4.6,  40.0,    1.1, 14, [1.5 2.0 2.5 3.0; 17.7 99.3 378.8 1131.1]};
diepte = 2.6;                                    % Kralingse Plas
g = 9.81;  rho = 1000;  dx = 0.125;
y = 0:dx:24;
STEILST = tan(pi/6);
% double -> 16-bits kommagetal (genormaliseerd bereik; kleiner dan 0,06 mm wordt 0)
function h = half(z)
    s = z < 0;  z = min(abs(z), 60000);
    e = floor(log2(max(z, 2^-14)));
    m = round((z ./ 2.^e - 1) * 1024);
    over = m >= 1024;  m(over) = 0;  e(over) = e(over) + 1;
    h = uint16(s * 32768 + (e + 15) * 1024 + m);
    h(z < 2^-14) = 0;
end
% golfweerstand (N) van het patroon van eigengolf.m op diepte h: energiestroom door een lijn dwars op de vaart
function R = getekend(V, romp, h)
    g = 9.81;
    th = linspace(0, 0.9995*pi/2, 40000);
    k = golfgetal_stil(V * cos(th), h);
    ok = isfinite(k) & k * romp.T < 15 & k * h < 600;  th = th(ok);  k = k(ok);
    ky = k .* sin(th);
    ok = ky > [-Inf, cummax(ky(1:end-1))];  th = th(ok);  k = k(ok);  ky = ky(ok);
    H = abs(kochin(k .* cos(th), k, romp, h)(:).');
    A = (2/pi) * k.^2 .* cos(th) .* H * V^2 / g;             % zie controle_eigengolf.m
    a = A ./ (gradient(ky) ./ gradient(th));                 % per golfgetal dwars
    cg = 0.5 * V * cos(th) .* (1 + 2*k*h ./ sinh(min(2*k*h, 300)));
    R = 2 * 1000 * g * pi * trapz(ky, a.^2 .* (1 - cg / V .* cos(th)));
end

args = argv();
for b = 1:rows(boten)
    if ~isempty(args) && ~any(strcmp(args, boten{b, 1})), continue; end
    romp = struct('L', boten{b, 2}, 'B', boten{b, 3});
    romp.T = boten{b, 4} / (4/9 * romp.L * romp.B);          % Wigley-romp die het gewicht van de boot wegdrukt
    v = boten{b, 5} * 1.1.^(0:boten{b, 6}-1);
    tab = boten{b, 7};
    x = -60:dx:max(4, romp.L/2 + 2);
    f = fopen(['kielzog_' boten{b, 1} '.bin'], 'w');
    fwrite(f, [numel(x) numel(y) numel(v) x(1) dx v(1) 1.1 romp.L], 'single');
    printf('%s\n   m/s  weerstand  Michell  | hoogste  laagste (cm, achter de boot)  steilste  veeg (m)\n', boten{b, 1});
    for n = 1:numel(v)
        Rm = golfweerstand(v(n), romp) * 1000 / 1025;       % zoet water
        R = min(interp1(tab(1,:), tab(2,:), min(max(v(n), tab(1,1)), tab(1,end))), Rm);
        Z = eigengolf(x, y, v(n), romp, diepte) * v(n)^2 / g;
        Z(~isfinite(Z)) = 0;
        Z = Z * sqrt(R / getekend(v(n), romp, diepte));
        heel = [Z(end:-1:2, :); Z];                         % beide kanten, dan alleen de helft bewaren
        for sigma = 0.10:0.02:0.8
            r = ceil(3 * sigma / dx);
            veeg = exp(-((-r:r) * dx).^2 / (2 * sigma^2));  veeg = veeg / sum(veeg);
            Z = conv2(veeg, veeg, heel, 'same')(numel(y):end, :);
            achter = Z(:, x < -romp.L * 0.5 - 1);
            [hx, hy] = gradient(achter, dx);
            steil = max(hypot(hx, hy)(:));
            if steil <= STEILST, break; end
        end
        printf('%6.2f %8.0f %8.0f   | %5.1f %5.1f   %.2f  %.2f\n', v(n), R, Rm, 100*max(achter(:)), 100*min(achter(:)), steil, sigma);
        fwrite(f, half(Z.'), 'uint16');
    end
    fclose(f);
end
