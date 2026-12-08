function [u, st] = spaceRandom(P, st)
%SPACERANDOM  Random start in the search space, drawing as the web edition.
N = P.N; lo = log(P.Xlo); rg = log(P.Xhi) - log(P.Xlo);
if P.lp < 0
    [r, st] = mns.rng_u(st, 2*N); r = reshape(r, 2, N);
    m = lo + rg*r(1, :); g = 1 - 2*(r(2, :) < 0.5);
    u = asinh(g.*exp(m)/P.Xlo).';
else
    [r, st] = mns.rng_u(st, N);
    u = (lo + rg*r).';
end
end
