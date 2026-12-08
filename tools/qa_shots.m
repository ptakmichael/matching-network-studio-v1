function qa_shots()
%QA_SHOTS  Screenshots of every page, named as the web edition's in tests/qa/web,
%   into tests/qa/matlab, for the side-by-side comparison.
out = fullfile(pwd, 'tests', 'qa', 'matlab');
addpath(fullfile(pwd, 'tests'));
p = qa.cleanPrefs();
app = MNStudio('Position', [10 10 1600 1000]);
c = onCleanup(@() done(app, p));
waitFor(@() isempty(app.statusOf('single').frac) && startsWith(app.statusOf('single').text, 'Solved'), 120);
waitFor(@() ~isempty(app.S.single.geo), 60);
shot(app, out, 'single_networks');
app.showView('maps'); w = app.ws('single'); waitFor(@() ~w.views(2).view.busy(), 60); shot(app, out, 'single_maps');
app.showView('circuit'); shot(app, out, 'single_circuit');
app.showWs('set'); s = app.ws('set'); shot(app, out, 'set_initial');
s.F.mode.click('range'); s.makeRange(); s.design();
waitFor(@() ~s.busy() && ~isempty(app.S.set.limits), 180);
app.showWs('set', 'states'); shot(app, out, 'set_states');
app.showWs('set', 'designs'); shot(app, out, 'set_designs');
s.views(2).view.scrollTo('bottom'); shot(app, out, 'set_designs_low');
app.showWs('set', 'smith'); shot(app, out, 'set_smith');
app.showWs('set', 'circuit'); shot(app, out, 'set_circuit');
t = app.ws('tol'); app.showWs('tol'); waitFor(@() ~t.busy() && ~isempty(t.Res), 60); shot(app, out, 'tol_initial');
t.views(1).view.scrollTo('bottom'); shot(app, out, 'tol_low');
l = app.ws('limits'); app.showWs('limits');
waitFor(@() ~isempty(l.Base) && l.Base.n == app.gridN() && ~l.busy(), 120); shot(app, out, 'limits_initial');
end
function done(app, p)
delete(app);      % it saves its inputs as it closes: before they are put back
delete(p);
end
function shot(app, out, name)
app.flushRender(); drawnow; pause(1.2); app.flushRender(); drawnow; pause(0.3);
exportapp(app.Fig, fullfile(out, [name '.png']));
fprintf('%s\n', name);
end
function waitFor(cond, tmax)
t = tic; while ~cond() && toc(t) < tmax, pause(0.1); end
end
