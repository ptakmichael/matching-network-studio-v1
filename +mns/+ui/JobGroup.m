classdef JobGroup < handle
    %JOBGROUP  Several background jobs that make one result, such as the rows of
    %   one map split across the pool (the web edition's worker pool).
    %
    %   g.run(fcn, argsList, cb) cancels the jobs still running and starts
    %   fcn(post, argsList{i}{:}) for each i on the background pool. cb(type,
    %   data, i) receives each message on the MATLAB thread; cb('end', [], i)
    %   follows each job, and cb('done', [], 0) follows the last. An error
    %   gives cb('error', message, i), and cancel() gives cb('cancelled', [], 0).
    %   Messages of a replaced or cancelled group never arrive.

    properties (SetAccess = private)
        Futures = parallel.FevalFuture.empty
        Busy = false
        Left = 0
    end
    properties (Access = private)
        Gen = 0
        Cb = []
        Queue
    end

    methods
        function run(obj, fcn, argsList, cb)
            obj.cancel(true);
            obj.Gen = obj.Gen + 1; g = obj.Gen;
            obj.Cb = cb;
            obj.Queue = parallel.pool.DataQueue;
            afterEach(obj.Queue, @(m) obj.deliver(g, m));
            obj.Busy = true; obj.Left = numel(argsList);
            pool = backgroundPool;
            F = parallel.FevalFuture.empty;
            for i = 1:numel(argsList)
                F(i) = parfeval(pool, @mns.ui.JobGroup.wrap, 0, fcn, argsList{i}, obj.Queue, i);
            end
            obj.Futures = F;
        end
        function cancel(obj, silent)
            % cancel(obj) also tells the callback, cb('cancelled', [], 0), if
            % jobs were running; cancel(obj, true) does not
            if ~isempty(obj.Futures), cancel(obj.Futures); end
            obj.Futures = parallel.FevalFuture.empty;
            wasBusy = obj.Busy;
            obj.Gen = obj.Gen + 1; obj.Busy = false; obj.Left = 0;
            if wasBusy && ~(nargin > 1 && silent) && ~isempty(obj.Cb)
                cb = obj.Cb; cb('cancelled', [], 0);
            end
        end
        function delete(obj)
            if ~isempty(obj.Futures), cancel(obj.Futures); end
        end
    end

    methods (Access = private)
        function deliver(obj, g, m)
            if g ~= obj.Gen, return; end
            try
                obj.Cb(m.type, m.data, m.i);
                if any(strcmp(m.type, {'end', 'error'}))
                    obj.Left = obj.Left - 1;
                    if obj.Left == 0 && g == obj.Gen
                        obj.Busy = false; obj.Cb('done', [], 0);
                    end
                end
            catch e
                fprintf(2, 'MN Studio: %s\n%s\n', e.message, getReport(e, 'basic'));
            end
        end
    end

    methods (Static)
        function wrap(fcn, args, q, i)
            post = @(type, data) send(q, struct('type', type, 'data', data, 'i', i));
            try
                fcn(post, args{:});
                send(q, struct('type', 'end', 'data', [], 'i', i));
            catch e
                send(q, struct('type', 'error', 'data', e.message, 'i', i));
            end
        end
    end
end
