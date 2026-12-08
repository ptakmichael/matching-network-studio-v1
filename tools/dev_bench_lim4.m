function dev_bench_lim4()
p = struct('Zs', [50 0], 'QL', 50, 'QC', 1000, 'Z0', 50); n = 181;
t = tic; pp = parpool('Processes', 6); fprintf('process pool start %.1f s\n', toc(t));
for rep = 1:3
    for nw = [6 12]
        tic; edges = round(linspace(0, n, nw + 1));
        for w = 1:nw, F(w) = parfeval(pp, @mns.limitsRows, 1, p, -1, 1, -1, 1, n, edges(w) + 1, edges(w + 1)); end %#ok<AGROW>
        fetchOutputs(F); clear F
        fprintf('process pool 181, %2d chunks: %.2f s\n', nw, toc);
    end
end
% a CPU-only kernel on the thread pool, for comparison of scaling
bp = backgroundPool; f = @() sum(arrayfun(@(k) sin(k)^2, 1:2e6));
tic; f(); t1 = toc;
tic; for w = 1:6, G(w) = parfeval(bp, f, 1); end, fetchOutputs(G); fprintf('scalar kernel: 1 run %.2f s, 6 on thread pool %.2f s\n', t1, toc);
g = @() sum(sqrt(abs(sin((1:2e3)'*(1:300)))), 'all');
tic; for k = 1:20, g(); end; t1 = toc;
tic; for w = 1:6, H(w) = parfeval(bp, @() arrayfun(@(k) g(), 1:20), 1); end, fetchOutputs(H); fprintf('vector kernel: 1 run %.2f s, 6 on thread pool %.2f s\n', t1, toc);
delete(pp);
end
