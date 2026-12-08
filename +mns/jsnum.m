function s = jsnum(x)
%JSNUM  Shortest round-trip decimal text of a double, as JavaScript String(x).
if isnan(x), s = 'NaN'; return; end
if isinf(x), if x > 0, s = 'Infinity'; else, s = '-Infinity'; end, return; end
if x == 0, s = '0'; return; end
for p = 1:17
    t = sprintf('%.*e', p-1, x);
    if str2double(t) == x, break; end
end
m = regexp(t, '^(?<neg>-?)(?<d1>\d)\.?(?<dr>\d*)e(?<ex>[+-]\d+)$', 'names', 'once');
neg = m.neg; dig = [m.d1 m.dr]; dig = regexprep(dig, '0+$', ''); if isempty(dig), dig = '0'; end
k = str2double(m.ex) + 1;              % decimal point after k digits
nd = numel(dig);
if k >= 1 && k <= 21
    if nd <= k, s = [dig repmat('0', 1, k - nd)];
    else, s = [dig(1:k) '.' dig(k+1:end)]; end
elseif k <= 0 && k > -6
    s = ['0.' repmat('0', 1, -k) dig];
else
    e = k - 1;
    if nd == 1, mant = dig; else, mant = [dig(1) '.' dig(2:end)]; end
    if e >= 0, s = sprintf('%se+%d', mant, e); else, s = sprintf('%se%d', mant, e); end
end
s = [neg s];
end
