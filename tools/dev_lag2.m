app = MNStudio('Visible', 'off');
t1 = tic;
while toc(t1) < 60
    pause(0.02); s = app.statusOf('single');
    if isempty(s.frac) && ~isempty(regexp(s.text, '^Solved', 'once')), break; end
end
pause(8);
t_ = timerfind('Name', 'MNStudioWarm'); if ~isempty(t_), fprintf('warm timer running: %s\n', t_.Running); end
w = app.ws('single');
profile on -timestamp
m = qa.LagMonitor; t1 = tic; w.solve();
while toc(t1) < 60
    pause(0.02); s = app.statusOf('single');
    if isempty(s.frac) && ~isempty(regexp(s.text, '^Solved', 'once')), break; end
end
pause(0.5); r = m.stop(); profile off
fprintf('warm solve %.2f s (%s); longest stall %.2f s\n', toc(t1), s.text, r.max);
p = profile('info'); ft = p.FunctionTable;
[~, o] = sort([ft.TotalTime], 'descend'); k = 0;
for i = o
    n = ft(i).FunctionName; if contains(n, {'dev_lag', 'LagMonitor'}), continue; end
    fprintf('%8.3f %7d  %s\n', ft(i).TotalTime, ft(i).NumCalls, n); k = k + 1; if k >= 40, break; end
end
delete(app);
