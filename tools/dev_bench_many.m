function dev_bench_many()
addpath(fullfile(getenv('SCR'), 'old'));
n = 181; [gx, gy] = meshgrid(-1:2/(n-1):1); Z = mns.gamma2z(gx(:)*0.99, gy(:)*0.99, 50);
for c = {{[50 0], 50, 1000}, {[50 0], 50, 200}}
    [Zs, QL, QC] = c{1}{:};
    mns.zoptMany(Z(1:500, 1), Z(1:500, 2), Zs, QL, QC); mnsold.zoptMany(Z(1:500, 1), Z(1:500, 2), Zs, QL, QC);
    for rep = 1:3
        tic; a = mnsold.zoptMany(Z(:, 1), Z(:, 2), Zs, QL, QC); t1 = toc;
        tic; b = mns.zoptMany(Z(:, 1), Z(:, 2), Zs, QL, QC); t2 = toc;
        fprintf('old %.2f s, new %.2f s, same %d, max diff %.2g\n', t1, t2, isequaln(a, b), max(abs(a.eta_tot - b.eta_tot)));
    end
end
end
