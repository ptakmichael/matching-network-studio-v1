app = MNStudio('Visible', 'off'); t1 = tic;
while toc(t1) < 90, pause(0.1); s = app.statusOf('single'); if isempty(s.frac) && startsWith(s.text, 'Solved'), break; end, end
pause(8);
w = app.ws('limits');
for rep = 1:2
    if rep == 2, profile on; end
    if rep == 2, w.Base = []; end
    t = tic; app.showWs('limits');
    while toc(t) < 90
        pause(0.05);
        if ~isempty(w.Base) && w.Base.n == app.gridN() && ~w.busy(), break; end
    end
    app.flushRender(); drawnow;
    fprintf('limits page %d: %.2f s, status %s\n', rep, toc(t), app.statusOf('limits').text);
    if rep == 2, profile off; end
    app.showWs('single'); pause(1);
    % force a recompute next time
end
p = profile('info'); ft = p.FunctionTable; [~, o] = sort([ft.TotalTime], 'descend'); k = 0;
for i = o, n = ft(i).FunctionName; if contains(n, 'dev_prof'), continue; end
    fprintf('%8.3f %7d  %s\n', ft(i).TotalTime, ft(i).NumCalls, n); k = k + 1; if k >= 30, break; end, end
delete(app);
