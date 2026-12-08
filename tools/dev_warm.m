app = MNStudio('Visible', 'off'); t1 = tic;
while toc(t1) < 40, pause(0.1); t_ = timerfind('Name', 'MNStudioWarm');
    if ~isempty(t_), fprintf('%.1f warm %s, tasks %d\n', toc(t1), t_.Running, t_.TasksExecuted); if strcmp(t_.Running, 'off'), break; end, end
end
delete(app);
