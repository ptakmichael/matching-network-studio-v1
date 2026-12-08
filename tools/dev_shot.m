function app = dev_shot(shot, ws, view, setup)
%DEV_SHOT  Start the app headless, solve, open a workflow and view, wait for
%   background work to finish, and save a screenshot to tests/qa/proto.
if nargin < 4, setup = []; end
app = dev_app('', 40);
app.showWs(ws, view);
if ~isempty(setup), setup(app); end
t = tic;
while toc(t) < 60
    pause(0.3); drawnow;
    if ~isBusy(app) && toc(t) > 1.5, break; end
end
app.flushRender(); drawnow; pause(1); drawnow;
fprintf('%s/%s ready after %.1f s\n', ws, view, toc(t));
exportapp(app.Fig, fullfile(pwd, 'tests', 'qa', 'proto', [shot '.png']));
end
function b = isBusy(app)
b = false;
for i = 1:numel(app.WS)
    w = app.WS{i};
    if isprop(w, 'Compute') && w.Compute.Busy, b = true; end
    if ismethod(w, 'busy') && w.busy(), b = true; end
    for k = 1:numel(w.views)
        if ismethod(w.views(k).view, 'busy') && w.views(k).view.busy(), b = true; end
    end
end
end
