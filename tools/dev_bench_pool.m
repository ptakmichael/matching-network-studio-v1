function dev_bench_pool()
p = struct('ZL', [0.2404 90.56], 'Zs', [50 0], 'QL', 50, 'QC', 1000, 'f0', 433e6, 'Z0', 50, 'N', '2-4', 'topo', 'all');
tic; mns.designs(p); fprintf('client designs %.2f s\n', toc);
pool = backgroundPool;
f = parfeval(pool, @() 1, 1); fetchOutputs(f);
for k = 1:2
    tic; f = parfeval(pool, @mns.designs, 1, p); fetchOutputs(f); fprintf('thread worker designs %.2f s\n', toc);
end
p.grid = 181;
tic; f1 = parfeval(pool, @mns.designs, 1, p); f2 = parfeval(pool, @(p) mns.geoLevel(p, 361, 300), 1, p);
fetchOutputs(f1); fprintf('designs alongside geo: %.2f s\n', toc); fetchOutputs(f2); fprintf('both %.2f s\n', toc);
tic; x = 0; for i = 1:2e7, x = x + sin(i); end; fprintf('client loop %.2f s\n', toc);
tic; f = parfeval(pool, @loop, 1); fetchOutputs(f); fprintf('worker loop %.2f s\n', toc);
end
function x = loop()
x = 0; for i = 1:2e7, x = x + sin(i); end
end
