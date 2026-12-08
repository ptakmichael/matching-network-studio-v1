app = dev_app('', 40);
w = app.ws('tol'); v = w.views(1).view;
t = tic; app.showWs('tol'); fprintf('showWs %.2f s\n', toc(t));
t = tic; while w.busy() && toc(t) < 30, pause(0.05); end; fprintf('job done after %.2f s: %s\n', toc(t), app.statusOf('tol').text);
L = w.Compute.Log; disp(L - L(1, 1));
for k = 1:2, t = tic; v.Drawn = []; v.plots(); drawnow; fprintf('plots %.3f s\n', toc(t)); end
profile on; v.plots(); drawnow; profile off; s = profile('info'); [~, i] = sort([s.FunctionTable.TotalTime], 'descend');
for k = i(1:25), fprintf('%-60s %.3f %d\n', s.FunctionTable(k).FunctionName, s.FunctionTable(k).TotalTime, s.FunctionTable(k).NumCalls); end
