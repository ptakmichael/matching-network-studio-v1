function geo(post, p)
%GEO  Background job: the Dijkstra solution on the chosen grid first (that is
%   the solution shown), then the other grids, coarse to fine.
[nu, nt] = mns.geoGrid(p.grid);
p.geo_n = nu; p.geo_t = nt;
g = mns.geodesic(p);
post('geo', g);
post('geoLevel', struct('nu', nu, 'nt', nt, 'nodes', g.nodes, 'eta_tot_opt', g.eta_tot_opt, ...
    'eta_exact', g.eta_exact, 'nparts', g.nparts, 'counts', g.counts));
for m = [41 61 91 121 181 241 361]
    if m == nu, continue; end
    [a, b] = mns.geoGrid(m);
    post('geoLevel', mns.geoLevel(p, a, b));
end
end
