function dev_start(warmIt)
% time from launch to a usable window and to the first solved problem
t = tic;
if warmIt, app = MNStudio('Visible', 'off', 'Position', [10 10 1600 1000]);
else, app = mns.ui.App('Visible', 'off', 'Position', [10 10 1600 1000]); end
fprintf('window built %.2f s\n', toc(t));
while toc(t) < 60
    pause(0.05); drawnow;
    s = app.statusOf(app.Cur.ws);
    if isempty(s.frac) && ~isempty(regexp(s.text, '^Solved|in ', 'once')), break; end
end
fprintf('first result %.2f s: %s\n', toc(t), s.text);
% then the Limits map, cold
t = tic; app.showWs('limits');
while toc(t) < 60
    pause(0.05); drawnow;
    s = app.statusOf('limits');
    if isempty(s.frac) && ~isempty(regexp(s.text, 'loads in', 'once')) && ~isempty(regexp(s.text, '32,761', 'once')), break; end
end
fprintf('limits %.2f s: %s\n', toc(t), s.text);
delete(app);
end
