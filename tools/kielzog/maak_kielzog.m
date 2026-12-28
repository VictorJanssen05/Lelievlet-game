% Rekent het kielzog van elke boot uit met de bestanden in matlab/ (van Victor) en zet het in data/kielzog.bin en
% data/kielzog.json. Draaien vanuit tools/kielzog:  octave-cli maak_kielzog.m        (alles, een paar minuten)
%                                                   octave-cli maak_kielzog.m rib    (alleen deze boot, naar deel_rib.bin)
%                                                   octave-cli maak_kielzog.m samen  (de delen samenvoegen)
% Draai daarna tools/kielzog/maak_ver.gd voor de boten in de verte.
%
% Laag voor laag een vaart (elke laag 10 % sneller). Per laag het halve golfpatroon (het is links en rechts gelijk):
% x van -50 tot +14 m (vooruit), y van 0 tot 20 m, elke 0,125 m. De getallen zijn hoogtes in m, in 16 bits (half float).
%
% Het patroon is dat van matlab/eigengolf.m, zonder de tweede V naast de romp: zie golf_vanaf_romp.m.
%
% De hoogte is niet gekozen. De golven nemen per meter vaart precies de energie mee die de boot in de natuurkunde van
% het spel aan golfweerstand kwijt is (tools/kielzog/reken_weerstand.gd). Energie gaat met het kwadraat van de hoogte. Meer dan
% Michell (golfweerstand.m) kan een romp niet in golven kwijt: bij lage vaart is de rest wervels achter de spiegel.
% Een golf die ergens steiler wordt dan 30 graden (Stokes) breekt: de kortste golfjes erin verdwijnen dan als schuim. Dat is
% het vegen: elke laag wordt net zover geveegd tot hij nergens steiler is. Die energie is weg, de rest wordt er niet
% hoger van.
addpath('matlab');
%        naam      L     B     water m3  v0   lagen  vaart en golfweerstand (N)
boten = {'rib',     2.3,  1.26, 0.175,   1.3, 26, [1.0 1.5 2.0 2.5 3.0 4.0 5.0 6.0 6.94 9.0 11.0; 68.9 104.6 141.4 180.2 210.5 271.9 305.4 342.4 368.3 349.8 401.1];
         'baldur',  3.8,  1.45, 0.55,    1.3, 26, [1.0 1.5 2.0 2.5 3.0 4.0 4.88 5.79 6.86 8.99 11.0; 72.6 170.0 322.2 496.9 687.2 746.7 646.3 566.7 453.7 354.1 333.8];
         'vlet',    4.7,  1.55, 0.9,     0.9, 16, [0.8 1.0 1.25 1.5 1.75 2.0 2.25 2.5 2.75 3.0 3.5; 0.7 2.0 5.1 10.3 19.3 34.0 58.4 118.7 259.8 510.4 1223.1];
         'thor',    6.35, 2.38, 3.48,    1.1, 14, [1.5 2.0 2.5 3.0 3.3 3.62; 23.9 75.2 245.0 649.5 1066.7 1666.3];
         'avontuur',23.6, 4.6,  40.0,    1.1, 14, [1.5 2.0 2.5 3.0; 17.7 99.3 378.8 1131.1];
         'whaly',   3.7,  1.35, 0.329,   1.3, 24, [1.0 1.5 2.0 2.5 3.0 4.01 5.02 6.01 7.0 8.51 11.0; 18.9 42.7 92.1 171.4 271.4 331.2 336.0 324.8 340.3 384.4 384.4];
         'animal',  4.2,  1.2,  0.300,   1.3, 28, [1.01 1.5 2.0 2.5 3.0 3.99 5.04 6.03 7.01 8.99 11.0 13.0 16.0; 10.4 24.8 56.2 113.6 190.8 231.4 201.7 158.2 125.8 99.6 101.0 98.8 92.0]};
diepte = 2.6;                                    % Kralingse Plas
g = 9.81;  rho = 1000;  dx = 0.125;
y = 0:dx:20;  x = -50:dx:14;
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
    f = fopen(['deel_' boten{b, 1} '.bin'], 'w');
    printf('%s\n   m/s  weerstand  Michell  | hoogste  laagste (cm, achter de boot)  steilste  veeg (m)\n', boten{b, 1});
    for n = 1:numel(v)
        Rm = golfweerstand(v(n), romp) * 1000 / 1025;       % zoet water
        R = min(interp1(tab(1,:), tab(2,:), min(max(v(n), tab(1,1)), tab(1,end))), Rm);
        Z = golf_vanaf_romp(x, y, v(n), romp, diepte) * v(n)^2 / g;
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
        % Naast de romp kent deze theorie geen bodem. Het water stroomt er hooguit 1,2 keer zo hard langs, dus daar kan de
        % kuil niet dieper zijn dan 0,44 V^2 / 2g (Bernoulli).
        kuil = 0.44 * v(n)^2 / (2*g);
        naast = min(1, max(0, (romp.L/2 + 1 - abs(x))));
        diepst = -kuil * tanh(-Z / kuil);
        dal = Z < 0;
        Z = Z + dal .* naast .* (diepst - Z);
        % Een top naast de romp wordt niet hoger dan de hoogste golf die de boot achterlaat: anders komt het water door de vloer.
        top = max(achter(:));
        Z = Z + ~dal .* naast .* (top * tanh(Z / top) - Z);
        fwrite(f, half(Z.'), 'uint16');
    end
    fclose(f);
end

if isempty(args) || strcmp(args{1}, 'samen')
    f = fopen('../../data/kielzog.bin', 'w');
    laag = 0;  j = '';
    for b = 1:rows(boten)
        d = fopen(['deel_' boten{b, 1} '.bin'], 'r');
        fwrite(f, fread(d, Inf, 'uint16=>uint16'), 'uint16');
        fclose(d);
        if b > 1, j = [j ',']; end
        j = [j sprintf('\n\t"%s": {"laag": %d, "lagen": %d, "v0": %g, "lengte": %g}', boten{b, 1}, laag, boten{b, 6}, boten{b, 5}, boten{b, 2})];
        laag = laag + boten{b, 6};
    end
    fclose(f);
    f = fopen('../../data/kielzog.json', 'w');
    fprintf(f, '{"nx": %d, "ny": %d, "lagen": %d, "x0": %g, "dx": %g, "stap": 1.1, "boten": {%s\n}}\n', numel(x), numel(y), laag, x(1), dx, j);
    fclose(f);
end
