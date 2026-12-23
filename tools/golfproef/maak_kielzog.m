% Rekent het kielzog van de RIB uit met de bestanden in matlab/ en zet het in kielzog_rib.bin.
% Draaien vanuit tools/golfproef:  octave-cli maak_kielzog.m
%
% Laag voor laag een vaart (elke laag 10 % sneller). Per laag het halve golfpatroon (het is links en rechts gelijk):
% x van -60 tot +4 m (vooruit), y van 0 tot 24 m, elke 0,125 m.
addpath('matlab');
romp.L = 2.3;  romp.B = 1.26;                    % waterlijn van de RIB
romp.T = 0.175 / (4/9 * romp.L * romp.B);        % Wigley-romp die 175 kg water wegdrukt
diepte = 2.6;                                    % Kralingse Plas
x = -60:0.125:4;  y = 0:0.125:24;
v = 1.3 * 1.1.^(0:25);

% Golfweerstand van de RIB in het spel (N), uit tools/reken_golfhoogte.gd: stuwkracht min lucht en huidwrijving.
% De energie in de golven gaat met het kwadraat van de hoogte, dus zo krijgen de golven de hoogte die bij de RIB hoort.
vr = [1.0  1.5   2.0   2.5   3.0   4.0   5.0   6.0   6.98  9.0   11.0 16];
rr = [68.9 104.6 141.4 180.2 210.5 271.8 308.6 339.8 374.1 357.8 397.3 397.3];

veeg = exp(-((-8:8) * 0.125).^2 / (2 * 0.18^2));  veeg = veeg / sum(veeg);

f = fopen('kielzog_rib.bin', 'w');
fwrite(f, [numel(x) numel(y) numel(v)], 'single');
fwrite(f, [x(1) 0.125 v(1) 1.1], 'single');
for n = 1:numel(v)
    Rw = golfweerstand(v(n), romp) * 1000 / 1025;       % zoet water
    factor = min(sqrt(interp1(vr, rr, v(n)) / Rw), 1);
    % In eigengolf.m staat in de amplitude een factor k0 = g/V^2 te veel, zie controle_eigengolf.m. Hier eruit gedeeld.
    Z = eigengolf(x, y, v(n), romp, diepte) * v(n)^2 / 9.81 * factor;
    Z(~isfinite(Z)) = 0;
    % De RIB is breed en geen dunne plaat: de kortste golfjes vegen uit (en breken anders meteen).
    heel = [Z(end:-1:2, :); Z];                          % beide kanten, dan alleen de helft bewaren
    heel = conv2(veeg, veeg, heel, 'same');
    Z = heel(numel(y):end, :);
    achter = Z(:, x < -romp.L);
    printf('%5.2f m/s  factor %.2f  top %.3f  dal %.3f m (achter de boot)\n', v(n), factor, max(achter(:)), min(achter(:)));
    fwrite(f, Z.', 'single');
end
fclose(f);
