function s = toPrecisionStr(x, p)
%TOPRECISIONSTR  Text of x with p significant digits, as
%   Number.prototype.toPrecision in JavaScript: exponential form when the
%   exponent is below -6 or at least p, and a value exactly halfway
%   rounds away from zero.
if ~isfinite(x), s = mns.jsnum(x); return; end
if x == 0
    if p > 1, s = ['0.' repmat('0', 1, p - 1)]; else, s = '0'; end
    return;
end
neg = x < 0; x = abs(x);
t = sprintf('%.*e', p - 1, x);
% an exact tie at the last kept digit: printf rounded it to even
u = sprintf('%.*e', p + 39, x); m = regexp(u, '^(\d)\.?(\d*)e', 'tokens', 'once'); all_ = [m{1} m{2}];
tail = all_(p+1:end);
if tail(1) == '5' && all(tail(2:end) == '0')
    e0 = str2double(regexp(u, 'e([+-]\d+)$', 'tokens', 'once'));
    k = str2double(all_(1:p)) + 1;                  % the kept digits, rounded up
    t = sprintf('%.*e', p - 1, k*10^(e0 - p + 1));
end
m = regexp(t, '^(\d)\.?(\d*)e([+-]\d+)$', 'tokens', 'once');
dig = [m{1} m{2}]; e = str2double(m{3});
if e < -6 || e >= p
    if p == 1, mant = dig; else, mant = [dig(1) '.' dig(2:end)]; end
    if e >= 0, s = sprintf('%se+%d', mant, e); else, s = sprintf('%se-%d', mant, -e); end
elseif e >= 0
    if p > e + 1, s = [dig(1:e+1) '.' dig(e+2:end)]; else, s = dig; end
else
    s = ['0.' repmat('0', 1, -e - 1) dig];
end
if neg, s = ['-' s]; end
end
