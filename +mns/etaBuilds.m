function E = etaBuilds(X, kind, Zr, Zi, Zs, QL, QC)
%ETABUILDS  Efficiency of many builds (rows of X) at many loads (Zr, Zi rows):
%   one row of E per build. Nominal Q model of the ESR.
N = size(X, 1); o = ones(N, 1); z = zeros(N, 1);
Ar = o; Ai = z; Br = z; Bi = z; Cr = z; Ci = z; Dr = o; Di = z;
R = abs(X)./(QL*(X >= 0) + QC*(X < 0));
for k = 1:size(X, 2)
    r = R(:, k); x = X(:, k);
    if kind(k) == 1
        Ar2 = Ar + r.*Cr - x.*Ci; Ai2 = Ai + r.*Ci + x.*Cr;
        Br2 = Br + r.*Dr - x.*Di; Bi2 = Bi + r.*Di + x.*Dr;
        Ar = Ar2; Ai = Ai2; Br = Br2; Bi = Bi2;
    else
        d = r.*r + x.*x; yr = r./d; yi = -x./d;
        Cr2 = Cr + yr.*Ar - yi.*Ai; Ci2 = Ci + yr.*Ai + yi.*Ar;
        Dr2 = Dr + yr.*Br - yi.*Bi; Di2 = Di + yr.*Bi + yi.*Br;
        Cr = Cr2; Ci = Ci2; Dr = Dr2; Di = Di2;
    end
end
sr = Zs(1); si = Zs(2);
nr = Ar.*Zr - Ai.*Zi + Br; ni = Ar.*Zi + Ai.*Zr + Bi;
dr = Cr.*Zr - Ci.*Zi + Dr; di = Cr.*Zi + Ci.*Zr + Di;
tr = nr + sr*dr - si*di; ti = ni + sr*di + si*dr;
E = 4*sr*Zr./(tr.*tr + ti.*ti);
E(~(E >= 0 & E < Inf)) = 0;
end
