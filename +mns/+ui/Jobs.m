classdef Jobs < handle
    %JOBS  One background job at a time, like one Web Worker of the web edition.
    %   run(fcn, args, cb) cancels any running job and starts fcn(post, args{:})
    %   on the background pool. post(type, data) streams a message back; cb(type,
    %   data) receives it on the MATLAB thread when the interface is idle. After
    %   fcn returns cb('end', []) follows; an error gives cb('error', message), a
    %   cancel cb('cancelled', []). Messages of a cancelled job never arrive.

    properties (SetAccess = private)
        Future = parallel.FevalFuture.empty
        Busy = false
        Log = zeros(0, 3)        % [sent on worker, delivered, handled] per message, posix seconds
        LogTypes = {}
    end
    properties (Access = private)
        Gen = 0
        Cb = []
        Queue
    end

    methods
        function id = run(obj, fcn, args, cb)
            obj.cancel(true);
            obj.Gen = obj.Gen + 1; g = obj.Gen;
            obj.Cb = cb;
            obj.Queue = parallel.pool.DataQueue;
            afterEach(obj.Queue, @(m) obj.deliver(g, m));
            obj.Busy = true;
            obj.Future = parfeval(backgroundPool, @mns.ui.Jobs.wrap, 0, fcn, args, obj.Queue);
            id = g;
        end
        function cancel(obj, silent)
            if obj.Busy && ~isempty(obj.Future)
                cancel(obj.Future);
            end
            wasBusy = obj.Busy;
            obj.Gen = obj.Gen + 1; obj.Busy = false;
            if wasBusy && ~(nargin > 1 && silent) && ~isempty(obj.Cb)
                cb = obj.Cb; cb('cancelled', []);
            end
        end
        function delete(obj)
            if ~isempty(obj.Future), cancel(obj.Future); end
        end
    end

    methods (Access = private)
        function deliver(obj, g, m)
            if g ~= obj.Gen, return; end        % from a job already replaced or cancelled
            t1 = posixtime(datetime('now'));
            if any(strcmp(m.type, {'end', 'error'})), obj.Busy = false; end
            try
                obj.Cb(m.type, m.data);
            catch e
                % a failure in the interface must not stop later messages
                fprintf(2, 'MN Studio: %s\n%s\n', e.message, getReport(e, 'basic'));
            end
            obj.Log(end+1, :) = [m.t, t1, posixtime(datetime('now'))]; obj.LogTypes{end+1} = m.type;
        end
    end

    methods (Static)
        function wrap(fcn, args, q)
            post = @(type, data) send(q, struct('type', type, 'data', data, 't', posixtime(datetime('now'))));
            try
                fcn(post, args{:});
                send(q, struct('type', 'end', 'data', [], 't', posixtime(datetime('now'))));
            catch e
                send(q, struct('type', 'error', 'data', e.message, 't', posixtime(datetime('now'))));
            end
        end
    end
end
