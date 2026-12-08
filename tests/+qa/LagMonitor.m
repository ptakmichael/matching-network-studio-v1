classdef LagMonitor < handle
    %LAGMONITOR  How long the MATLAB thread, which runs the interface, is busy
    %   without a break. A timer asks to run every 50 ms; it can run only when
    %   the thread is free, so each delay past 50 ms is a time the window could
    %   not respond to the user.
    %
    %   m = qa.LagMonitor; ... ; r = m.stop() gives r.max (s), r.p99, r.over
    %   (number of stalls above 0.25 s) and r.log ([time, lag] rows).

    properties
        T
        Last = []
        Log = zeros(0, 2)
        T0
    end
    properties (Constant)
        PERIOD = 0.05
    end

    methods
        function m = LagMonitor()
            m.T0 = tic;
            m.T = timer('Period', m.PERIOD, 'ExecutionMode', 'fixedSpacing', 'BusyMode', 'queue', ...
                'Name', 'qaLag', 'TimerFcn', @(~, ~) m.tick());
            start(m.T);
        end
        function tick(m)
            now_ = toc(m.T0);
            if ~isempty(m.Last), m.Log(end+1, :) = [now_, max(0, now_ - m.Last - m.PERIOD)]; end
            m.Last = now_;
        end
        function r = stop(m)
            if isvalid(m.T), stop(m.T); delete(m.T); end
            L = m.Log(:, 2);
            if isempty(L), L = 0; end
            r = struct('max', max(L), 'p99', prctile(L, 99), 'over', nnz(L > 0.25), 'log', m.Log);
        end
        function delete(m)
            if ~isempty(m.T) && isvalid(m.T), stop(m.T); delete(m.T); end
        end
    end
end
