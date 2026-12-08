function r = tolSweep(net, Zr, Zi, Zs, QL, QC, pct, tmax, nt)
%TOLSWEEP  Efficiency against tolerance: the worst build at each tolerance,
%   as in mc_tolerance, and the tolerance that halves the efficiency.
if nargin < 7 || isempty(pct), pct = 5; end
if nargin < 8 || isempty(tmax), tmax = 15; end
if nargin < 9 || isempty(nt), nt = 61; end
n = numel(net.X); ns = numel(Zr); k = floor(pct/100*ns);
C = comboGrid(n);                         % combos x n, in the web edition's order
X = net.X(:)'; isL = X > 0;
tol = zeros(nt, 1); mean_ = tol; pk = tol;
Zr = Zr(:)'; Zi = Zi(:)';
for i = 1:nt
    t = tmax*(i - 1)/(nt - 1)/100;
    F = 1 + t*C;
    Xb = X.*F; Xb(:, ~isL) = X(~isL)./F(:, ~isL);
    E = mns.etaBuilds(Xb, net.kind, Zr, Zi, Zs, QL, QC);
    tol(i) = 100*t; mean_(i) = min(sum(E, 2)/ns);
    E = sort(E, 2); pk(i) = min(E(:, k+1));
end
r = struct('tol', tol, 'mean', mean_, 'pk', pk, 'half_mean', half(mean_), 'half_pk', half(pk), 'combos', size(C, 1));
    function h = half(y)
        h = NaN; y0 = 0.5*y(1);
        for q = 2:numel(y)
            if y(q) <= y0, h = tol(q-1) + (y0 - y(q-1))*(tol(q) - tol(q-1))/(y(q) - y(q-1)); return; end
        end
    end
end

function C = comboGrid(n)
% 5 points per axis up to two elements as in mc_tolerance, then 3, then the corners
if n <= 2, pts = [-1 -0.5 0 0.5 1]; elseif n <= 5, pts = [-1 0 1]; else, pts = [-1 1]; end
m = numel(pts);
idx = dec2base(0:m^n - 1, m) - '0';       % first element varies slowest
if n == 0, idx = zeros(1, 0); end
C = pts(idx(:, end-n+1:end) + 1);
if n == 1, C = C(:); end
end
