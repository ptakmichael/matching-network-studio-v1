function e = etaq(X, kind, zr, zi, sr, si, QL, QC)
%ETAQ  Efficiency only, nominal ESR model. Inner loop of the optimisers.
Ar = 1; Ai = 0; Br = 0; Bi = 0; Cr = 0; Ci = 0; Dr = 1; Di = 0;
for k = 1:numel(X)
    x = X(k);
    if x >= 0, r = x/QL; else, r = -x/QC; end
    if kind(k) == 1
        Ar = Ar + r*Cr - x*Ci; Ai = Ai + r*Ci + x*Cr;
        Br = Br + r*Dr - x*Di; Bi = Bi + r*Di + x*Dr;
    else
        d = r*r + x*x; yr = r/d; yi = -x/d;
        Cr = Cr + yr*Ar - yi*Ai; Ci = Ci + yr*Ai + yi*Ar;
        Dr = Dr + yr*Br - yi*Bi; Di = Di + yr*Bi + yi*Br;
    end
end
nr = Ar*zr - Ai*zi + Br; ni = Ar*zi + Ai*zr + Bi;
dr = Cr*zr - Ci*zi + Dr; di = Cr*zi + Ci*zr + Di;
tr = nr + sr*dr - si*di; ti = ni + sr*di + si*dr;
e = 4*sr*zr/(tr*tr + ti*ti);
if ~(e >= 0 && e < Inf), e = 0; end
end
