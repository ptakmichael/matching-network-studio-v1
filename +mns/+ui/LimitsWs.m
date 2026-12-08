classdef LimitsWs < handle
    %LIMITSWS  Limits: the best efficiency any ladder can reach, at every load on
    %   the Smith chart (port of ws_limits.js). Each pixel is a load Z_L; its
    %   value comes from the closed-form optimal termination Z_opt(Z_L), so the
    %   map is exact.
    %
    %   Speed: the rows of a map are split across every worker of the pool, in
    %   twice as many pieces as workers so none waits on a slow piece. A
    %   coarse 41 x 41 map comes first, so the chart fills at once, then the
    %   map on the grid set in the top bar, then the visible window after a
    %   zoom. Hover and click values are computed exactly at the pointer.

    properties
        id = 'limits'
        label = 'Limits'
        hint = 'Best efficiency any network can reach, for every load'
        views
        App
        O = struct('q', 'tot', 'scale', 'fit', 'single', false, 'set', false)
        Base = []               % maps (tests read them)
        Detail = []
        Pick = []
        F = struct()            % side panel controls (tests drive them)
    end
    properties (Constant)
        KINDS = {'No network', 'Inductors only', 'Capacitors only', 'Constant-angle ride', 'Extension'}
        KIND_HINT = {'Connecting the load directly is best.', ...
            'Only inductors: the optimum is reached by raising X/R alone.', ...
            'Only capacitors: the optimum is reached by lowering X/R alone.', ...
            'A long ladder at a fixed angle: the resistance must change a lot.', ...
            'An excursion past the load angle, then back.'}
        Q = struct('tot', {{'Best &eta;<sub>tot</sub>', 'Best transducer efficiency, any ladder'}}, ...
            'loss', {{'&eta;<sub>loss</sub> at Z<sub>opt</sub>', 'Network efficiency at the optimum'}}, ...
            'match', {{'&eta;<sub>match</sub> at Z<sub>opt</sub>', 'Match efficiency at the optimum: 100 % means Z<sub>opt</sub> = Z<sub>s</sub>*'}}, ...
            'kind', {{'Network type', 'Structure of the optimal network'}})
    end
    properties (Access = private)
        Group; EnvSig = ''; HoverZ = []; Key = struct('step', [], 'kinds', [])
        Marks = struct('traces', [], 'ann', [], 'hover', [])
        Out = []; Rows = 0; DrawTimer
    end

    methods
        function w = LimitsWs(app)
            w.App = app; w.Group = mns.ui.JobGroup;
            w.views = struct('id', {'map'}, 'label', {'Best achievable efficiency over the load plane'}, ...
                'view', {mns.ui.LimitsView(w)});
        end
        function delete(w)
            if ~isempty(w.DrawTimer) && isvalid(w.DrawTimer), stop(w.DrawTimer); delete(w.DrawTimer); end
        end

        function c = chart(w), c = w.views(1).view.Chart; end

        function buildSide(w, g)
            W = mns.ui.W; T = mns.ui.Theme; app = w.App;
            app.envFields(g, 'limits', false);
            W.h2(g, 'Show');
            k = fieldnames(w.Q); labels = cellfun(@(q) w.Q.(q){1}, k, 'UniformOutput', false);
            w.F.q = W.vseg(g, labels', k', w.O.q, @(v) w.setQ(v));
            w.F.qn = W.note(g, '');
            w.F.kinds = W.grid(g, repmat({'fit'}, 1, 5), {14, '1x'}, 'RowSpacing', 6, 'ColumnSpacing', 8);
            for i = 1:5
                sw = uipanel(w.F.kinds, 'BorderType', 'none', 'BackgroundColor', w.kindColor(i - 1));
                W.place(sw, i, 1);
                l = W.label(w.F.kinds, sprintf('<b>%s</b><br>%s', w.KINDS{i}, w.KIND_HINT{i}), 'FontSize', 14, 'FontColor', T.INK2);
                W.place(l, i, 2);
            end
            sc = W.grid(g, {20, 34}, {'1x'}, 'RowSpacing', 3);
            W.lab(sc, 'Color scale');
            w.F.scale = W.seg(sc, {'0 to 100 %', 'Fit to view'}, {'full', 'fit'}, 'fit', @(v) w.setScale(v));
            w.F.scale.grid.ColumnWidth = {'1x', '1x'};
            w.F.sc = sc;
            W.h2(g, 'Overlay');
            w.F.single = W.checkHtml(g, 'Z<sub>L</sub> of Single load', false, @(x) w.setOverlay('single', x));
            w.F.set = W.check(g, 'States of Load set', false, @(x) w.setOverlay('set', x));
            W.h2(g, 'Selected load');
            w.F.pickNote = W.note(g, 'Click a load on the chart. Hovering shows where its optimum Z<sub>opt</sub> lies.');
            w.F.pickTab = mns.ui.Table(g);
            w.F.go = W.primary(g, 'Design networks for this load', @() w.designPick());
        end
        function sideReady(w)
            % after the side panel's rows are set: hide what has nothing to show
            mns.ui.W.show(w.F.pickTab.Grid, false); mns.ui.W.show(w.F.go, false);
            w.legend();
        end

        function envChanged(w), if w.onPage(), w.refresh(); end, end
        function gridChanged(w), if w.onPage(), w.refresh(); end, end
        function shown(w)
            w.F.set.Enable = ~isempty(w.App.S.set.data);
            w.refresh();
        end
        function cancel(w)
            w.Group.cancel(); w.App.status('limits', 'Cancelled');
        end
        function tf = busy(w), tf = w.Group.Busy; end

        % --------------------------------------------- from the chart view
        function viewChanged(w)
            if isempty(w.Base), w.refresh(); else, w.requestDetail(); end
        end
        function requestDetail(w)
            n = w.App.gridN();
            if isempty(w.Base) || w.Base.n < n, return; end
            v = w.chart().View;
            if v(2) - v(1) > 1.7 && v(4) - v(3) > 1.7, w.Detail = []; w.paint(); return; end
            m = 0.06*(v(2) - v(1)); c = 1.03;
            win = [max(v(1) - m, -c), min(v(2) + m, c), max(v(3) - m, -c), min(v(4) + m, c)];
            w.grid(win, n, @(d) w.setDetail(d), []);
        end
        function select(w, gx, gy)
            p = w.env(); if isempty(p), return; end
            ZL = mns.gamma2z(gx, gy, p.Z0); s = w.evalLoad(ZL, p);
            w.Pick = s;
            ar = ZL(1) + p.Zs(1); ai = ZL(2) + p.Zs(2); direct = 4*ZL(1)*p.Zs(1)/(ar*ar + ai*ai);
            conj = mns.exact(ZL(1), ZL(2), p.Zs(1), -p.Zs(2), p.QL, p.QC);
            W = mns.ui.W; O = [' ' char(937)];
            rows = {'Z<sub>L</sub>', [W.zfmt(ZL) O]; 'Z<sub>opt</sub>', [W.zfmt(s.r.Zin) O]; ...
                'Best &eta;<sub>tot</sub>', ['<b>' W.pc(s.r.eta_tot) ' %</b>']; ...
                '&eta;<sub>loss</sub> at Z<sub>opt</sub>', [W.pc(s.r.eta_loss) ' %']; ...
                '&eta;<sub>match</sub> at Z<sub>opt</sub>', [W.pc(s.r.eta_match) ' %']; ...
                'Conjugate match', [W.pc(conj) ' %']; 'No network', [W.pc(direct) ' %']; 'Optimal network', w.KINDS{s.kind + 1}};
            w.F.pickTab.set({'', ''}, rows, 'align', 'lr', 'head', false);
            W.show(w.F.pickNote, false); W.show(w.F.pickTab.Grid, true); W.show(w.F.go, true);
            w.draw();
        end
        function left(w)
            % the hover arrow goes when the pointer leaves the chart
            if ~isempty(w.HoverZ), w.HoverZ = []; w.drawSoon(); end
        end
        function designPick(w)
            if isempty(w.Pick), return; end
            w.App.ws('single').solveFor(w.Pick.ZL);
        end
    end

    methods (Access = private)
        function tf = onPage(w), tf = strcmp(w.App.Cur.ws, 'limits'); end
        function p = env(w)
            try, p = w.App.readEnv(); catch, p = []; end
        end
        function c = kindColor(~, k)
            T = mns.ui.Theme; C = {T.hex('#9aa3b0'), T.BLUE, T.ORANGE, T.AQUA, T.PINK}; c = C{k + 1};
        end
        function setQ(w, v), w.O.q = v; w.legend(); w.paint(); end
        function setScale(w, v), w.O.scale = v; w.paint(); end
        function setOverlay(w, k, x), w.O.(k) = x; w.overlays(); end
        function legend(w)
            isKind = strcmp(w.O.q, 'kind'); W = mns.ui.W;
            W.show(w.F.kinds, isKind); W.show(w.F.qn, ~isKind); W.show(w.F.sc, ~isKind);
            if ~isKind, w.F.qn.Text = [w.Q.(w.O.q){2} '.']; end
        end

        % new source or components: the whole map is recomputed
        function refresh(w)
            p = w.env(); c = w.chart();
            if isempty(p) || isempty(c) || c.W < 2, return; end
            sig = mat2str([p.Zs p.QL p.QC p.Z0 w.App.gridN()], 17);
            w.overlays();
            if strcmp(sig, w.EnvSig) && ~isempty(w.Base), return; end
            w.EnvSig = sig; w.Base = []; w.Detail = []; w.Pick = [];
            mns.ui.W.show(w.F.pickNote, true); mns.ui.W.show(w.F.pickTab.Grid, false); mns.ui.W.show(w.F.go, false);
            c.setLayers([]);
            % coarse first, so the chart fills at once; then the full grid; then the view
            full = [-1.03 1.03 -1.03 1.03]; n = w.App.gridN();
            if n <= 61
                w.grid(full, n, @(d) w.setBase(d), @() w.requestDetail());
            else
                w.grid(full, 41, @(d) w.setBase(d, true), @() w.grid(full, n, @(d) w.setBase(d), @() w.requestDetail()));
            end
        end
        function setBase(w, d, ifEmpty)
            if nargin > 2 && ifEmpty && ~isempty(w.Base), return; end
            w.Base = d; w.paint();
        end
        function setDetail(w, d), w.Detail = d; w.paint(); end

        function grid(w, win, n, done, after)
            % one n x n map over a window, its rows split across the pool
            p = w.env(); if isempty(p), return; end
            pool = backgroundPool; k = max(1, min(n, 2*pool.NumWorkers));
            xs = win(1) + (win(2) - win(1))*(0:n-1)/(n - 1); ys = win(3) + (win(4) - win(3))*(0:n-1)/(n - 1);
            z = zeros(n, n);
            w.Out = struct('n', n, 'x0', win(1), 'x1', win(2), 'y0', win(3), 'y1', win(4), 'xs', xs, 'ys', ys, ...
                'tot', z, 'loss', z, 'match', z, 'kind', zeros(n, n, 'uint8'), 'ms', 0);
            w.Rows = 0;
            pp = struct('Zs', p.Zs, 'QL', p.QL, 'QC', p.QC, 'Z0', p.Z0);
            args = {};
            for i = 1:k
                j0 = floor(n*(i - 1)/k) + 1; j1 = floor(n*i/k);
                if j1 >= j0
                    args{end+1} = {struct('p', pp, 'x0', win(1), 'x1', win(2), 'y0', win(3), 'y1', win(4), 'n', n, 'j0', j0, 'j1', j1)}; %#ok<AGROW>
                end
            end
            w.App.status('limits', sprintf('Computing %d %s %d loads', n, char(215), n), 0);
            t0 = tic;
            w.Group.run(@mns.ui.work.limits, args, @(type, d, ~) w.onRows(type, d, n, t0, done, after));
        end
        function onRows(w, type, d, n, t0, done, after)
            switch type
                case 'limits'
                    r = d.j0:d.j1;
                    w.Out.tot(r, :) = d.tot; w.Out.loss(r, :) = d.loss; w.Out.match(r, :) = d.match; w.Out.kind(r, :) = d.kind;
                    w.Rows = w.Rows + numel(r);
                    w.App.status('limits', sprintf('Computing %d %s %d loads', n, char(215), n), w.Rows/n);
                case 'error'
                    w.App.status('limits', 'Stopped'); fprintf(2, 'MN Studio, limits: %s\n', d);
                case 'done'
                    out = w.Out; out.ms = 1000*toc(t0);
                    w.App.status('limits', sprintf('%s loads in %.1f s', mns.ui.LimitsWs.thousands(n*n), out.ms/1000));
                    done(out);
                    if ~isempty(after), after(); end
            end
        end

        function b = bitmap(w, f, lo, hi)
            if strcmp(w.O.q, 'kind')
                C = zeros(5, 3); for k = 0:4, C(k + 1, :) = w.kindColor(k); end
                C = uint8(round(C*255)); idx = double(f.kind) + 1;
            else
                C = uint8(round(mns.ui.Theme.lut()*255));
                idx = max(0, min(255, round(255*(100*f.(w.O.q) - lo)/(hi - lo)))) + 1;
            end
            rgb = reshape(C(idx(:), :), [size(idx) 3]);
            % a categorical map is drawn without smoothing, so boundaries stay sharp
            b = struct('rgb', rgb, 'alpha', 1, 'x0', f.xs(1), 'x1', f.xs(end), 'y0', f.ys(1), 'y1', f.ys(end), ...
                'sharp', strcmp(w.O.q, 'kind'));
        end

        function paint(w)
            f = w.Detail; if isempty(f), f = w.Base; end
            if isempty(f), return; end
            c = w.chart(); v = c.View;
            if strcmp(w.O.q, 'kind')
                seen = unique(double(w.Base.kind(:)))';
                if ~isempty(w.Detail), seen = unique([seen double(w.Detail.kind(:))']); end
                w.Key = struct('step', [], 'kinds', seen);
                det = []; if ~isempty(w.Detail), det = w.bitmap(w.Detail, 0, 1); end
                c.setLayers(struct('base', w.bitmap(w.Base, 0, 1), 'detail', det, 'lines', [], 'labels', zeros(0, 4), ...
                    'labelText', {{}}, 'bar', []));
                w.draw();
                return;
            end
            src = f.(w.O.q);
            [X, Y] = meshgrid(f.xs, f.ys);
            ok = Y >= v(3) & Y <= v(4) & X >= v(1) & X <= v(2) & X.^2 + Y.^2 < 1;
            vis = sort(100*src(ok));
            lo = 0; hi = 100;
            if strcmp(w.O.scale, 'fit') && ~isempty(vis)
                L = numel(vis);
                lo = vis(floor(0.02*(L - 1)) + 1); hi = vis(floor(0.98*(L - 1)) + 1);
                if hi - lo < 1e-3, lo = vis(1); hi = vis(end); end
                if hi - lo < 1e-6, hi = lo + 1e-3; end
            end
            if strcmp(w.O.scale, 'full'), step = 10; zmin = 0; zmax = 100;
            else, step = mns.ui.MapsView.nice((hi - lo)/10); zmin = floor(lo/step)*step; zmax = ceil(hi/step)*step; end
            lv = round(zmin:step:(zmax + 1e-9), 8);
            lines = mns.isolines(100*src', f.xs, f.ys, lv); dec = max(0, -floor(log10(step) + 1e-9));
            inside = @(x, y) x > v(1) & x < v(2) & y > v(3) & y < v(4) & x.^2 + y.^2 < 0.9999;
            labels = mns.labelSpots(lines, 0.16*(v(4) - v(3)), inside, (v(1) + v(2))/2, (v(3) + v(4))/2);
            ltext = arrayfun(@(l) sprintf('%.*f', dec, l), labels(:, 4), 'UniformOutput', false);
            ts = mns.ui.MapsView.nice((zmax - zmin)/9);
            ticks = (ceil(zmin/ts)*ts):ts:(zmax + 1e-9);
            det = []; if ~isempty(w.Detail), det = w.bitmap(w.Detail, zmin, zmax); end
            c.setLayers(struct('base', w.bitmap(w.Base, zmin, zmax), 'detail', det, 'lines', lines, 'labels', labels, ...
                'labelText', {ltext}, 'bar', struct('lo', zmin, 'hi', zmax, 'ticks', ticks, 'dec', max(0, -floor(log10(ts) + 1e-9)), ...
                'steps', 0, 'title', [w.Q.(w.O.q){1} ' (%)'])));
            w.Key = struct('step', mns.toPrecision(step, 6), 'kinds', []);
            w.draw();
        end

        % ------------------------------------------------------- overlays
        function overlays(w)
            p = w.env(); c = w.chart();
            if isempty(p) || isempty(c), return; end
            C = mns.ui.Common; T = mns.ui.Theme; Z0 = p.Z0;
            [t, a, h] = C.pointTrace([p.Zs(1), -p.Zs(2)], Z0, 'Z<sub>s</sub>*', 'color', [0 0 0], 'symbol', 'star', 'size', 18, ...
                'ax', 30, 'ay', 26, 'title', 'Conjugate of the source impedance');
            t.name = 'Z<sub>s</sub>*, conjugate of the source'; t.showlegend = true;
            traces = t; ann = a; hover = h;
            if w.O.single
                zl = [str2double(w.App.stored('zlr')), str2double(w.App.stored('zlx'))];
                if zl(1) > 0
                    [t, a, h] = C.pointTrace(zl, Z0, 'Z<sub>L</sub>', 'color', [1 1 1], 'ax', 28, 'ay', -26, 'title', 'Single-load Z<sub>L</sub>');
                    t.name = 'Z<sub>L</sub> of Single load'; t.showlegend = true; t.edgeColor = T.INK; t.edgeWidth = 1.6;
                    traces(end+1) = t; ann(end+1) = a; hover(end+1) = h;
                end
            end
            d = w.App.S.set.data;
            if w.O.set && ~isempty(d)
                g = mns.z2gamma(d.R(:), d.X(:), Z0);
                traces(end+1) = mns.ui.tr(g(:, 1), g(:, 2), 'mode', 'markers', 'name', 'States of Load set', 'markerSize', 6, ...
                    'markerColor', [1 1 1], 'edgeColor', T.INK, 'edgeWidth', 0.8, 'showlegend', true);
            end
            w.Marks = struct('traces', traces, 'ann', ann, 'hover', hover);
            w.draw();
        end

        function [traces, ann] = arrow(~, ZL, r, Z0, color, label, name)
            % arrow from a load to its optimal termination
            a = mns.z2gamma(ZL(1), ZL(2), Z0); b = mns.z2gamma(r.Zin(1), r.Zin(2), Z0);
            if isempty(name), grp = 'hover'; else, grp = name; end
            [m, ma] = mns.ui.Common.pointTrace(r.Zin, Z0, label, 'color', color, 'symbol', 'diamond', 'size', 14, 'ax', -26, 'ay', -24, ...
                'title', 'Optimal termination Z<sub>opt</sub>');
            m.legendgroup = grp;
            T = mns.ui.Theme;
            traces = [mns.ui.tr([a(1) b(1)], [a(2) b(2)], 'lineColor', [1 1 1], 'lineWidth', 5, 'legendgroup', grp), ...
                mns.ui.tr([a(1) b(1)], [a(2) b(2)], 'lineColor', T.INK, 'lineWidth', 2, 'dash', 'dash', 'name', name, ...
                'legendgroup', grp, 'showlegend', ~isempty(name)), ...
                mns.ui.tr(a(1), a(2), 'mode', 'markers', 'markerSize', 11, 'markerColor', T.INK, 'edgeColor', [1 1 1], ...
                'edgeWidth', 1.6, 'legendgroup', grp), m];
            ann = ma;
        end

        function draw(w)
            p = w.env(); c = w.chart();
            if isempty(p) || isempty(c) || isempty(w.Marks.traces), return; end
            T = mns.ui.Theme; W = mns.ui.W; O = char(937);
            traces = w.Marks.traces; ann = w.Marks.ann;
            shown = {};
            if ~isempty(w.Pick), shown{end+1} = {w.Pick.ZL, w.Pick.r, T.ORANGE, 'Z<sub>opt</sub>', 'Selected load, dashed to its Z<sub>opt</sub> (orange)'}; end
            if ~isempty(w.HoverZ), shown{end+1} = {w.HoverZ.ZL, w.HoverZ.r, [1 1 1], '', ''}; end
            for i = 1:numel(shown)
                s = shown{i};
                [t, a] = w.arrow(s{1}, s{2}, p.Z0, s{3}, s{4}, s{5});
                traces = [traces t]; %#ok<AGROW>
                if ~isempty(s{4}), ann = [ann a]; end %#ok<AGROW>
            end
            % key to the field: the contour spacing, or the network types present
            if ~isempty(w.Key.step)
                traces(end+1) = mns.ui.tr([], [], 'name', sprintf('Contour every %s %%', mns.jsnum(w.Key.step)), ...
                    'lineColor', [15 20 30]/255, 'lineAlpha', 0.7, 'lineWidth', 1.2, 'legendOnly', true);
            end
            for k = w.Key.kinds
                traces(end+1) = mns.ui.tr([], [], 'mode', 'markers', 'name', w.KINDS{k + 1}, 'symbol', 'square', ...
                    'markerColor', w.kindColor(k), 'legendOnly', true); %#ok<AGROW>
            end
            ttl = sprintf('%s, for a load Z<sub>L</sub> at each point. Z<sub>s</sub> = %s %s, Q<sub>L</sub> = %s, Q<sub>C</sub> = %s, Z<sub>0</sub> = %s %s', ...
                w.Q.(w.O.q){2}, W.zfmt(p.Zs), O, mns.jsnum(p.QL), mns.jsnum(p.QC), mns.jsnum(p.Z0), O);
            c.set('title', ttl, 'Z0', p.Z0, 'traces', traces, 'annotations', ann, 'hover', w.Marks.hover, 'problem', [], ...
                'legendRows', 1, 'tip', @(gx, gy) w.tip(gx, gy));
        end

        function s = evalLoad(~, ZL, p)
            r = mns.zopt(ZL, p.Zs, p.QL, p.QC);
            s = struct('ZL', ZL, 'r', r, 'kind', mns.kindOf(r, ZL));
        end
        function rows = tip(w, gx, gy)
            % hover readout: the load under the pointer, and its optimum
            rows = {};
            p = w.env();
            if isempty(p) || hypot(gx, gy) >= 1, return; end
            ZL = mns.gamma2z(gx, gy, p.Z0); h = w.evalLoad(ZL, p);
            w.HoverZ = h; w.drawSoon();
            W = mns.ui.W;
            rows = {'', ''; 'Best \eta_{tot}', [W.pc(h.r.eta_tot) ' %']; 'Z_{opt}', [W.zfmt(h.r.Zin) ' ' char(937)]; ...
                '\eta_{loss}, \eta_{match}', sprintf('%s %%, %s %%', W.pc(h.r.eta_loss), W.pc(h.r.eta_match)); ...
                'Optimal network', w.KINDS{h.kind + 1}};
        end
        function drawSoon(w)
            % the hover arrow is drawn once the pointer events of this moment are handled
            if isempty(w.DrawTimer) || ~isvalid(w.DrawTimer)
                w.DrawTimer = timer('StartDelay', 0.01, 'ExecutionMode', 'singleShot', 'TimerFcn', @(~, ~) w.draw(), 'Name', 'MNStudioLimitsDraw');
            end
            if strcmp(w.DrawTimer.Running, 'off'), start(w.DrawTimer); end
        end
    end

    methods (Static)
        function s = thousands(n)
            s = sprintf('%d', n); k = numel(s);
            for i = k - 3:-3:1, s = [s(1:i) ',' s(i+1:end)]; end
        end
    end
end
