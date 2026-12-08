function out = isolines(z, xs, ys, levels)
%ISOLINES  Marching squares on a regular n-by-n grid, vectorised over cells.
%   z is n-by-n with z(i, j) at (xs(i), ys(j)) (the web edition's z[i + n*j]).
%   out(k).seg is an m-by-4 list of segments [x0 y0 x1 y1] in the same order
%   the web edition emits them (cells j-major, i fastest).
n = numel(xs); xs = xs(:); ys = ys(:);
z = reshape(z, n, n);
a = z(1:n-1, 1:n-1); b = z(2:n, 1:n-1); c = z(2:n, 2:n); d = z(1:n-1, 2:n);
good = ~(isnan(a) | isnan(b) | isnan(c) | isnan(d));
[I, J] = ndgrid(1:n-1, 1:n-1);
X0 = xs(I); X1 = xs(I + 1); Y0 = ys(J); Y1 = ys(J + 1);
a = a(:); b = b(:); c = c(:); d = d(:); X0 = X0(:); X1 = X1(:); Y0 = Y0(:); Y1 = Y1(:); good = good(:);
avg = (a + b + c + d)/4;
out = struct('level', num2cell(levels(:).'), 'seg', []);
for k = 1:numel(levels)
    L = levels(k);
    code = (a > L) + 2*(b > L) + 4*(c > L) + 8*(d > L);
    code(~good) = 0;
    act = find(code > 0 & code < 15);
    if isempty(act), out(k).seg = zeros(0, 4, 'single'); continue; end
    cd_ = code(act); aa = a(act); bb = b(act); cc = c(act); dd = d(act);
    x0 = X0(act); x1 = X1(act); y0 = Y0(act); y1 = Y1(act);
    P = cell(1, 4);
    P{1} = [x0 + (L - aa)./(bb - aa).*(x1 - x0), y0];    % bottom
    P{2} = [x1, y0 + (L - bb)./(cc - bb).*(y1 - y0)];    % right
    P{3} = [x0 + (L - dd)./(cc - dd).*(x1 - x0), y1];    % top
    P{4} = [x0, y0 + (L - aa)./(dd - aa).*(y1 - y0)];    % left
    % first and second segment of each cell as edge pairs
    e1 = zeros(numel(act), 2); e2 = zeros(numel(act), 2);
    T = [1 4; 1 2; 4 2; 2 3; 0 0; 1 3; 4 3; 4 3; 1 3; 0 0; 2 3; 4 2; 1 2; 1 4];
    e1(:) = T(cd_, :);
    sad = cd_ == 5 | cd_ == 10;
    if any(sad)
        m = avg(act(sad)) > L; pick = (cd_(sad) == 5) == m;
        s1 = repmat([1 4], nnz(sad), 1); s2 = repmat([2 3], nnz(sad), 1);
        s1(pick, :) = repmat([1 2], nnz(pick), 1); s2(pick, :) = repmat([4 3], nnz(pick), 1);
        e1(sad, :) = s1; e2(sad, :) = s2;
    end
    seg1 = edgePts(P, e1); seg2 = edgePts(P, e2);
    has2 = find(sad);
    nr = numel(act) + numel(has2);
    S = zeros(nr, 4);
    pos = (1:numel(act)).' + [0; cumsum(sad(1:end-1))];
    S(pos, :) = seg1;
    S(pos(has2) + 1, :) = seg2(has2, :);
    out(k).seg = single(S);
end
end

function S = edgePts(P, e)
n = size(e, 1); S = zeros(n, 4);
for q = 1:4
    m = e(:, 1) == q; S(m, 1:2) = P{q}(m, :);
    m = e(:, 2) == q; S(m, 3:4) = P{q}(m, :);
end
end
