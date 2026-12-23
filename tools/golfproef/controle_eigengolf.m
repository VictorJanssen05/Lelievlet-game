% Controle: de golfweerstand uit de amplitude A van eigengolf.m hoort gelijk te zijn aan golfweerstand.m.
% Uitkomst: het scheelt precies k0^2, dus in A staat een factor k0 = g/V^2 te veel (de golf wordt in m^-1 * m gerekend).
% Goed is A = (2/pi) * k ./ cos(th) .* H. Draaien vanuit tools/golfproef: octave-cli controle_eigengolf.m
addpath('matlab'); romp.L=2.3; romp.B=1.26; romp.T=0.175/(4/9*2.3*1.26); g=9.81; rho=1025;
disp('  V    Rw golfweerstand.m   uit A van eigengolf.m   verhouding  k0^2   met k<6.28 (na correctie)');
for V=[1.5 2 3 5 8 11]
 k0=g/V^2; u=linspace(0,acosh(sqrt(max(40/(k0*romp.T),4))),4000); lam=cosh(u); th=acos(1./lam);
 H=abs(kochin(lam*k0,lam.^2*k0,romp,Inf)(:)');
 k=lam.^2*k0; A=(2/pi)*k.^2.*cos(th).*H;
 R=pi/2*rho*V^2*2*trapz(th,A.^2.*cos(th).^3);
 m=k<2*pi; Rk=pi/2*rho*V^2*2*trapz(th(m),(A(m)/k0).^2.*cos(th(m)).^3);
 Rw=golfweerstand(V,romp); printf('%4.1f %12.1f %18.1f %18.3f %8.3f %8.2f\n',V,Rw,R,R/Rw,k0^2,Rk/Rw);
end
