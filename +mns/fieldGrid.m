function F = fieldGrid(p, x0, x1, y0, y1, n)
%FIELDGRID  eta_loss, eta_match and eta_tot of a termination at each point of
%   an n x n grid over [x0 x1] x [y0 y1] in the reflection plane (port of the
%   'exact' source of mn_effmap). Arrays are n x n, row j is y = ys(j).
%   A point beyond the unit circle takes the value at the rim, so the field
%   reaches the chart edge; the chart masks everything outside it.
GMAX = 0.99995;
xs = x0 + (x1 - x0)*(0:n-1)/(n - 1); ys = y0 + (y1 - y0)*(0:n-1)/(n - 1);
[GX, GY] = meshgrid(xs, ys);
m = hypot(GX, GY); o = m > GMAX;
GX(o) = GX(o)*GMAX./m(o); GY(o) = GY(o)*GMAX./m(o);
z = mns.gamma2z(GX(:), GY(:), p.Z0);
zr = reshape(z(:, 1), n, n); zi = reshape(z(:, 2), n, n);
ar = zr + p.Zs(1); ai = zi + p.Zs(2);
match = 4*zr*p.Zs(1)./(ar.*ar + ai.*ai);
loss = zeros(n, n);
ZLr = p.ZL(1); ZLi = p.ZL(2); QL = p.QL; QC = p.QC;
for q = 1:n*n, loss(q) = mns.exact(ZLr, ZLi, zr(q), zi(q), QL, QC); end
loss(~(loss > 1e-9)) = NaN; loss(loss > 1) = 1;
tot = loss.*match;
% The unreachable sliver at the rim is far narrower than one cell at full view,
% where sampling turns it into a sawtooth. Two passes extend the field across it
% for drawing only; hover values come from mns.fieldAt and stay exact.
for pass = 1:2
    src = loss; srt = tot;
    [J, I] = find(isnan(src));
    for k = 1:numel(I)
        i = I(k); j = J(k);
        for dd = [1 0; -1 0; 0 1; 0 -1]'
            x = i + dd(1); y = j + dd(2);
            if x < 1 || y < 1 || x > n || y > n, continue; end
            if ~isnan(src(y, x)), loss(j, i) = src(y, x); tot(j, i) = srt(y, x); break; end
        end
    end
end
F = struct('xs', xs, 'ys', ys, 'loss', loss, 'match', match, 'tot', tot, 'n', n);
end
