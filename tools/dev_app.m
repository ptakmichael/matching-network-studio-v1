function app = dev_app(shot, waitS)
%DEV_APP  Start the application headless, wait, and save a screenshot.
if nargin < 2, waitS = 20; end
t = tic;
app = mns.ui.App('Visible', 'off', 'Position', [10 10 1600 1000]);
fprintf('started in %.2f s\n', toc(t));
t1 = tic;
while toc(t1) < waitS
    pause(0.25); drawnow;
    s = app.statusOf(app.Cur.ws);
    if isempty(s.frac) && toc(t1) > 2 && ~isempty(regexp(s.text, '^Solved|in ', 'once')), break; end
end
fprintf('status: %s (%.1f s)\n', app.statusOf(app.Cur.ws).text, toc(t1));
app.flushRender(); drawnow; pause(1); drawnow;
if nargin > 0 && ~isempty(shot)
    exportapp(app.Fig, fullfile(pwd, 'tests', 'qa', 'proto', [shot '.png']));
end
end
