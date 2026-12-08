function L = limitsRows(p, x0, x1, y0, y1, n, j0, j1)
%LIMITSROWS  Rows j0..j1 (1-based, inclusive) of an n x n grid of loads over
%   [x0 x1] x [y0 y1] in the load reflection plane: the closed-form Z_opt of
%   each load, its efficiencies and the structure of its network.
%   p has Zs, QL, QC, Z0. Arrays are (j1-j0+1) x n.
GMAX = 0.99995;
m = (j1 - j0 + 1);
tot = zeros(m, n); loss = tot; match = tot; kind = zeros(m, n, 'uint8'); zr = tot; zi = tot;
for j = j0:j1
    gy0 = y0 + (y1 - y0)*(j - 1)/(n - 1);
    for i = 1:n
        gx = x0 + (x1 - x0)*(i - 1)/(n - 1); gy = gy0;
        r = hypot(gx, gy);
        if r > GMAX, gx = gx*GMAX/r; gy = gy*GMAX/r; end
        ZL = mns.gamma2z(gx, gy, p.Z0);
        o = mns.zopt(ZL, p.Zs, p.QL, p.QC);
        q = j - j0 + 1;
        tot(q, i) = o.eta_tot; loss(q, i) = o.eta_loss; match(q, i) = o.eta_match;
        kind(q, i) = mns.kindOf(o, ZL); zr(q, i) = o.Zin(1); zi(q, i) = o.Zin(2);
    end
end
L = struct('tot', tot, 'loss', loss, 'match', match, 'kind', kind, 'zr', zr, 'zi', zi, 'j0', j0, 'j1', j1);
end
