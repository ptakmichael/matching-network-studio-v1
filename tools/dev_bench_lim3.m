function dev_bench_lim3()
p = struct('Zs', [50 0], 'QL', 50, 'QC', 1000, 'Z0', 50);
pool = backgroundPool; n = 181;
[gx, gy] = meshgrid(-1:2/(n-1):1); Z = mns.gamma2z(gx(:)*0.99, gy(:)*0.99, 50);
mns.zoptMany(Z(1:500, 1), Z(1:500, 2), p.Zs, p.QL, p.QC);
for B = [64 128 256 512 1e9]
    tic; mns.zoptMany(Z(:, 1), Z(:, 2), p.Zs, p.QL, p.QC, B); t1 = toc;
    edges = round(linspace(0, numel(Z(:,1)), 13));
    tic;
    for w = 1:12, q = edges(w) + 1:edges(w + 1); F(w) = parfeval(pool, @mns.zoptMany, 1, Z(q, 1), Z(q, 2), p.Zs, p.QL, p.QC, B); end %#ok<AGROW>
    fetchOutputs(F); clear F; t2 = toc;
    fprintf('B %10d: client %.2f s, pool 12 chunks %.2f s\n', B, t1, t2);
end
end
