function dev_bench_lim()
p = struct('Zs', [50 0], 'QL', 50, 'QC', 1000, 'Z0', 50);
pool = backgroundPool; fprintf('workers %d\n', pool.NumWorkers);
tic; L = mns.limitsRows(p, -1, 1, -1, 1, 41, 1, 41); fprintf('serial 41: %.2f s (%.2f ms/load)\n', toc, toc/41^2*1e3);
for n = [41 91 181]
    for nw = [6 12]
        tic;
        edges = round(linspace(0, n, nw + 1));
        for w = 1:nw, F(w) = parfeval(pool, @mns.limitsRows, 1, p, -1, 1, -1, 1, n, edges(w) + 1, edges(w + 1)); end %#ok<AGROW>
        R = fetchOutputs(F); clear F
        fprintf('pool %3d, %2d chunks: %.2f s\n', n, nw, toc);
    end
end
end
