function solve(post, p)
%SOLVE  Background job: closed forms, then every ladder as it is found.
mns.validateProblem(p);
post('closed', mns.closedForm(p));
nets = mns.designs(p, @(d, f) post('net', struct('net', d, 'frac', f)));
post('netsDone', numel(nets));
end
