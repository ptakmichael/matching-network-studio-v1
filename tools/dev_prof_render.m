function dev_prof_render()
app = dev_app('', 40);
for k = 1:3
    app.invalidate('single'); t = tic; app.flushRender(); t1 = toc(t); drawnow; fprintf('render %.0f ms + drawnow %.0f ms\n', 1000*t1, 1000*(toc(t) - t1));
end
profile on;
app.invalidate('single'); app.flushRender(); drawnow;
profile off; s = profile('info'); F = s.FunctionTable;
[~, o] = sort([F.TotalTime], 'descend');
for i = o(1:40), fprintf('%8.1f ms %8.1f self %6d  %s\n', 1000*F(i).TotalTime, 1000*(F(i).TotalTime - sum([F(i).Children.TotalTime])), F(i).NumCalls, F(i).FunctionName); end
end
