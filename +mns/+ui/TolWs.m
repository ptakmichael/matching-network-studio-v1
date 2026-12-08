classdef TolWs < handle
    %TOLWS  Tolerance: Monte Carlo of component tolerance on one network, chosen
    %   from either design workflow (port of ws_tol.js).

    properties
        id = 'tol'
        label = 'Tolerance'
        hint = 'Monte Carlo of component tolerance on a designed network'
        views
        App
        Compute
        F = struct()            % side panel controls (tests drive them)
        Res = []                % the last result: res, sw, scope, net, o
    end
    properties (Access = private)
        Stale = true; SeenKey = ''; ScopeFor = ''; T0 = 0
    end

    methods
        function w = TolWs(app)
            w.App = app; w.Compute = mns.ui.Jobs;
            w.views = struct('id', {'mc'}, 'label', {'Monte Carlo'}, 'view', {mns.ui.TolView(w)});
        end

        function buildSide(w, g)
            W = mns.ui.W;
            W.h2(g, 'Network');
            [~, w.F.net] = W.select(g, 'Designed network', {'No designed networks'}, {''}, '');
            w.F.net.ValueChangedFcn = @(s, ~) w.netPicked(s.Value);
            [~, w.F.scope] = W.select(g, 'Loads', {'Its own load', 'Every load state of the set'}, {'single', 'set'}, 'single');
            w.F.scope.ValueChangedFcn = @(~, ~) w.rerun();
            w.F.from = W.note(g, '');
            W.h2(g, 'Tolerance');
            r = W.grid(g, {'fit'}, {'1x', '1x'}, 'ColumnSpacing', 8);
            [~, w.F.tol] = W.field(r, ['Tolerance ' char(177) ' (%)'], '5');
            [~, w.F.n] = W.field(r, 'Draws', '5000');
            r = W.grid(g, {'fit'}, {'1x', '1x'}, 'ColumnSpacing', 8);
            [~, w.F.dist] = W.select(r, 'Distribution', {'Uniform', ['Normal, ' char(963) ' = tol/3']}, {'uniform', 'normal'}, 'uniform');
            [~, w.F.model] = W.select(r, 'ESR model', {'Constant Q', 'Constant ESR'}, {'Q', 'esr'}, 'Q');
            r = W.grid(g, {'fit'}, {'1x', '1x'}, 'ColumnSpacing', 8);
            [~, w.F.tgt] = W.field(r, ['Target ' char(951) ' (%)'], '50');
            [~, w.F.seed] = W.field(r, 'Seed', '12345');
            w.F.run = W.primary(g, 'Run', @() w.run());
            w.F.err = W.label(g, '', 'FontSize', 14, 'FontColor', mns.ui.Theme.BAD);
            W.note(g, 'One tolerance for every element, or one value per element from the load, such as 5, 2.');
            % Enter in a field runs, as on the web page
            for k = {'tol', 'n', 'tgt', 'seed'}
                w.F.(k{1}).ValueChangedFcn = @(~, ~) w.run();
            end
        end
        function sideReady(w), w.setErr(''); w.picker(); end
        function shown(w), w.picker(); end
        function cancel(w), w.Compute.cancel(); end
        function tf = busy(w), tf = w.Compute.Busy; end

        function open(w, net)
            % open the workflow on one network (the circuit views call this)
            w.App.S.tol.id = net.id;
            w.App.showWs('tol');
        end

        function n = getNet(w)
            n = []; id = w.App.S.tol.id; c = w.allNets();
            for i = 1:numel(c)
                if strcmp(c{i}.id, id), n = c{i}; return; end
            end
        end

        function picker(w)
            app = w.App; s1 = app.S.single.nets; s2 = app.S.set.nets; nets = w.allNets();
            if isempty(w.getNet()) && ~isempty(nets)
                if ~isempty(app.S.single.active), app.S.tol.id = app.S.single.active.id; else, app.S.tol.id = nets{1}.id; end
            end
            items = {}; data = {};
            for q = s1, items{end+1} = sprintf('%s, %s', q.name, q.desc); data{end+1} = q.id; end %#ok<AGROW>
            for q = s2, items{end+1} = sprintf('%s, %s', q.method_name, q.desc); data{end+1} = q.id; end %#ok<AGROW>
            if isempty(items), items = {'No designed networks'}; data = {''}; end
            if ~isequal(w.F.net.Items, items) || ~isequal(w.F.net.ItemsData, data)
                w.F.net.Items = items; w.F.net.ItemsData = data;
            end
            if any(strcmp(data, app.S.tol.id)), w.F.net.Value = app.S.tol.id; end
            w.F.net.Enable = ~isempty(nets);
            n = w.getNet(); isSet = ~isempty(n) && isfield(n, 'group') && strcmp(n.group, 'set');
            setOk = isSet && ~isempty(app.S.set.data);
            % a dropdown cannot disable one option: the set option is offered only when it applies
            if setOk, it = {'Its own load', 'Every load state of the set'}; dt = {'single', 'set'};
            else, it = {'Its own load'}; dt = {'single'}; end
            if ~isequal(w.F.scope.ItemsData, dt), w.F.scope.Items = it; w.F.scope.ItemsData = dt; end
            if ~setOk, w.F.scope.Value = 'single';
            elseif ~strcmp(w.ScopeFor, n.id), w.F.scope.Value = 'set'; w.ScopeFor = n.id; end
            O = char(937);
            if isempty(n), w.F.from.Text = 'Design a network in Single load or Load set first.';
            elseif isSet, w.F.from.Text = sprintf('From the load set, Z<sub>L</sub> = %s %s nominal.', mns.ui.W.zfmt(n.ZL), O);
            else, w.F.from.Text = sprintf('From single load, Z<sub>L</sub> = %s %s.', mns.ui.W.zfmt(n.ZL), O); end
            key = ''; if ~isempty(n), key = sprintf('%s%.17g', n.id, n.eta_tot); end
            if ~strcmp(key, w.SeenKey), w.SeenKey = key; w.Stale = true; end
            if w.Stale && ~isempty(n) && app.isCurrent('tol:mc'), w.run(); end
        end

        function run(w)
            n = w.getNet(); w.setErr('');
            w.views(1).view.showBody(~isempty(n));
            if isempty(n), return; end
            J = @mns.ui.TolWs.jsNumber;
            q = @(f) strtrim(char(string(w.F.(f).Value)));
            parts = regexp(q('tol'), '[,\s]+', 'split'); parts = parts(~cellfun(@isempty, parts));
            parts = cellfun(J, parts);
            if isempty(parts) || any(~isfinite(parts) | parts < 0)
                w.setErr('Enter a tolerance such as 5, or one value per element such as 5, 2.'); return;
            end
            if numel(parts) > 1 && numel(parts) ~= numel(n.X)
                w.setErr(sprintf('Enter one tolerance or %d values, in order from the load.', numel(n.X))); return;
            end
            scope = w.F.scope.Value;
            target = J(q('tgt'))/100; if ~isfinite(target), target = []; end
            N = J(q('n')); if N == 0 || isnan(N), N = 5000; end           % Number(x) || 5000
            seed = J(q('seed')); if seed == 0 || isnan(seed), seed = 12345; end
            cfg = w.App.S.set.cfg; pct = 5; if ~isempty(cfg), pct = cfg.pct; end
            p1 = parts(1); if p1 == 0, p1 = 5; end
            o = struct('tol', parts, 'n', N, 'dist', w.F.dist.Value, 'model', w.F.model.Value, 'target', target, ...
                'seed', seed, 'pct', pct, 'tmax', max(15, 3*p1));
            arg = struct('net', struct('X', n.X, 'kind', n.kind, 'Rser', n.Rser), 'ZL', n.ZL, 'Zs', n.p.Zs, ...
                'QL', n.p.QL, 'QC', n.p.QC, 'o', o, 'S', []);
            if strcmp(scope, 'set') && ~isempty(w.App.S.set.data)
                arg.S = struct('R', w.App.S.set.data.R, 'X', w.App.S.set.data.X);
            end
            w.Stale = false;
            w.App.status('tol', ['Monte Carlo of ' n.name], 0.3);
            w.T0 = tic;
            w.Compute.run(@mns.ui.work.mc, {arg}, @(type, d) w.onMc(type, d, n, o));
        end
    end

    methods (Access = private)
        function c = allNets(w)
            % the networks of both design workflows, in that order (as a cell:
            % their fields differ by workflow)
            c = [num2cell(w.App.S.single.nets), num2cell(w.App.S.set.nets)];
        end
        function netPicked(w, id)
            if isempty(id), return; end
            w.App.S.tol.id = id; w.picker(); w.Stale = true; w.run();
        end
        function rerun(w), w.Stale = true; w.run(); end
        function setErr(w, msg)
            w.F.err.Text = msg; mns.ui.W.show(w.F.err, ~isempty(msg));
        end
        function onMc(w, type, d, n, o)
            switch type
                case 'mc'
                    d.net = n; d.o = o; w.Res = d;
                    w.views(1).view.plots();
                case 'end'
                    w.App.status('tol', sprintf('Monte Carlo finished in %s s', mns.toFixed(toc(w.T0), 2)));
                case 'error'
                    w.setErr(d); w.App.status('tol', 'Stopped');
                case 'cancelled'
                    w.Stale = true; w.App.status('tol', 'Cancelled');
            end
        end
    end

    methods (Static)
        function v = jsNumber(s)
            % JavaScript Number(text): blank is 0, anything not a number is NaN
            s = strtrim(char(s));
            if isempty(s), v = 0; return; end
            if ~isempty(regexp(s, '^[+-]?(\d+\.?\d*|\.\d+)([eE][+-]?\d+)?$', 'once')), v = str2double(s);
            elseif any(strcmp(s, {'Infinity', '+Infinity'})), v = Inf;
            elseif strcmp(s, '-Infinity'), v = -Inf;
            else, v = NaN; end
        end
    end
end
