function L = limitsRows(p, x0, x1, y0, y1, n, j0, j1)
%LIMITSROWS  Rows j0..j1 (1-based, inclusive) of an n x n grid of loads over
%   [x0 x1] x [y0 y1] in the load reflection plane: the closed-form Z_opt of
%   each load, its efficiencies and the structure of its network.
%   p has Zs, QL, QC, Z0. Arrays are (j1-j0+1) x n. Every load is solved in
%   one call of mns.zoptMany.
GMAX = 0.99995;
m = (j1 - j0 + 1);
gx = x0 + (x1 - x0)*(0:n-1)/(n - 1);
gy = y0 + (y1 - y0)*((j0:j1)' - 1)/(n - 1);
[GX, GY] = meshgrid(gx, gy);
r = hypot(GX, GY); s = r > GMAX;
GX(s) = GX(s)*GMAX./r(s); GY(s) = GY(s)*GMAX./r(s);
Z = mns.gamma2z(GX(:), GY(:), p.Z0);
o = mns.zoptMany(Z(:, 1), Z(:, 2), p.Zs, p.QL, p.QC);
sz = [m n];
L = struct('tot', reshape(o.eta_tot, sz), 'loss', reshape(o.eta_loss, sz), 'match', reshape(o.eta_match, sz), ...
    'kind', reshape(o.kind, sz), 'zr', reshape(o.zr, sz), 'zi', reshape(o.zi, sz), 'j0', j0, 'j1', j1);
end
