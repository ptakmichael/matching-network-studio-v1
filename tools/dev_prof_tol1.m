profile on;
app = dev_app('', 40);
w = app.ws('tol'); v = w.views(1).view;
app.showWs('tol');
t = tic; while w.busy() && toc(t) < 30 && isempty(w.Res), pause(0.01); end
profile off;
s = profile('info'); [~, i] = sort([s.FunctionTable.TotalTime], 'descend');
for k = i(1:40), fprintf('%-70s %.3f %d\n', s.FunctionTable(k).FunctionName(1:min(end,70)), s.FunctionTable(k).TotalTime, s.FunctionTable(k).NumCalls); end
