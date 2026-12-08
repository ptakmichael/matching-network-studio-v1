function o = scoreSet(X, kind, S, Zs, QL, QC, pct, target)
%SCORESET  Efficiency of one network at every state, and its statistics.
eta = mns.etaMany(X, kind, S.R, S.X, Zs, QL, QC);
v = sort(eta); n = numel(v); k = floor(pct/100*n);
o = struct('eta', eta, 'min', v(1), 'pk', v(k+1), 'k', k + 1, 'mean', sum(v)/n, ...
    'max', v(n), 'median', mns.quantile_nr(v, 0.5), 'yield', NaN);
if nargin >= 8 && ~isempty(target), o.yield = sum(v >= target)/n; end
end
