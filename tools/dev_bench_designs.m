function dev_bench_designs()
p = struct('ZL', [0.2404 90.56], 'Zs', [50 0], 'QL', 50, 'QC', 1000, 'f0', 433e6, 'Z0', 50, 'N', '2-4', 'topo', 'all');
mns.designs(p);
st = mns.rng_new(12345);
for N = 2:4
    for t = {'lowpass', 'highpass', 'free'}
        tic; [s, st] = mns.ladder(N, p.ZL, p.Zs, p.QL, p.QC, t{1}, 30, st); fprintf('N%d %-8s %.3f s  %s\n', N, t{1}, toc, s.desc);
    end
end
tic; mns.designs(p); fprintf('designs total %.2f s\n', toc);
tic; mns.closedForm(p); fprintf('closedForm %.3f s\n', toc);
for n = [41 61 91 121 181 241 361]
    [a, b] = mns.geoGrid(n); tic; mns.geoLevel(p, a, b); fprintf('geo %d: %.2f s\n', n, toc);
end
end
