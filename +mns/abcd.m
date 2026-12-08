function M = abcd(X, kind, Rser)
%ABCD  ABCD matrix of the ladder as eight reals [Ar Ai Br Bi Cr Ci Dr Di].
%   Elements are ordered from the load. kind 1 = series, 2 = shunt.
%   X > 0 inductor, X < 0 capacitor. Port of core.js abcd.
Ar = 1; Ai = 0; Br = 0; Bi = 0; Cr = 0; Ci = 0; Dr = 1; Di = 0;
for k = 1:numel(X)
    zr = Rser(k); zi = X(k);
    if kind(k) == 1
        Ar = Ar + zr*Cr - zi*Ci; Ai = Ai + zr*Ci + zi*Cr;
        Br = Br + zr*Dr - zi*Di; Bi = Bi + zr*Di + zi*Dr;
    else
        d = zr*zr + zi*zi; yr = zr/d; yi = -zi/d;
        Cr = Cr + yr*Ar - yi*Ai; Ci = Ci + yr*Ai + yi*Ar;
        Dr = Dr + yr*Br - yi*Bi; Di = Di + yr*Bi + yi*Br;
    end
end
M = [Ar Ai Br Bi Cr Ci Dr Di];
end
