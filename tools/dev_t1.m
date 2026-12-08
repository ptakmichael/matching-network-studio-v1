for k = 1:3
    t = tic; app = MNStudio('Visible', 'off'); tb = toc(t);
    t1 = tic;
    while toc(t1) < 60
        pause(0.05); drawnow; s = app.statusOf('single');
        if isempty(s.frac) && ~isempty(regexp(s.text, '^Solved', 'once')), break; end
    end
    fprintf('launch %d: window drawn %.2f s, solved %.2f s after (%s)\n', k, tb, toc(t1), s.text);
    pause(4); delete(app);
end
