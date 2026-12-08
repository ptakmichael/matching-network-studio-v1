function o = geoLevel(p, nu, nt)
%GEOLEVEL  Grid-refinement point: the optimum and the size of its chain.
nmag = 60; if isfield(p, 'nmag') && ~isempty(p.nmag), nmag = p.nmag; end
g = mns.geo(p.ZL, p.Zs, p.QL, p.QC, nu, nt, 2, nmag);
o = struct('nu', nu, 'nt', nt, 'nodes', g.nodes, 'eta_tot_opt', g.eta_tot_opt, 'eta_exact', g.eta_exact, ...
    'nparts', numel(g.X), 'counts', []);
if ~isempty(g.X), o.counts = mns.elementCounts(g.X, g.kind); end
end
