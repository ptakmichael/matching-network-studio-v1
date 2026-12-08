function d = describeNet(s, p, Nreq, topo, key)
%DESCRIBENET  A ladder with its gains, closed-form loss, bound and parts list.
%   Every network has the same fields, so they form a struct array.
if isfield(s, 'Rser') && ~isempty(s.Rser), Rser = s.Rser; else, Rser = mns.esr(s.X, p.QL, p.QC); end
if nargin < 3 || isempty(Nreq), Nreq = numel(s.X); end
if nargin < 4 || isempty(topo), topo = ''; end
if nargin < 5
    if isempty(topo), key = ''; else, key = sprintf('N%d %s', Nreq, mns.topoShort(topo)); end
end
g = mns.gain(s.X, s.kind, Rser, p.ZL, p.Zs);
order = ''; if isfield(s, 'order'), order = s.order; end
d = struct('X', s.X, 'kind', s.kind, 'Rser', Rser, 'order', order, 'desc', mns.describe(s.X, s.kind), ...
    'eta_tot', g.eta_tot, 'eta_loss', g.eta_loss, 'eta_match', g.eta_match, 'Zin', g.Zin, ...
    'closed_loss', mns.exact(p.ZL(1), p.ZL(2), g.Zin(1), g.Zin(2), p.QL, p.QC), ...
    'bound_loss', NaN, 'comps', mns.comps(s.X, s.kind, Rser, p.f0), 'ZL', p.ZL, ...
    'N_req', Nreq, 'topo', topo, 'key', key);
b = mns.bound(p.QL, p.QC, p.ZL, g.Zin(1), g.Zin(2));
d.bound_loss = b.eta_max(1);
end
