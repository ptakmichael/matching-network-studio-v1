function e = etaMany(X, kind, Zr, Zi, Zs, QL, QC)
%ETAMANY  One network, many loads (port of mn_gainv). Zr, Zi any shape.
M = mns.abcd(X, kind, mns.esr(X, QL, QC));
sr = Zs(1); si = Zs(2);
nr = M(1)*Zr - M(2)*Zi + M(3); ni = M(1)*Zi + M(2)*Zr + M(4);
dr = M(5)*Zr - M(6)*Zi + M(7); di = M(5)*Zi + M(6)*Zr + M(8);
tr = nr + sr*dr - si*di; ti = ni + sr*di + si*dr;
e = 4*sr*Zr ./ (tr.*tr + ti.*ti);
e(~(e >= 0 & e < Inf)) = 0;
end
