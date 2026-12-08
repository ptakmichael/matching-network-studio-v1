function names = refdes(X, kind)
%REFDES  Reference designators: L1, Cp2, ... numbered from the load.
names = cell(1, numel(X));
for k = 1:numel(X)
    if X(k) > 0, t = 'L'; else, t = 'C'; end
    if kind(k) == 1, p = ''; else, p = 'p'; end
    names{k} = sprintf('%s%s%d', t, p, k);
end
end
