function s = eng(v, unit, sig)
%ENG  Engineering notation (port of mn_eng / core.js eng).
if nargin < 2, unit = ''; end
if nargin < 3, sig = 4; end
if ~isfinite(v), s = strtrim([mns.jsnum(v) ' ' unit]); return; end
if v == 0, s = strtrim(['0 ' unit]); return; end
pre = {'a', 'f', 'p', 'n', char(181), 'm', '', 'k', 'M', 'G', 'T'};
e3 = floor(log10(abs(v))/3);
if strcmp(unit, char(937)), e3 = max(e3, 0); end
if e3 < -6 || e3 > 4
    s = strtrim([mns.private_toExp(v, max(sig-1, 1)) ' ' unit]); return;
end
m = v/10^(3*e3);
s = strtrim([mns.jsnum(mns.toPrecision(m, sig)) ' ' pre{e3+7} unit]);
end
