function solvePart(post, p, what, k)
%SOLVEPART  Background job: one part of the Single load solve. what is
%   'closed' (the closed forms) or one search of mns.designPlan, the k-th; the
%   searches run side by side and the page puts the networks back in order.
if ischar(what)
    mns.validateProblem(p);
    post('closed', mns.closedForm(p));
else
    post('net1', struct('k', k, 'net', mns.designOne(p, what)));
end
end
