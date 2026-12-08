function s = describe(X, kind)
%DESCRIBE  Network as 'Ls Cp ...' from the load.
c = cell(1, numel(X));
for k = 1:numel(X)
    if X(k) > 0, t = 'L'; else, t = 'C'; end
    if kind(k) == 1, p = 's'; else, p = 'p'; end
    c{k} = [t p];
end
s = strjoin(c, ' ');
end
