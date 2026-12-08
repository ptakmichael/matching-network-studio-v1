function res = mcSet(net, Zr, Zi, Zs, QL, QC, o)
%MCSET  Monte Carlo over builds for a set of loads: every build is scored at
%   every load, with the nominal Q model of the ESR.
n = numel(net.X); N = max(20, min(20000, round(getf(o, 'n', 2000))));
tol = mns.tolVec(getf(o, 'tol', 5), n);
pct = getf(o, 'pct', 5)/100; ns = numel(Zr); k = floor(pct*ns);
M = mns.mcMultipliers(getf(o, 'seed', 12345), N, tol, getf(o, 'dist', 'uniform'));
X = net.X(:)'; isL = X > 0;
Xo = X.*M; Xo(:, ~isL) = X(~isL)./M(:, ~isL);
mean_ = zeros(N, 1); pk = mean_; mn = mean_;
Zr = Zr(:)'; Zi = Zi(:)';
B = 1000;                                   % builds per block
for b0 = 1:B:N
    b = b0:min(N, b0 + B - 1);
    E = mns.etaBuilds(Xo(b, :), net.kind, Zr, Zi, Zs, QL, QC);
    mean_(b) = sum(E, 2)/ns;
    E = sort(E, 2); pk(b) = E(:, k+1); mn(b) = E(:, 1);
end
res = struct('mean', mean_, 'pk', pk, 'min', mn, ...
    'stats', struct('mean', mns.mcStats(mean_), 'pk', mns.mcStats(pk), 'min', mns.mcStats(mn)), ...
    'tol', tol, 'N', N, 'sens', mns.mcSensitivity(net, M, mean_));
end

function v = getf(s, f, d)
if isfield(s, f) && ~isempty(s.(f)), v = s.(f); else, v = d; end
end
