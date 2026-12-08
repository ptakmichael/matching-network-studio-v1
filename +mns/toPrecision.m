function v = toPrecision(x, p)
%TOPRECISION  Round to p significant digits, as +x.toPrecision(p) in JavaScript.
if ~isfinite(x) || x == 0, v = x; return; end
v = str2double(sprintf('%.*e', p-1, x));
end
