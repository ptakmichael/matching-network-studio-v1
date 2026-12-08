function o = geodesic(p)
%GEODESIC  The Dijkstra field and its comparison with the closed form.
ZL = p.ZL; QL = p.QL; QC = p.QC;
nu = 241; nt = 201; nmag = 60;
if isfield(p, 'geo_n') && ~isempty(p.geo_n), nu = p.geo_n; end
if isfield(p, 'geo_t') && ~isempty(p.geo_t), nt = p.geo_t; end
if isfield(p, 'nmag') && ~isempty(p.nmag), nmag = p.nmag; end
g = mns.geo(ZL, p.Zs, QL, QC, nu, nt, 2, nmag);
su = max(1, floor(g.nu/24)); st = max(1, floor(g.nt/24));
el = g.eta_loss(:); n = numel(el);
% scan order of the web edition: a fastest, then b (linear index order)
idx = find(el > 1e-6 & isfinite(el));
c = zeros(numel(idx), 1);
for q = 1:numel(idx)
    i = idx(q); c(q) = mns.exact(ZL(1), ZL(2), g.Rn(i), g.Xn(i), QL, QC);
end
ok = c > 1e-6; idx = idx(ok); c = c(ok);
d = el(idx) - c;
a = mod(idx - 1, g.nu); b = floor((idx - 1)/g.nu);
keep = mod(a, su) == 0 & mod(b, st) == 0;
nc = numel(d);
rms = sqrt(sum(d.^2)/max(nc, 1));
if nc, worst = max(abs(d)); over = max(d); else, worst = 0; over = -Inf; end
ad = sort(abs(d));
if nc, med = ad(floor(nc/2) + 1); else, med = NaN; end
stride = max(1, ceil(sqrt(g.nu*g.nt/20000)));
[A, B] = ndgrid(0:stride:g.nu-1, 0:stride:g.nt-1);
gi = A(:) + g.nu*B(:) + 1;
o = struct('gridR', single(g.Rn(gi)), 'gridX', single(g.Xn(gi)), 'stride', stride, 'counts', [], ...
    'nodes', g.nodes, 'edges', g.edges, 'eta_tot_opt', g.eta_tot_opt, 'Zin_opt', g.Zin_opt, ...
    'eta_loss_opt', g.eta_loss_opt, 'eta_exact', g.eta_exact, 'Zin_exact', g.Zin_exact, 'path', g.path, ...
    'nparts', numel(g.X), 'X', g.X, 'kind', g.kind, 'Rser', g.Rser, ...
    'target_loss', g.eta_loss_target, 'target_node', g.Z_target_node, ...
    'closed', c(keep).', 'numeric', el(idx(keep)).', 'Z', [g.Rn(idx(keep)), g.Xn(idx(keep))], ...
    'rms', rms, 'worst', worst, 'over', over, 'median', med, 'samples', sum(keep), ...
    'nodesCompared', nc, 'nu', g.nu, 'nt', g.nt);
if ~isempty(g.X), o.counts = mns.elementCounts(g.X, g.kind); end
o.Z = reshape(o.Z, [], 2); %#ok<STRNU>
if n == 0, o.Z = zeros(0, 2); end
end
