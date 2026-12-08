p = struct('Zs', [50 0], 'QL', 50, 'QC', 1000, 'f0', 433e6, 'Z0', 50, 'ZL', [0.2404 90.56], 'N', '2', 'topo', 'free');
nets = mns.designs(p); n = nets(1); fprintf('%s %s\n', n.desc, mat2str(n.X));
o = struct('tol', 5, 'n', 5000, 'dist', 'uniform', 'model', 'Q', 'target', 0.5, 'seed', 12345, 'pct', 5, 'tmax', 15);
net = struct('X', n.X, 'kind', n.kind, 'Rser', n.Rser);
for rep = 1:2
tic; r = mns.mcSingle(net, p.ZL, p.Zs, o); t1 = toc;
tic; sw = mns.tolSweep(net, p.ZL(1), p.ZL(2), p.Zs, p.QL, p.QC, 5, 15, 61); t2 = toc;
fprintf('mcSingle %.3f s, tolSweep %.3f s\n', t1, t2);
end
tic; q = parallel.pool.DataQueue; f = parfeval(backgroundPool, @mns.ui.work.mc, 0, @(a,b) send(q, 1), struct('net', net, 'ZL', p.ZL, 'Zs', p.Zs, 'QL', p.QL, 'QC', p.QC, 'o', o, 'S', [])); wait(f); fprintf('pool first %.3f s\n', toc);
tic; f = parfeval(backgroundPool, @mns.ui.work.mc, 0, @(a,b) send(q, 1), struct('net', net, 'ZL', p.ZL, 'Zs', p.Zs, 'QL', p.QL, 'QC', p.QC, 'o', o, 'S', [])); wait(f); fprintf('pool second %.3f s\n', toc);
profile on; r = mns.mcSingle(net, p.ZL, p.Zs, o); profile off; s = profile('info'); [~, i] = sort([s.FunctionTable.TotalTime], 'descend');
for k = i(1:8), fprintf('%-40s %.3f\n', s.FunctionTable(k).FunctionName, s.FunctionTable(k).TotalTime); end
