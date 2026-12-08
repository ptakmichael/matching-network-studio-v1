function dev_prof_client()
profile on -timestamp
t = tic; app = MNStudio('Visible', 'off', 'Position', [10 10 1600 1000]); tb = toc(t);
profile off; report('construction', tb);
waitSolved(app, tic);
pause(3); drawnow;
profile on
w = app.WS{1}; t = tic; w.solve(); waitSolved(app, t);
profile off; report('warm solve', toc(t));
delete(app);
end
function report(what, tt)
p = profile('info'); ft = p.FunctionTable;
[~, o] = sort([ft.TotalTime], 'descend');
fprintf('==== %s: %.2f s\n', what, tt);
k = 0;
for i = o
    n = ft(i).FunctionName;
    if contains(n, {'dev_prof', 'waitSolved'}), continue; end
    fprintf('%8.3f %7d  %s\n', ft(i).TotalTime, ft(i).NumCalls, n);
    k = k + 1; if k >= 45, break; end
end
end
function waitSolved(app, t)
while toc(t) < 90
    pause(0.05); drawnow;
    s = app.statusOf('single');
    if isempty(s.frac) && ~isempty(regexp(s.text, '^Solved', 'once')), break; end
end
end
