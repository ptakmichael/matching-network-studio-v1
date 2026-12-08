app = MNStudio('Visible', 'off'); t1 = tic;
while toc(t1) < 60
    pause(0.05); s = app.statusOf('single');
    if isempty(s.frac) && ~isempty(regexp(s.text, '^Solved', 'once')), break; end
end
pause(5);
c = app.activeChart(); d = c.Data;
P = [0.1 0.2; -0.3 0.5; 0.6 -0.2; 0.95 0.1; 0.2 0.2];
tic; for k = 1:20, q = P(mod(k, 5) + 1, :); mns.fieldAt(d.problem, q(1), q(2)); end, fprintf('fieldAt %.1f ms\n', toc/20*1e3);
tic; for k = 1:20, q = P(mod(k, 5) + 1, :); c.hover(q(1), q(2)); end, fprintf('hover %.1f ms\n', toc/20*1e3);
tic; for k = 1:20, q = P(mod(k, 5) + 1, :); c.hover(q(1), q(2)); drawnow; end, fprintf('hover+drawnow %.1f ms\n', toc/20*1e3);
delete(app);
