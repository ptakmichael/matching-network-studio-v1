function app = dev_tol()
%DEV_TOL  Tolerance workflow on a single-load network and on a load-set network.
app = dev_app('', 40);
out = fullfile(pwd, 'tests', 'qa', 'proto');
w = app.ws('tol');
t = tic; app.showWs('tol'); settle(app, w, 30); fprintf('single MC %.2f s: %s\n', toc(t), app.statusOf('tol').text);
exportapp(app.Fig, fullfile(out, 'tol_single.png'));
v = w.views(1).view; v.scrollTo('bottom'); pause(0.5); drawnow;
exportapp(app.Fig, fullfile(out, 'tol_single_low.png'));
f = v.exportCsv(fullfile(tempdir, 'mns_mc1.csv')); txt = fileread(f); disp(txt(1:min(300, end)));
s = app.ws('set'); app.showWs('set'); s.F.mode.click('range'); s.makeRange(); s.design(); settle(app, s, 60);
t = tic; w.open(app.S.set.active); settle(app, w, 30); fprintf('set MC %.2f s: %s\n', toc(t), app.statusOf('tol').text);
v.scrollTo('top'); pause(0.3);
exportapp(app.Fig, fullfile(out, 'tol_set.png'));
f = v.exportCsv(fullfile(tempdir, 'mns_mc2.csv')); txt = fileread(f); disp(txt(1:min(300, end)));
w.F.tol.Value = '5, 2, 3'; w.run(); disp(w.F.err.Text);
w.F.tol.Value = '5, 2'; w.run(); settle(app, w, 30); disp(app.statusOf('tol').text);
end
function settle(app, w, tmax)
t = tic;
while toc(t) < tmax
    pause(0.2); drawnow;
    if ~w.busy() && toc(t) > 0.6, break; end
end
app.flushRender(); drawnow; pause(0.8); drawnow;
end
