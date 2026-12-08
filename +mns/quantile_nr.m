function v = quantile_nr(sorted, q)
%QUANTILE_NR  Nearest-rank quantile of a sorted vector, as pct_of in mn_mc.
n = numel(sorted);
if n == 0, v = NaN; return; end
v = sorted(max(1, min(n, ceil(q*n))));
end
