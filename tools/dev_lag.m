% the interface's responsiveness through start-up and a warm solve
t = tic; app = MNStudio('Visible', 'off'); tb = toc(t);
m = qa.LagMonitor; t1 = tic;
while toc(t1) < 60
    pause(0.02); s = app.statusOf('single');
    if isempty(s.frac) && ~isempty(regexp(s.text, '^Solved', 'once')), break; end
end
ts = toc(t1);
pause(6);                      % the warm-up steps after the first solve
r = m.stop();
fprintf('window %.2f s, solved %.2f s later (%s); MATLAB thread: longest stall %.2f s, p99 %.2f s, %d stalls > 0.25 s\n', tb, ts, s.text, r.max, r.p99, r.over);
[~, i] = sort(r.log(:, 2), 'descend'); disp(r.log(i(1:min(8, end)), :));
w = app.ws('single');
m = qa.LagMonitor; t1 = tic; w.solve();
while toc(t1) < 60
    pause(0.02); s = app.statusOf('single');
    if isempty(s.frac) && ~isempty(regexp(s.text, '^Solved', 'once')), break; end
end
pause(0.5); r = m.stop();
fprintf('warm solve %.2f s (%s); longest stall %.2f s, p99 %.2f s, %d stalls > 0.25 s\n', toc(t1), s.text, r.max, r.p99, r.over);
[~, i] = sort(r.log(:, 2), 'descend'); disp(r.log(i(1:min(8, end)), :));
delete(app);
