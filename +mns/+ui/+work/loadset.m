function loadset(post, S, cfg, methods)
%LOADSET  Background job: one network per method for a load set, then the
%   required values and the closed-form limit at each state.
out = {};
nm = numel(methods);
for i = 1:nm
    seeds = out;
    d = mns.designSet(S, cfg, methods{i}, seeds, ...
        @(f) post('progress', struct('frac', (i - 1 + f)/(nm + 1), 'text', sprintf('Designing network %d of %d', i, nm))));
    out{end+1} = d; %#ok<AGROW>
    post('setNet', d);
end
post('progress', struct('frac', nm/(nm + 1), 'text', 'Closed-form limit at each state'));
ref = [];
for i = 1:numel(out), if numel(out{i}.X) == 2, ref = out{i}; break; end, end
post('req', mns.requiredValues(S, cfg.Zs, cfg.QL, cfg.QC, cfg.f0, ref));
v = mns.setLimits(S, cfg.Zs, cfg.QL, cfg.QC, @(f) post('progress', struct('frac', (nm + f)/(nm + 1), 'text', 'Closed-form limit at each state')));
post('limits', v);
end
