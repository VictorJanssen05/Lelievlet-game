%% DEMO_EIGENGOLF  Kielzog, Froude-getal, golfweerstand en ondiep water
%  Benodigd: froude.m, golfgetal_stil.m, kelvinhoek.m, kochin.m,
%            golfweerstand.m, eigengolf.m, eigengolf_wereld.m
%  Voor deel 5 ook de golfbestanden van eerder (golfgroei, beaufort,
%  golfveld_init, golfveld_hoogte).
clear; close all;
kn = 0.5144;                               % 1 knoop in m/s

romp.L = 10;   % waterlijnlengte [m]
romp.B = 3.0;  % breedte [m]
romp.T = 0.6;  % diepgang rompje, zonder kiel [m]

%% 1. Tabel: Froude-getal en weerstand
[~, ~, Vr] = froude(0, romp.L);
fprintf('Rompsnelheid: %.1f kn\n\n', Vr/kn);
fprintf(' kn    Fn    Rgolf(N)  Rwrijving(N)  golf%%\n');
for v = 2:1:10
    V = v*kn;
    Fn = froude(V, romp.L);
    [Rw, Rf] = golfweerstand(V, romp);
    fprintf('%3d  %5.2f  %8.0f  %10.0f   %5.0f\n', v, Fn, Rw, Rf, 100*Rw/(Rw+Rf));
end

%% 2. Weerstandskromme: de "muur" bij rompsnelheid
v  = linspace(1, 11, 120);
[Rw, Rf] = golfweerstand(v*kn, romp);
figure('Name', 'Weerstand');
plot(v, Rf, v, Rw, v, Rw + Rf, 'LineWidth', 1.5); hold on;
xline(Vr/kn, '--', 'rompsnelheid');
legend('wrijving', 'golf', 'totaal', 'Location', 'northwest');
xlabel('snelheid (kn)'); ylabel('weerstand (N)'); grid on;
title(sprintf('Wigley-romp L=%g B=%g T=%g m', romp.L, romp.B, romp.T));
% de kleine bulten bij Fn~0.3 en de grote bij Fn~0.5 komen doordat de
% golf van de boeg en die van het hek elkaar versterken of uitdoven

%% 3. Kielzoghoek tegen diepte-Froudegetal
Fh = linspace(0.05, 3, 200);
figure('Name', 'Kelvinhoek');
plot(Fh, 2*kelvinhoek(Fh), 'LineWidth', 1.5); grid on;
yline(2*asind(1/3), '--', '38.94 graden (diep)');
xlabel('F_h = V / sqrt(g h)'); ylabel('totale V-hoek (graden)');
title('Kielzog wordt breder in ondiep water, smaller boven F_h = 1');

%% 4. Golfpatronen: diep, ondiep, superkritisch
x = -120:0.5:15;   y = -60:0.5:60;
gevallen = { 5*kn, Inf, 'diep, 5 kn';
             8*kn, Inf, 'diep, 8 kn';
             8*kn, 2.0, 'ondiep 2 m, 8 kn';
             8*kn, 1.5, 'ondiep 1.5 m, 8 kn' };
figure('Name', 'Kielzog');
for n = 1:4
    [V, h, naam] = gevallen{n, :};
    Z = eigengolf(x, y, V, romp, h);
    [Fn, Fh] = froude(V, romp.L, h);
    subplot(2, 2, n);
    imagesc(x, y, Z); axis xy equal tight; colormap(gca, 'parula');
    caxis([-0.25 0.25]); hold on;
    a = kelvinhoek(Fh);
    plot([romp.L/2, x(1)], [0,  (romp.L/2 - x(1))*tand(a)], 'w--');
    plot([romp.L/2, x(1)], [0, -(romp.L/2 - x(1))*tand(a)], 'w--');
    title(sprintf('%s  (Fn %.2f, Fh %.2f, halve hoek %.1f^o)', naam, Fn, Fh, a));
end

%% 5. Boot vaart door de zee
bft = 3;  windrichting = 270;  koers = 45;  Vb = 6*kn;
[Hs, Tp] = golfgroei(beaufort(bft), Inf, 12);
xw = 0:0.5:150;  yw = 0:0.5:150;
[Xw, Yw] = meshgrid(xw, yw);
G  = golfveld_init(xw, yw, Hs, Tp, windrichting, Inf);
xb = -150:0.5:15;  yb = -80:0.5:80;
Zb = eigengolf(xb, yb, Vb, romp, Inf);     % een keer uitrekenen

figure('Name', 'Zee + boot');
hs = surf(xw, yw, golfveld_hoogte(G, 0));
shading interp; colormap(winter); axis equal; zlim([-2 2]); caxis([-0.6 0.6]);
view(-40, 45); camlight; lighting gouraud;
for t = 0:0.25:25
    xboot = 20 + Vb*t*sind(koers);  yboot = 20 + Vb*t*cosd(koers);
    Z = golfveld_hoogte(G, t) + ...
        eigengolf_wereld(Zb, xb, yb, Xw, Yw, xboot, yboot, koers);
    set(hs, 'ZData', Z);
    title(sprintf('Bft %d, boot %.0f kn, t = %.1f s', bft, Vb/kn, t));
    drawnow;
end
