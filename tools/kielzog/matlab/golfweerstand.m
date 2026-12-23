function [Rw, Rf, S] = golfweerstand(V, romp)
%GOLFWEERSTAND  Golfweerstand (Michell) en wrijvingsweerstand.
%
%   [Rw, Rf, S] = golfweerstand(V, romp)
%
%   V     snelheid [m/s] (vector mag)
%   romp  struct .L .B .T [m]  (Wigley-romp, zie kochin.m)
%
%   Rw    golfweerstand [N]: energie die per seconde in het kielzog
%         achterblijft. Michell-integraal (diep water):
%           Rw = 4 rho g^2/(pi V^2) * int_1^inf |H|^2 lam^2/sqrt(lam^2-1) dlam
%         met lam = 1/cos(theta) en golfgetal k = lam^2 g/V^2.
%   Rf    wrijvingsweerstand [N], ITTC-1957:
%           Cf = 0.075/(log10(Re)-2)^2,  Rf = 1/2 rho V^2 S Cf
%   S     nat oppervlak [m^2]
%
%   Let op: dunne-romp-theorie overschat de bulten in de golfweerstand
%   wat (vaak 20-50%) en geldt niet meer bij planeren (Fn > ~0.6).

    rho = 1025;  nu = 1.19e-6;  g = 9.81;
    S   = nat_oppervlak(romp);

    Rw = zeros(size(V));  Rf = zeros(size(V));
    for i = 1:numel(V)
        if V(i) <= 0, continue; end
        k0   = g / V(i)^2;
        lmax = sqrt(max(40 / (k0 * romp.T), 4));  % daarna dooft exp(-k z) uit
        u    = linspace(0, acosh(lmax), 3000);    % lam = cosh(u): geen singulariteit
        lam  = cosh(u);
        H    = kochin(lam * k0, lam.^2 * k0, romp, Inf);
        Rw(i) = 4*rho*g^2 / (pi*V(i)^2) * trapz(u, abs(H(:)').^2 .* lam.^2);

        Re    = V(i) * romp.L / nu;
        Cf    = 0.075 / (log10(Re) - 2)^2;
        Rf(i) = 0.5 * rho * V(i)^2 * S * Cf;
    end
end

function S = nat_oppervlak(romp)
    L = romp.L; B = romp.B; T = romp.T;
    x = linspace(-L/2, L/2, 300);  z = linspace(0, T, 100);
    [X, Z] = meshgrid(x, z);
    yx = (B/2) * (-8*X/L^2) .* (1 - (Z/T).^2);
    yz = (B/2) * (1 - (2*X/L).^2) .* (-2*Z/T^2);
    S  = 2 * trapz(z, trapz(x, sqrt(1 + yx.^2 + yz.^2), 2));
end
