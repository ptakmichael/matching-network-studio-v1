p = struct('Zs', [50 0], 'QL', 50, 'QC', 1000, 'f0', 433e6, 'Z0', 50, 'ZL', [0.2404 90.56], 'N', '2-4', 'topo', 'all', 'grid', 181);
[nu, nt] = mns.geoGrid(181); q = p; q.geo_n = nu; q.geo_t = nt;
mns.geodesic(q);
tic; mns.geodesic(q); fprintf('geodesic 181: %.2f s\n', toc);
for m = [41 61 91 121 241 361], [a, b] = mns.geoGrid(m); tic; mns.geoLevel(p, a, b); fprintf('level %d: %.2f s\n', m, toc); end
