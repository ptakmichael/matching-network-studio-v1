function dev_bench_lim2()
p = struct('Zs', [50 0], 'QL', 50, 'QC', 1000, 'Z0', 50);
pool = backgroundPool; fprintf('workers %d\n', pool.NumWorkers);
mns.limitsRows(p, -1, 1, -1, 1, 41, 1, 41);
for n = [91 181]
    tic; mns.limitsRows(p, -1, 1, -1, 1, n, 1, n); fprintf('client %d: %.2f s (%.0f us/load)\n', n, toc, toc/n^2*1e6);
end
for rep = 1:2
for n = [91 181]
    for nw = [3 6 12 24]
        tic;
        edges = round(linspace(0, n, nw + 1));
        for w = 1:nw, F(w) = parfeval(pool, @mns.limitsRows, 1, p, -1, 1, -1, 1, n, edges(w) + 1, edges(w + 1)); end %#ok<AGROW>
        R = fetchOutputs(F); clear F
        fprintf('pool %3d, %2d chunks: %.2f s\n', n, nw, toc);
    end
end
end
end
