function s = mcStats(x)
%MCSTATS  Mean, standard deviation, extremes and nearest-rank percentiles.
v = sort(x(:)); n = numel(v); m = sum(v)/n;
s = struct('n', n, 'mean', m, 'sd', sqrt(sum((v - m).^2)/max(n - 1, 1)), 'min', v(1), 'max', v(n), ...
    'p01', mns.quantile_nr(v, 0.01), 'p05', mns.quantile_nr(v, 0.05), ...
    'p50', mns.quantile_nr(v, 0.5), 'p95', mns.quantile_nr(v, 0.95));
end
