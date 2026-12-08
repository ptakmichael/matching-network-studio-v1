function v = setLimits(S, Zs, QL, QC, progress)
%SETLIMITS  Best efficiency at each state with a network tuned to that state:
%   the closed-form limit of mn_robust_limits, at every state. Solved with
%   mns.zoptMany, in blocks so progress can be reported.
if nargin < 5, progress = []; end
v = zeros(S.n, 1); B = 512;
for i0 = 1:B:S.n
    i = i0:min(S.n, i0 + B - 1);
    if ~isempty(progress), progress((i0 - 1)/S.n); end
    o = mns.zoptMany(S.R(i), S.X(i), Zs, QL, QC); v(i) = o.eta_tot;
end
end
