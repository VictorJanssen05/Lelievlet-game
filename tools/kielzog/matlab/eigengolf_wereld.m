function Zw = eigengolf_wereld(Zb, xb, yb, Xw, Yw, xboot, yboot, koers)
%EIGENGOLF_WERELD  Zet het kielzog uit eigengolf() op de kaart.
%
%   Zw = eigengolf_wereld(Zb, xb, yb, Xw, Yw, xboot, yboot, koers)
%
%   Zb, xb, yb    uitkomst en grid van eigengolf (bootassen)
%   Xw, Yw        wereldgrid (meshgrid), x = oost, y = noord
%   xboot, yboot  positie van het midden van de boot
%   koers         vaarrichting, nautisch [graden] (0 = noord, 90 = oost)
%
%   Tel op bij het zeeoppervlak:  Z = golfveld_hoogte(G,t) + Zw
%   (lineaire golven mogen bij elkaar opgeteld worden)

    e  = [sind(koers), cosd(koers)];        % vooruit
    dX = Xw - xboot;  dY = Yw - yboot;
    lx =  dX*e(1) + dY*e(2);
    ly = -dX*e(2) + dY*e(1);
    Zw = interp2(xb, yb, Zb, lx, ly, 'linear', 0);
end
