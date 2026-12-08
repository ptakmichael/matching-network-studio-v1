function app = dev_set()
%DEV_SET  Load set workflow: a range set, every method, a screenshot of each view.
app = dev_app('', 40);
out = fullfile(pwd, 'tests', 'qa', 'proto');
app.showWs('set', 'states'); settle(app, 1);
exportapp(app.Fig, fullfile(out, 'set0.png'));
w = app.ws('set');
w.F.mode.click('range'); w.makeRange(); settle(app, 1);
exportapp(app.Fig, fullfile(out, 'set1.png'));
t = tic; w.design(); settle(app, 120); fprintf('designed in %.1f s\n', toc(t));
for v = {'states', 'designs', 'smith', 'circuit'}
    app.showWs('set', v{1}); settle(app, 2);
    exportapp(app.Fig, fullfile(out, ['set_' v{1} '.png']));
    for a = findobj(app.Fig, 'Type', 'axes')', if strcmp(a.Visible, 'on') && ~isempty(a.Title.String), fprintf('%s: %s\n', a.Title.String, mat2str(round(getpixelposition(a, true)))); end, end
end
app.showWs('set', 'designs'); w.views(2).view.scrollTo('bottom'); settle(app, 1);
exportapp(app.Fig, fullfile(out, 'set_designs_low.png'));
v1 = w.views(1).view; v1.Col.Value = '__eta'; app.showWs('set', 'states'); app.invalidate('set'); settle(app, 2);
exportapp(app.Fig, fullfile(out, 'set_states_eta.png'));
d = w.views(2).view; d.exportCsv(fullfile(tempdir, 'mns_set.csv'));
txt = fileread(fullfile(tempdir, 'mns_set.csv')); disp(txt(1:min(400, end)));
end
function settle(app, tmax)
t = tic;
while toc(t) < tmax
    pause(0.3); drawnow;
    if ~app.ws('set').busy() && toc(t) > 0.8, break; end
end
app.flushRender(); drawnow; pause(0.6); drawnow;
end
