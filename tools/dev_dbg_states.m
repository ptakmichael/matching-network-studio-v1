app = dev_app('', 40);
app.showWs('set', 'states'); drawnow; pause(1);
app.flushRender(); drawnow; pause(0.6); 
exportapp(app.Fig, fullfile(tempdir, 'x.png'));
w = app.ws('set'); w.F.mode.click('range'); w.makeRange();
for k = 1:6, pause(0.3); drawnow; end
app.flushRender(); drawnow; pause(1);
a = findobj(app.Fig, 'Type', 'axes'); a = a(arrayfun(@(q) contains(q.Title.String, 'R-X'), a));
fprintf('after: %s\n', mat2str(round(getpixelposition(a, true))));
pause(3); drawnow; fprintf('later: %s\n', mat2str(round(getpixelposition(a, true))));
a.OuterPosition = [0 0 1 1]; drawnow; pause(0.5); fprintf('reset outer: %s\n', mat2str(round(getpixelposition(a, true))));
p = a.Parent; p.Position = p.Position + [0 0 0 -1]; drawnow; pause(0.5); fprintf('nudge: %s %s\n', mat2str(round(getpixelposition(a, true))), mat2str(getpixelposition(p)));
