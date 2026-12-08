function v = setLimits(S, Zs, QL, QC, progress)
%SETLIMITS  Best efficiency at each state with a network tuned to that state:
%   the closed-form limit of mn_robust_limits, at every state.
if nargin < 5, progress = []; end
v = zeros(S.n, 1);
for i = 1:S.n
    o = mns.zopt([S.R(i), S.X(i)], Zs, QL, QC); v(i) = o.eta_tot;
    if ~isempty(progress) && mod(i - 1, 16) == 0, progress((i - 1)/S.n); end
end
end
