function s = toFixed(v, d)
%TOFIXED  Text of v with d decimals, as Number.prototype.toFixed in JavaScript:
%   a value exactly halfway rounds away from zero (printf rounds it to even),
%   negative zero prints without its sign, and from 1e21 up the text is
%   String(v).
if ~isfinite(v) || abs(v) >= 1e21, s = mns.jsnum(v); return; end
if v == 0, v = 0; end
a = abs(v);
s = sprintf('%.*f', d, a);
% the exact decimal expansion past the last kept digit: '5' then zeros is a tie
x = sprintf('%.*f', d + 40, a); tail = x(end-39:end);
if tail(1) == '5' && all(tail(2:end) == '0')
    s = sprintf('%.*f', d, (round(a*10^d - 0.5) + 1)/10^d);
end
if v < 0, s = ['-' s]; end
end
