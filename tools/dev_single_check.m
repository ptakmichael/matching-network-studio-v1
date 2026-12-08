function dev_single_check()
% the networks the page shows, after the parallel solve, against mns.designs
t = tic;
app = MNStudio('Visible', 'off', 'Position', [10 10 1600 1000]);
fprintf('window built %.2f s\n', toc(t));
waitSolved(app, t);
for rep = 1:2
    w = app.WS{1}; t = tic; w.solve(); waitSolved(app, t);
end
p = app.S.single.p;
ref = mns.designs(p);
got = app.S.single.nets;
same = numel(ref) == numel(got);
for i = 1:min(numel(ref), numel(got))
    same = same && isequal(ref(i).X, got(i).X) && isequal(ref(i).kind, got(i).kind) && ref(i).eta_tot == got(i).eta_tot;
end
fprintf('%d networks, identical to mns.designs: %d; active %s\n', numel(got), same, app.S.single.active.key);
delete(app);
end
function waitSolved(app, t)
while toc(t) < 90
    pause(0.05); drawnow;
    s = app.statusOf('single');
    if isempty(s.frac) && ~isempty(regexp(s.text, '^Solved', 'once')), break; end
end
fprintf('first result %.2f s: %s\n', toc(t), s.text);
end
