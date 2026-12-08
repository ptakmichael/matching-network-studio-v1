classdef SingleWs < handle
    %SINGLEWS  Single load: one Z_L, every ladder order and topology, and the
    %   views of the chosen network (port of ws_single.js).

    properties
        id = 'single'
        label = 'Single load'
        hint = 'Design networks for one load impedance'
        views
        App
        Compute
        GeoJob
    end
    properties (SetAccess = private)
        F = struct()            % side panel components (tests drive them)
    end
    properties (Access = private)
        List                    % the networks found
        T0 = 0
        Burst = false           % networks arriving together: the list is drawn after the last
        Order = struct('n', 0, 'got', {{}}, 'have', [], 'next', 0, 'closed', false)   % networks put back in plan order
    end

    methods
        function w = SingleWs(app)
            w.App = app;
            w.Compute = mns.ui.JobGroup; w.GeoJob = mns.ui.Jobs;
            w.views = struct('id', {'design', 'maps', 'circuit'}, 'label', {'Networks', 'Efficiency maps', 'Circuit'}, ...
                'view', {mns.ui.DesignView(app), mns.ui.MapsView(app), mns.ui.CircuitView(app, @() app.S.single.active, 'single')});
        end

        function buildSide(w, g)
            W = mns.ui.W; app = w.App; O = char(937);
            W.h2(g, 'Load impedance, Z<sub>L</sub>');
            r = W.grid(g, {'fit'}, {'1x', '1x'}, 'ColumnSpacing', 8);
            [~, w.F.zlr] = W.field(r, ['R (' O ')'], app.stored('zlr'));
            [~, w.F.zlx] = W.field(r, ['X (' O ')'], app.stored('zlx'));
            app.envFields(g, 'single');
            W.h2(g, 'Network');
            r = W.grid(g, {'fit'}, {76, '1x'}, 'ColumnSpacing', 8);
            [~, w.F.n] = W.field(r, 'Order N', app.stored('n'));
            [~, w.F.topo] = W.select(r, 'Topology', {'All', 'Low-pass', 'High-pass', 'Unconstrained'}, ...
                {'all', 'lowpass', 'highpass', 'free'}, app.stored('topo'));
            w.F.solve = W.primary(g, 'Solve', @() w.solve()); 
            w.F.stale = W.label(g, 'Inputs changed since this solve. Solve again to update.', 'FontSize', 13.5, ...
                'FontColor', mns.ui.Theme.WARN, 'BackgroundColor', mns.ui.Theme.WARNBG, 'Visible', 'off');
            w.F.err = W.label(g, '', 'FontSize', 14, 'FontColor', mns.ui.Theme.BAD);
            W.h2(g, 'Networks');
            w.F.none = W.lab(g, 'No results.');
            w.List = mns.ui.ItemList(g, @(k) w.pick(k));
            keys = {'zlr', 'zlx', 'n'};
            for k = 1:numel(keys)
                f = w.F.(keys{k}); key = keys{k};
                f.ValueChangingFcn = @(~, e) w.edited(key, e.Value);
                f.ValueChangedFcn = @(s, ~) w.edited(key, s.Value);
            end
            w.F.topo.ValueChangedFcn = @(s, ~) w.edited('topo', s.Value);
        end

        function sideReady(w)
            % after the side panel's rows are set: nothing to warn about yet
            w.staleNote(); w.setErr('');
        end
        function envChanged(w), w.staleNote(); end
        function gridChanged(w)
            w.runGeo(); w.App.invalidate('single:maps');
        end
        function cancel(w)
            w.Compute.cancel(); w.GeoJob.cancel();
        end
        function start(w), w.solve(); end

        function solveFor(w, ZL)
            % solve for a given load, from another workflow
            app = w.App;
            app.store('zlr', mns.jsnum(mns.toPrecision(ZL(1), 7))); app.store('zlx', mns.jsnum(mns.toPrecision(ZL(2), 7)));
            w.F.zlr.Value = app.stored('zlr'); w.F.zlx.Value = app.stored('zlx');
            app.showWs('single', 'design');
            w.solve();
        end

        function solve(w)
            app = w.App; w.setErr('');
            try
                zl = [str2double(app.stored('zlr')), str2double(app.stored('zlx'))];
                if ~all(isfinite(zl)), error('mns:input', 'Enter a number for the load impedance.'); end
                if ~(zl(1) > 0), error('mns:input', 'Load resistance must be above 0 %s.', char(937)); end
                p = app.readEnv(); p.ZL = zl; p.N = char(string(app.stored('n'))); p.topo = app.stored('topo');
                mns.nrange(p.N);
            catch e
                w.setErr(e.message); return;
            end
            w.Compute.cancel(true); w.GeoJob.cancel(true);
            app.S.single = struct('p', p, 'closed', [], 'nets', [], 'geo', [], 'geoLevels', [], 'active', [], 'key', w.inputKey());
            w.staleNote();
            app.status('single', 'Solving', 0);
            app.invalidate('single');
            w.renderNets();
            w.T0 = tic;
            w.runGeo();
            % the closed forms and every ladder search side by side on the pool,
            % the largest searches first; the networks are shown in the plan's order
            T = mns.designPlan(p); n = numel(T);
            w.Order = struct('n', n, 'got', {cell(1, n)}, 'have', false(1, n), 'next', 1, 'closed', false);
            cost = arrayfun(@(t) t.N + 0.5*strcmp(t.topo, 'free'), T);
            [~, q] = sort(cost, 'descend');
            args = [{{p, 'closed', 0}}, arrayfun(@(k) {p, T(k), k}, q, 'UniformOutput', false)];
            w.Compute.run(@mns.ui.work.solvePart, args, @(t, d, ~) w.onPart(t, d, p));
        end
        function onPart(w, type, d, p)
            % a part of the solve: closed forms first, then the networks in order
            o = w.Order;
            switch type
                case 'closed'
                    w.onSolve('closed', d, p); o.closed = true;
                case 'net1'
                    o.got{d.k} = d.net; o.have(d.k) = true;
                case 'error'
                    w.Compute.cancel(true); w.onSolve('error', d, p); return;
                case 'cancelled'
                    w.onSolve('cancelled', [], p); return;
                case 'done'
                    w.onSolve('end', [], p); return;
                otherwise
                    return;
            end
            % the networks now in order, as one burst: the list is drawn once
            any_ = false; w.Burst = true; was = o.next > o.n;
            while o.closed && o.next <= o.n && o.have(o.next)
                k = o.next; o.next = k + 1; w.Order = o;
                if ~isempty(o.got{k}), w.onSolve('net', struct('net', o.got{k}, 'frac', k/o.n), p); any_ = true; end
                o = w.Order;
            end
            w.Burst = false; w.Order = o;
            if any_, w.renderNets(); end
            if o.next > o.n && ~was, w.onSolve('netsDone', [], p); end
        end

        function activate(w, net)
            if isempty(net), return; end
            w.App.S.single.active = net;
            w.renderNets();
            w.App.invalidate('single');
        end
    end

    methods (Access = private)
        function k = inputKey(w)
            app = w.App;
            k = strjoin([{app.envKey()}, cellfun(@(q) strtrim(char(string(app.stored(q)))), {'zlr', 'zlx', 'n', 'topo'}, 'UniformOutput', false)], '|');
        end
        function edited(w, key, v)
            w.App.store(key, v); w.staleNote();
        end
        function staleNote(w)
            s = w.App.S.single;
            mns.ui.W.show(w.F.stale, ~isempty(s.p) && ~strcmp(s.key, w.inputKey()));
        end

        function onSolve(w, type, d, p)
            app = w.App;
            switch type
                case 'closed'
                    app.S.single.closed = d; app.invalidate('single:design', 'single:maps');
                case 'net'
                    n = w.decorate(d.net, p);
                    if isempty(app.S.single.nets), app.S.single.nets = n; else, app.S.single.nets(end+1) = n; end
                    % a higher order must beat the incumbent by a real margin to be preferred
                    a = app.S.single.active;
                    if isempty(a) || n.eta_tot > a.eta_tot + 1e-5, app.S.single.active = n; end
                    app.status('single', sprintf('Solving networks, %d %%', round(100*d.frac)), 0.8*d.frac);
                    if ~w.Burst, w.renderNets(); end
                    app.invalidate('single:design');
                case 'netsDone'
                    w.activate(app.S.single.active);
                case 'end'
                    app.status('single', sprintf('Solved in %.1f s', toc(w.T0)));
                    app.idle();
                case 'error'
                    w.setErr(d); app.status('single', 'Stopped');
                case 'cancelled'
                    app.status('single', 'Cancelled');
            end
        end

        function runGeo(w)
            % the Dijkstra solution on the chosen grid, then the other grids
            app = w.App; s = app.S.single;
            if isempty(s.p), return; end
            w.GeoJob.cancel(true);
            app.S.single.geo = []; app.S.single.geoLevels = [];
            p = s.p; p.grid = app.gridN();
            app.invalidate('single:design');
            w.GeoJob.run(@mns.ui.work.geo, {p}, @(t, d) w.onGeo(t, d));
        end
        function onGeo(w, type, d)
            app = w.App;
            switch type
                case 'geoLevel'
                    if isempty(app.S.single.geoLevels), app.S.single.geoLevels = d; else, app.S.single.geoLevels(end+1) = d; end
                    app.invalidate('single:design');
                case 'geo'
                    app.S.single.geo = d; app.invalidate('single:design');
            end
        end

        function n = decorate(~, net, p)
            n = net;
            n.p = p; n.group = 'single'; n.method = ''; n.method_name = '';
            n.id = sprintf('s%d%s', net.N_req, net.topo);
            n.name = sprintf('N = %d, %s', net.N_req, mns.topoName(net.topo));
            n.score = [];
        end

        function renderNets(w)
            % the list keeps its items; only text and colors change
            s = w.App.S.single; nets = s.nets; n = numel(nets);
            mns.ui.W.show(w.F.none, n == 0);
            names = cell(1, n); vals = names; descs = names; act = 0;
            for k = 1:n
                q = nets(k); names{k} = q.name; vals{k} = [mns.ui.W.pc(q.eta_tot) ' %']; descs{k} = q.desc;
                if ~isempty(s.active) && strcmp(s.active.id, q.id), act = k; end
            end
            w.List.set(names, vals, descs, act);
        end
        function setErr(w, msg)
            % (public through sideReady; shown only with a message)
            w.F.err.Text = msg; mns.ui.W.show(w.F.err, ~isempty(msg));
        end
        function pick(w, k)
            nets = w.App.S.single.nets;
            if k <= numel(nets), w.activate(nets(k)); end
        end
    end

end
