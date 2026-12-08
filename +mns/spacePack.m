function u = spacePack(P, X, kd)
%SPACEPACK  Point of the search space for a network, or [] if it does not fit.
N = P.N; u = [];
if numel(X) > N || numel(X) ~= numel(kd), return; end
Xt = zeros(N, 1); j = 1;
for i = 1:N
    if j <= numel(X) && kd(j) == P.kind(i), Xt(i) = X(j); j = j + 1;
    elseif P.kind(i) == 1, Xt(i) = P.Xlo*1e-4;
    else, Xt(i) = P.Xhi*1e4; end
end
if j <= numel(X), return; end
if P.lp < 0, u = asinh(Xt/P.Xlo); else, u = log(max(abs(Xt), 1e-12)); end
end
