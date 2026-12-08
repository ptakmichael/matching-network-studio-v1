function S = buildSet(parsed, names)
%BUILDSET  Merge parsed files (cell array of mns.parseFile results) into one
%   load set. Zre and Zim trace files are paired in order.
R = []; X = []; pn = {}; pv = {};
wide = {}; for i = 1:numel(parsed), if strcmp(parsed{i}.kind, 'wide'), wide{end+1} = parsed{i}; end, end %#ok<AGROW>
for i = 1:numel(parsed)
    p = parsed{i};
    if strcmp(p.kind, 'wide'), continue; end
    off = numel(R);
    R = [R, p.R]; X = [X, p.X]; %#ok<AGROW>
    for q = 1:numel(p.params)
        k = find(strcmp(pn, p.params(q).name), 1);
        if isempty(k), pn{end+1} = p.params(q).name; pv{end+1} = nan(1, off); k = numel(pn); end %#ok<AGROW>
        pv{k} = [pv{k}, p.params(q).values];
    end
    for k = 1:numel(pv), pv{k}(end+1:numel(R)) = NaN; end
end
res = wide(cellfun(@(w) w.isRe, wide)); ims = wide(~cellfun(@(w) w.isRe, wide));
if numel(res) ~= numel(ims), error('mns:input', 'Each Zre file needs a matching Zim file.'); end
for i = 1:numel(res)
    a = res{i}; b = ims{i};
    if numel(a.values) ~= numel(b.values), error('mns:input', 'Zre and Zim files have different trace counts.'); end
    R = [R, a.values]; X = [X, b.values]; %#ok<AGROW>
end
keep = R > 0 & isfinite(R) & isfinite(X);
dropped = sum(~keep);
Rr = R(keep); Xr = X(keep);
params = struct('name', {}, 'values', {});
for k = 1:numel(pn)
    v = pv{k};
    v = v(keep(1:min(end, numel(v))));     % a parameter that misses the trace files is dropped, as loadset.js
    if numel(v) == numel(Rr) && any(isfinite(v)), params(end+1) = struct('name', pn{k}, 'values', v); end %#ok<AGROW>
end
if numel(Rr) < 2, error('mns:input', 'A load set needs at least two states with positive resistance.'); end
S = mns.makeSet(Rr, Xr, params, strjoin(cellstr(names), ', '), dropped);
end
