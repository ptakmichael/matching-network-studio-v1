function s = fmtG(v, p)
%FMTG  C %g formatting.
if nargin < 2, p = 6; end
if v == 0, s = '0'; return; end
if ~isfinite(v), s = mns.jsnum(v); return; end
s = sprintf('%.*g', p, v);
end
