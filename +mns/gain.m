function g = gain(X, kind, Rser, ZL, Zs)
%GAIN  Exact lossy transducer gain between ZL and Zs (port of mn_gain).
%   ZL and Zs are [R X] pairs. Returns a struct with eta_tot, eta_loss,
%   eta_match and Zin ([R X]).
M = mns.abcd(X, kind, Rser);
Ar = M(1); Ai = M(2); Br = M(3); Bi = M(4); Cr = M(5); Ci = M(6); Dr = M(7); Di = M(8);
zr = ZL(1); zi = ZL(2); sr = Zs(1); si = Zs(2);
nr = Ar*zr - Ai*zi + Br; ni = Ar*zi + Ai*zr + Bi;
dr = Cr*zr - Ci*zi + Dr; di = Cr*zi + Ci*zr + Di;
q = dr*dr + di*di; Zr = (nr*dr + ni*di)/q; Zi = (ni*dr - nr*di)/q;
tr = nr + sr*dr - si*di; ti = ni + sr*di + si*dr;
eta = 4*sr*zr/(tr*tr + ti*ti);
ar = Zr + sr; ai = Zi + si;
em = 4*Zr*sr/(ar*ar + ai*ai);
if em > 0, el = eta/em; else, el = NaN; end
if ~isfinite(eta) || eta < 0, eta = 0; end
g = struct('eta_tot', eta, 'eta_loss', el, 'eta_match', em, 'Zin', [Zr Zi]);
end
