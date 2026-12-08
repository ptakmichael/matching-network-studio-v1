classdef SetWs < handle
    %SETWS  Load set: one network for many load states (port of ws_set.js).
    %   Inputs in the side panel; the states, the designs, the Smith chart and
    %   the circuit are views of this workflow's own results.

    properties
        id = 'set'
        label = 'Load set'
        hint = 'Design one network for many load states'
        views
        App
        Compute
        F = struct()            % side panel controls (tests drive them)
        Mode = 'file'
    end
    properties (Constant)
        METHODS = {'nominal', 'Nominal', true; 'pct', 'Percentile', true; 'worst', 'Worst case', true; ...
            'average', 'Average', true; 'yield', 'Yield', false}
        NO_STATES = 'No load states. Select impedance files in the panel on the left, or define a range.'
        NO_DESIGN = 'No designs. Choose the methods in the panel on the left and press Design networks.'
    end
    properties (Access = private)
        List; T0 = 0
    end

    methods
        function w = SetWs(app)
            w.App = app; w.Compute = mns.ui.Jobs;
            w.views = struct('id', {'states', 'designs', 'smith', 'circuit'}, ...
                'label', {'Load states', 'Designs', 'Smith chart', 'Circuit'}, ...
                'view', {mns.ui.SetStatesView(w), mns.ui.SetDesignsView(w), mns.ui.SetSmithView(w), ...
                mns.ui.CircuitView(app, @() app.S.set.active, 'set')});
        end

        function buildSide(w, g)
            W = mns.ui.W; app = w.App; O = char(937);
            W.h2(g, 'Load states');
            w.F.mode = W.seg(g, {'From files', 'R-X range'}, {'file', 'range'}, 'file', @(v) w.setMode(v));
            w.F.mode.grid.ColumnWidth = {'1x', '1x'};
            w.F.file = W.grid(g, {'fit', 'fit'}, {'1x'}, 'RowSpacing', 4);
            W.button(w.F.file, 'Select impedance files', @() w.pickFiles());
            W.note(w.F.file, 'HFSS tables, Zre and Zim traces, R and X columns, Touchstone .s1p');
            r = W.grid(g, {'fit', 'fit', 'fit'}, {'1x', '1x'}, 'ColumnSpacing', 8, 'RowSpacing', 8);
            w.F.range = r;
            [~, w.F.r0] = W.field(r, ['R min (' O ')'], '0.17'); [~, w.F.r1] = W.field(r, ['R max (' O ')'], '0.29');
            [~, w.F.x0] = W.field(r, ['X min (' O ')'], '82'); [~, w.F.x1] = W.field(r, ['X max (' O ')'], '96');
            [~, w.F.rn] = W.field(r, 'Points per axis', '15');
            mk = W.grid(r, {20, 34}, {'1x'}, 'RowSpacing', 3); W.lab(mk, '');
            w.F.make = W.button(mk, 'Create states', @() w.makeRange());
            w.F.src = W.note(g, '');
            app.envFields(g, 'set', true);
            W.h2(g, 'Design');
            r = W.grid(g, {'fit'}, {'1x', '1x'}, 'ColumnSpacing', 8);
            [~, w.F.n] = W.field(r, 'Order N', '2');
            [~, w.F.topo] = W.select(r, 'Topology', {'Unconstrained', 'Low-pass', 'High-pass'}, {'free', 'lowpass', 'highpass'}, 'free');
            r = W.grid(g, {'fit'}, {'1x', '1x'}, 'ColumnSpacing', 8);
            [~, w.F.pct] = W.field(r, 'Percentile (%)', '5');
            [~, w.F.target] = W.field(r, 'Yield target (%)', '20');
            r = W.grid(g, {'fit'}, {'1x', '1x'}, 'ColumnSpacing', 8);
            [~, w.F.nr] = W.field(r, ['Nominal R (' O ')'], '');
            [~, w.F.nx] = W.field(r, ['Nominal X (' O ')'], '');
            W.lab(g, 'Methods');
            c = W.grid(g, {24, 24}, {'fit', 'fit', 'fit'}, 'ColumnSpacing', 14, 'RowSpacing', 2);
            for i = 1:size(w.METHODS, 1)
                w.F.(['m_' w.METHODS{i, 1}]) = W.check(c, w.METHODS{i, 2}, w.METHODS{i, 3}, @(~) w.staleNote());
            end
            w.F.go = W.primary(g, 'Design networks', @() w.design()); w.F.go.Enable = 'off';
            w.F.stale = W.label(g, 'Inputs changed since this design. Design again to update.', 'FontSize', 13.5, ...
                'FontColor', mns.ui.Theme.WARN, 'BackgroundColor', mns.ui.Theme.WARNBG);
            w.F.err = W.label(g, '', 'FontSize', 14, 'FontColor', mns.ui.Theme.BAD);
            W.h2(g, 'Networks');
            w.F.none = W.lab(g, 'No load states.');
            w.List = mns.ui.ItemList(g, @(k) w.pick(k));
            for k = {'n', 'pct', 'target', 'nr', 'nx'}
                f = w.F.(k{1}); f.ValueChangingFcn = @(~, ~) w.staleSoon(); f.ValueChangedFcn = @(~, ~) w.staleNote();
            end
            w.F.topo.ValueChangedFcn = @(~, ~) w.staleNote();
        end
        function sideReady(w)
            w.setMode(w.Mode); w.setErr(''); w.staleNote(); w.renderNets();
        end
        function envChanged(w), w.staleNote(); end
        function cancel(w), w.Compute.cancel(); end
        function tf = busy(w), tf = w.Compute.Busy; end

        % ------------------------------------------------------- the states
        function pickFiles(w)
            [fn, pn] = uigetfile({'*.csv;*.txt;*.s1p;*.tsv', 'Impedance files (*.csv, *.txt, *.s1p, *.tsv)'; '*.*', 'All files'}, ...
                'Select impedance files', 'MultiSelect', 'on');
            if isequal(fn, 0), return; end
            w.readFiles(fullfile(pn, cellstr(fn)));
        end
        function readFiles(w, files)
            % parse and merge files into the load set (tests call this with paths)
            w.setErr('');
            files = cellstr(files);
            if isempty(files), return; end
            try
                p = w.App.readEnv(); f0 = p.f0/1e6;
                parsed = cell(1, numel(files)); names = cell(1, numel(files));
                for i = 1:numel(files)
                    [~, nm, ext] = fileparts(files{i}); names{i} = [nm ext];
                    parsed{i} = mns.parseFile(fileread(files{i}), names{i}, f0);
                end
                w.setStates(mns.buildSet(parsed, names));
            catch e
                w.setErr(e.message);
            end
        end
        function makeRange(w)
            w.setErr('');
            try
                q = @(f) w.num(f);
                n = round(q(w.F.rn));
                w.setStates(mns.rangeSet(q(w.F.r0), q(w.F.r1), q(w.F.x0), q(w.F.x1), n, n));
            catch e
                w.setErr(e.message);
            end
        end

        % ------------------------------------------------------- designing
        function design(w)
            w.setErr(''); s = w.App.S.set;
            if isempty(s.data), return; end
            try
                p = w.App.readEnv();
                N = str2double(w.F.n.Value);
                if ~(isfinite(N) && N == round(N) && N >= 1 && N <= 8), error('mns:input', 'Order N for a load set must be a whole number from 1 to 8.'); end
                pct = str2double(w.F.pct.Value);
                if ~(pct > 0 && pct < 50), error('mns:input', 'Percentile must be between 0 and 50.'); end
                target = str2double(w.F.target.Value)/100;
                if ~(target > 0 && target < 1), error('mns:input', 'Yield target must be between 0 and 100 %.'); end
                nr = str2double(w.F.nr.Value); nx = str2double(w.F.nx.Value);
                if ~(nr > 0) || ~isfinite(nx), error('mns:input', 'Enter a nominal impedance with positive resistance.'); end
                s.data.nominal = [nr, nx];
                cfg = struct('N', N, 'topo', w.F.topo.Value, 'Zs', p.Zs, 'QL', p.QL, 'QC', p.QC, 'f0', p.f0, 'ntry', 20, ...
                    'pct', pct, 'target', target, 'Z0', p.Z0);
            catch e
                w.setErr(e.message); return;
            end
            methods = {};
            for i = 1:size(w.METHODS, 1)
                if w.F.(['m_' w.METHODS{i, 1}]).Value, methods{end+1} = w.METHODS{i, 1}; end %#ok<AGROW>
            end
            if isempty(methods), w.setErr('Select at least one design method.'); return; end
            w.Compute.cancel(true);
            s.cfg = cfg; s.nets = []; s.limits = []; s.req = []; s.active = []; s.key = w.designKey();
            w.App.S.set = s;
            w.staleNote();
            w.App.status('set', 'Designing networks', 0);
            w.App.invalidate('set');
            w.renderNets();
            w.T0 = tic;
            S = struct('R', s.data.R, 'X', s.data.X, 'n', s.data.n, 'nominal', s.data.nominal);
            pp = struct('Zs', cfg.Zs, 'QL', cfg.QL, 'QC', cfg.QC, 'f0', cfg.f0, 'Z0', cfg.Z0);
            w.Compute.run(@mns.ui.work.loadset, {S, cfg, methods}, @(type, d) w.onDesign(type, d, pp, cfg));
        end
        function activate(w, n)
            if isempty(n), return; end
            w.App.S.set.active = n;
            w.renderNets();
            w.App.invalidate('set');
        end
        function pick(w, k)
            nets = w.App.S.set.nets;
            if k <= numel(nets), w.activate(nets(k)); end
        end
        function s = pctName(w)
            cfg = w.App.S.set.cfg;
            if isempty(cfg), s = '5th percentile'; else, s = sprintf('%sth percentile', mns.jsnum(cfg.pct)); end
        end
        function p = env(w)
            % the design's inputs once designed, else the panel's
            p = w.App.S.set.cfg;
            if isempty(p), try, p = w.App.readEnv(); catch, p = []; end, end
        end
    end

    methods (Access = private)
        function v = num(~, f)
            v = str2double(f.Value);
            if ~isfinite(v), error('mns:input', 'Enter a number in every range field.'); end
        end
        function setMode(w, v)
            w.Mode = v;
            mns.ui.W.show(w.F.file, strcmp(v, 'file')); mns.ui.W.show(w.F.range, strcmp(v, 'range'));
        end
        function setErr(w, msg)
            w.F.err.Text = msg; mns.ui.W.show(w.F.err, ~isempty(msg));
        end
        function k = designKey(w)
            s = w.App.S.set; d = '';
            if ~isempty(s.data), d = sprintf('%s%d', s.data.source, s.data.n); end
            v = cellfun(@(q) strtrim(char(string(w.F.(q).Value))), {'n', 'topo', 'pct', 'target', 'nr', 'nx'}, 'UniformOutput', false);
            m = arrayfun(@(i) sprintf('%d', w.F.(['m_' w.METHODS{i, 1}]).Value), 1:size(w.METHODS, 1), 'UniformOutput', false);
            k = strjoin([{w.App.envKey(), d}, v, m], '|');
        end
        function staleNote(w)
            s = w.App.S.set;
            mns.ui.W.show(w.F.stale, ~isempty(s.cfg) && ~strcmp(s.key, w.designKey()));
        end
        function staleSoon(w)
            % while typing: the field's Value is set when typing stops
            w.staleNote();
        end
        function setStates(w, set)
            s = w.App.S.set;
            s.data = set; s.nets = []; s.limits = []; s.req = []; s.cfg = []; s.active = []; s.key = '';
            w.App.S.set = s;
            w.F.nr.Value = mns.jsnum(mns.toPrecision(set.nominal(1), 7));
            w.F.nx.Value = mns.jsnum(mns.toPrecision(set.nominal(2), 7));
            w.F.go.Enable = 'on';
            t = sprintf('%d states. %s', set.n, set.source);
            if set.dropped
                if set.dropped == 1, rw = 'row'; else, rw = 'rows'; end
                t = sprintf('%s. Removed %d %s without positive resistance.', t, set.dropped, rw);
            end
            w.F.src.Text = t;
            w.views(1).view.colorOptions();
            w.renderNets(); w.staleNote();
            w.App.invalidate('set');
        end
        function onDesign(w, type, d, p, cfg)
            app = w.App;
            switch type
                case 'progress'
                    app.status('set', d.text, d.frac);
                case 'setNet'
                    n = d; n.p = p; n.group = 'set'; n.id = ['m' d.method];
                    n.name = sprintf('%s, N = %d', d.method_name, cfg.N);
                    n.comps = mns.comps(d.X, d.kind, d.Rser, cfg.f0);
                    s = app.S.set;
                    if isempty(s.nets), s.nets = n; else, s.nets(end+1) = n; end
                    if isempty(s.active), s.active = n; end
                    app.S.set = s;
                    w.renderNets();
                    app.invalidate('set');
                case 'req'
                    app.S.set.req = d; app.invalidate('set:states');
                case 'limits'
                    app.S.set.limits = d; app.invalidate('set:designs');
                case 'end'
                    app.status('set', sprintf('Load set designed in %.1f s', toc(w.T0)));
                case 'error'
                    w.setErr(d); app.status('set', 'Stopped');
                case 'cancelled'
                    app.status('set', 'Cancelled');
            end
        end
        function renderNets(w)
            s = w.App.S.set; nets = s.nets; n = numel(nets);
            if isempty(s.data), w.F.none.Text = 'No load states.'; else, w.F.none.Text = 'No designs.'; end
            mns.ui.W.show(w.F.none, n == 0);
            names = cell(1, n); vals = names; descs = names; act = 0;
            for k = 1:n
                q = nets(k); names{k} = q.method_name; vals{k} = [mns.ui.W.pc(q.score.mean) ' %'];
                descs{k} = sprintf('%s, mean over %d states', q.desc, s.data.n);
                if ~isempty(s.active) && strcmp(s.active.id, q.id), act = k; end
            end
            w.List.set(names, vals, descs, act);
        end
    end
end
