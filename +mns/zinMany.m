function [re, im] = zinMany(X, kind, Zr, Zi, QL, QC)
%ZINMANY  Input impedance of one network for many loads.
M = mns.abcd(X, kind, mns.esr(X, QL, QC));
nr = M(1)*Zr - M(2)*Zi + M(3); ni = M(1)*Zi + M(2)*Zr + M(4);
dr = M(5)*Zr - M(6)*Zi + M(7); di = M(5)*Zi + M(6)*Zr + M(8);
q = dr.*dr + di.*di;
re = (nr.*dr + ni.*di)./q; im = (ni.*dr - nr.*di)./q;
end
