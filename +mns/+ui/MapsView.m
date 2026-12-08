classdef MapsView < handle
    %MAPSVIEW  Single load, Efficiency maps: eta_tot, eta_loss or eta_match of
    %   any input impedance as a colored field with contours on the Smith
    %   chart, recomputed for the visible window after each zoom (port of
    %   tab_maps.js).
    %
    %   The full chart is computed once per problem and stays under every
    %   detail layer, so a zoom shows the rescaled bitmap at once and a sharp
    %   one replaces it when the pointer stops. One field job runs at a time;
    %   a request made meanwhile waits, and only the newest waits.

    properties
        App
        Chart
        O = struct('q', 'tot', 'disp', 'both', 'scale', 'fit', 'step', 'auto', 'path', true)
        Info = ''               % last range note (tests read it)
        Ctl = struct()          % toolbar controls (tests drive them)
    end
    properties (Access = private)
        Job; Raw = []; Base = []; Pend = []; Busy = false; LastKey = ''; WantBase = false
        PtTab; InfoLab; Tb; TbEnd; TbOne = true
    end
    properties (Constant, Access = private)
        NAMES = struct('tot', '&eta;<sub>tot</sub>', 'loss', '&eta;<sub>loss</sub>', 'match', '&eta;<sub>match</sub>')
        LONG = struct('tot', 'Transducer efficiency', 'loss', 'Network efficiency', 'match', 'Match efficiency')
        STEPS = {'auto', '20', '10', '5', '2', '1', '0.5', '0.2', '0.1', '0.05', '0.01'}
    end

    methods
        function v = MapsView(app, varargin)
            v.App = app; v.Job = mns.ui.Jobs;
        end

        function mount(v, page)
            W = mns.ui.W; T = mns.ui.Theme;
            g = W.grid(page, {'fit', '1x'}, {'1x'}, 'Padding', 14, 'RowSpacing', 12, 'BackgroundColor', T.BG);
            [tp, tb] = W.cardGrid(g, {57, 0}, {'fit', 'fit', 'fit', 96, 'fit', '1x', 'fit', 'fit'}, 'ColumnSpacing', 16);
            v.Tb = tb;
            v.Ctl.q = v.segField(tb, 1, 'Quantity', {'&eta;<sub>tot</sub>', '&eta;<sub>loss</sub>', '&eta;<sub>match</sub>'}, ...
                {'tot', 'loss', 'match'}, 'tot', @(x) v.opt('q', x));
            v.Ctl.disp = v.segField(tb, 2, 'Display', {'Contours', 'Gradient', 'Gradient and contours'}, ...
                {'fill', 'grad', 'both'}, 'both', @(x) v.opt('disp', x));
            v.Ctl.scale = v.segField(tb, 3, 'Scale', {'0 to 100 %', 'Fit to view'}, {'full', 'fit'}, 'fit', @(x) v.opt('scale', x));
            items = v.STEPS; items{1} = 'Auto';
            [sg, v.Ctl.step] = W.select(tb, 'Interval (%)', items, v.STEPS, 'auto');
            v.Ctl.step.ValueChangedFcn = @(s, ~) v.opt('step', s.Value);
            W.place(sg, 1, 4);
            v.Ctl.path = W.check(v.low(tb, 5), 'Network path', true, @(x) v.opt('path', x));
            v.TbEnd = [v.low(tb, 7), v.low(tb, 8)];
            W.button(v.TbEnd(1), 'Zoom to path', @() v.zoomPath());
            W.button(v.TbEnd(2), 'Full chart', @() v.Chart.reset());
            % like the web toolbar, the last buttons wrap to a second line when narrow
            tp.AutoResizeChildren = 'off'; tp.SizeChangedFcn = @(s, ~) v.wrapToolbar(s);
            m = W.grid(g, {'1x'}, {'1x', 320}, 'ColumnSpacing', 12, 'BackgroundColor', T.BG);
            [~, cg] = W.cardGrid(m, {'1x'}, {'1x'});
            v.Chart = mns.ui.SmithChart(cg, v.App, 'PageKey', 'single__maps', 'OnView', @(~) v.viewChanged());
            [~, r] = W.cardGrid(m, {22, 'fit', 'fit', 'fit', '1x'}, {'1x'}, 'Scrollable', 'on');
            W.h3(r, 'Points');
            v.PtTab = mns.ui.Table(r);
            W.note(r, ['Field recomputed after each zoom, on the Smith chart grid set in the top bar. Grey: Z<sub>in</sub> ' ...
                'not reachable. Scroll to zoom, drag to pan, double-click for the full chart. Fit to view spans the central ' ...
                '96 % of visible values.']);
            v.InfoLab = W.note(r, '');
        end

        function render(v)
            v.overlays();
            p = v.prob();
            if isempty(p), return; end
            key = mat2str([p.ZL p.Zs p.QL p.QC p.Z0 v.App.gridN()], 17);
            if ~strcmp(key, v.LastKey)
                v.LastKey = key; v.Base = []; v.Raw = []; v.WantBase = true;
                v.Job.cancel(true); v.Busy = false; v.Pend = [];
                v.requestField();
            end
        end

        function tf = busy(v), tf = v.Busy || v.WantBase || ~isempty(v.Pend); end
    end

    methods (Access = private)
        function s = segField(~, parent, col, label, labels, values, val, cb)
            % a labelled segmented control of the toolbar (.fld)
            g = mns.ui.W.grid(parent, {20, 34}, {'fit'}, 'RowSpacing', 3);
            g.Layout.Row = 1; g.Layout.Column = col;
            mns.ui.W.lab(g, label);
            s = mns.ui.W.seg(g, labels, values, val, cb);
            s.grid.Layout.Row = 2; s.grid.Layout.Column = 1;
        end
        function wrapToolbar(v, p)
            % the toolbar on one line: segments, interval, check box, two buttons,
            % seven gaps of 16 and the card padding
            segw = 0;
            for k = {'q', 'disp', 'scale'}, segw = segw + sum(cell2mat(v.Ctl.(k{1}).grid.ColumnWidth)); end
            need = segw + 96 + 130 + 118 + 92 + 7*16 + 28;
            one = p.InnerPosition(3) >= need;
            if one == v.TbOne, return; end
            v.TbOne = one;
            if one
                v.Tb.RowHeight = {57, 0}; cols = [7 8]; rows = [1 1]; rh = {20, 34};
            else
                v.Tb.RowHeight = {57, 34}; cols = [1 2]; rows = [2 2]; rh = {0, 34};
            end
            for i = 1:2
                v.TbEnd(i).Layout.Row = rows(i); v.TbEnd(i).Layout.Column = cols(i); v.TbEnd(i).RowHeight = rh;
            end
        end
        function g = low(~, parent, col)
            % a cell whose content sits on the fields' baseline, under an empty label row
            g = mns.ui.W.grid(parent, {20, 34}, {'fit'}, 'RowSpacing', 3);
            g.Layout.Row = 1; g.Layout.Column = col;
            mns.ui.W.lab(g, '');
        end
        function opt(v, k, x)
            v.O.(k) = x;
            if strcmp(k, 'path'), v.overlays(); else, v.drawField(); end
        end
        function p = prob(v)
            s = v.App.S.single; n = s.active;
            if ~isempty(n), p = struct('ZL', n.ZL, 'Zs', n.p.Zs, 'QL', n.p.QL, 'QC', n.p.QC, 'Z0', n.p.Z0);
            elseif ~isempty(s.p), p = struct('ZL', s.p.ZL, 'Zs', s.p.Zs, 'QL', s.p.QL, 'QC', s.p.QC, 'Z0', s.p.Z0);
            else, p = [];
            end
        end
        function zoomPath(v)
            n = v.App.S.single.active; if isempty(n), return; end
            g = mns.z2gamma([n.ZL(1); n.Zin(1)], [n.ZL(2); n.Zin(2)], n.p.Z0);
            m = max([max(g(:, 1)) - min(g(:, 1)), max(g(:, 2)) - min(g(:, 2)), 0.02])*0.2;
            v.Chart.zoomTo([min(g(:, 1)) - m, max(g(:, 1)) + m, min(g(:, 2)) - m, max(g(:, 2)) + m]);
        end

        % ------------------------------------------------------ field jobs
        function viewChanged(v)
            if ~isempty(v.Raw) || ~isempty(v.Base) || v.WantBase, v.requestField(); end
        end
        function q = query(v, w, n)
            q = struct('p', v.prob(), 'x0', w(1), 'x1', w(2), 'y0', w(3), 'y1', w(4), 'n', n);
        end
        function requestField(v)
            if isempty(v.prob()) || v.Chart.W < 2, return; end
            w = v.Chart.View; m = 0.06*(w(2) - w(1)); c = 1.03;
            % a small margin, and nothing beyond the unit circle
            w = [max(w(1) - m, -c), min(w(2) + m, c), max(w(3) - m, -c), min(w(4) + m, c)];
            v.Pend = v.query(w, v.App.gridN());
            v.pump();
        end
        function pump(v)
            if v.Busy, return; end
            isBase = false;
            if v.WantBase
                q = v.query([-1.03 1.03 -1.03 1.03], v.App.gridN()); isBase = true; v.WantBase = false;
            elseif ~isempty(v.Pend)
                q = v.Pend; v.Pend = [];
            else
                return;
            end
            v.Busy = true;
            t0 = tic; stamp = v.Chart.Stamp;
            v.Job.run(@mns.ui.work.field, {q}, @(type, d) v.onField(type, d, isBase, stamp, t0));
        end
        function onField(v, type, d, isBase, stamp, t0)
            switch type
                case 'field'
                    d.ms = 1000*toc(t0);
                    % a result for a view already left is dropped, so processing it
                    % cannot delay the next scroll step
                    if isBase, v.Base = d;
                    elseif stamp == v.Chart.Stamp, v.Raw = d;
                    else, return;
                    end
                    v.drawField();
                case {'end', 'error', 'cancelled'}
                    v.Busy = false; v.pump();
            end
        end

        % --------------------------------------------------------- drawing
        function drawField(v)
            f = v.Raw; if isempty(f), f = v.Base; end
            if isempty(f), return; end
            o = v.O; n = f.n; src = f.(o.q); w = v.Chart.View;
            % the scale comes from what is on screen, not from the margin around it
            ii = 1:2:n; jj = 1:2:n;
            [X, Y] = meshgrid(f.xs(ii), f.ys(jj)); Q = src(jj, ii);
            ok = X >= w(1) & X <= w(2) & Y >= w(3) & Y <= w(4) & ~isnan(Q) & X.^2 + Y.^2 < 1;
            vis = sort(100*Q(ok));
            lo = 0; hi = 100;
            if strcmp(o.scale, 'fit') && ~isempty(vis)
                % central 96 % of the visible values, so a small extreme region near
                % the rim does not compress the rest of the field into one color
                L = numel(vis);
                lo = vis(floor(0.02*(L - 1)) + 1); hi = vis(floor(0.98*(L - 1)) + 1);
                if hi - lo < 1e-3, lo = vis(1); hi = vis(end); end
                if hi - lo < 1e-6, hi = lo + 1e-3; end
            end
            if strcmp(o.step, 'auto')
                if strcmp(o.scale, 'full'), step = 10; else, step = mns.ui.MapsView.nice((hi - lo)/12); end
            else
                step = str2double(o.step);
            end
            start = floor(lo/step)*step; stop = ceil(hi/step)*step;
            dec = max(0, -floor(log10(step) + 1e-9));
            if strcmp(o.scale, 'full'), zmin = 0; zmax = 100; else, zmin = start; zmax = stop; end
            bands = 0; if strcmp(o.disp, 'fill'), bands = round((zmax - zmin)/step); end
            lv = round(start:step:(stop + 1e-9), 8);
            lines = []; labels = zeros(0, 4); ltext = {};
            detail = [];
            if ~isempty(v.Raw) && ~isequal(v.Raw, v.Base), detail = v.paint(v.Raw, zmin, zmax, bands); end
            if ~strcmp(o.disp, 'grad') && numel(lv) <= 120
                lines = mns.isolines(100*src', f.xs, f.ys, lv);
                gap = 0.16*(w(4) - w(3));
                inside = @(x, y) x > w(1) & x < w(2) & y > w(3) & y < w(4) & x.^2 + y.^2 < 0.9999;
                labels = mns.labelSpots(lines, gap, inside, (w(1) + w(2))/2, (w(3) + w(4))/2);
                ltext = arrayfun(@(l) sprintf('%.*f', dec, l), labels(:, 4), 'UniformOutput', false);
            end
            tstep = mns.ui.MapsView.nice((zmax - zmin)/9);
            ticks = (ceil(zmin/tstep)*tstep):tstep:(zmax + 1e-9);
            tdec = max(0, -floor(log10(tstep) + 1e-9));
            base = []; if ~isempty(v.Base), base = v.paint(v.Base, zmin, zmax, bands); end
            v.Chart.setLayers(struct('base', base, 'detail', detail, 'lines', lines, 'labels', labels, ...
                'labelText', {ltext}, 'bar', struct('lo', zmin, 'hi', zmax, 'ticks', ticks, 'dec', tdec, 'steps', bands, ...
                'title', [v.NAMES.(o.q) ' (%)'])));
            v.Info = sprintf('Range %.*f to %.*f %%, interval %s %%, %d %s %d points, computed in %.0f ms.', ...
                dec + 1, lo, dec + 1, hi, mns.jsnum(step), n, char(215), n, f.ms);
            v.InfoLab.Text = v.Info;
        end

        function b = paint(v, f, lo, hi, levels)
            % color a field into a bitmap; row j of the bitmap is y = ys(j)
            src = 100*f.(v.O.q);
            t = (src - lo)/(hi - lo);
            if levels, t = (floor(t*levels) + 0.5)/levels; end
            c = max(0, min(255, round(255*t))) + 1;
            nanm = isnan(src); c(nanm) = 1;
            L = uint8(round(mns.ui.Theme.lut()*255));
            rgb = reshape(L(c(:), :), [size(c) 3]);
            b = struct('rgb', rgb, 'alpha', double(~nanm), 'x0', f.xs(1), 'x1', f.xs(end), 'y0', f.ys(1), 'y1', f.ys(end), 'sharp', false);
        end

        function overlays(v)
            s = v.App.S.single; n = s.active; p = v.prob();
            if isempty(p), return; end
            C = mns.ui.Common; T = mns.ui.Theme; W = mns.ui.W; Z0 = p.Z0; O = char(937);
            traces = mns.ui.tr([], []); traces(1) = []; hover = struct('gx', {}, 'gy', {}, 'title', {}, 'rows', {});
            ann = struct('x', {}, 'y', {}, 'text', {}, 'showarrow', {}, 'ax', {}, 'ay', {}, 'size', {}, 'bg', {}, 'border', {});
            if ~isempty(n) && v.O.path
                [t, h, a] = C.pathTraces(n, Z0); traces = [traces t]; hover = [hover h]; ann = [ann a];
            end
            [t1, a1, h1] = C.pointTrace(p.ZL, Z0, 'Z<sub>L</sub>', 'color', [0 0 0], 'ax', 28, 'ay', -26, 'title', 'Load impedance');
            [t2, a2, h2] = C.pointTrace([p.Zs(1), -p.Zs(2)], Z0, 'Z<sub>s</sub>*', 'color', [0 0 0], 'symbol', 'star', 'size', 18, ...
                'ax', 30, 'ay', 26, 'title', 'Conjugate of the source impedance');
            traces = [traces t1 t2]; ann = [ann a1 a2]; hover = [hover h1 h2];
            if ~isempty(n)
                [t3, a3, h3] = C.pointTrace(n.Zin, Z0, 'Z<sub>in</sub>', 'color', C.styleOf(n).color, 'ax', -32, 'ay', 28, 'title', 'Input impedance');
                traces = [traces t3]; ann = [ann a3]; hover = [hover h3];
            end
            if ~isempty(s.closed)
                op = s.closed.opt;
                [t4, a4, h4] = C.pointTrace(op.Zin, Z0, 'Z<sub>opt</sub>', 'color', T.ORANGE, 'symbol', 'diamond', 'ax', -30, 'ay', -28, ...
                    'title', 'Closed-form optimum', 'rows', {'\eta_{tot}', [W.pc(op.eta_tot) ' %']});
                traces = [traces t4]; ann = [ann a4]; hover = [hover h4];
            end
            q = v.O.q;
            ttl = sprintf('%s %s versus input impedance, Z<sub>L</sub> = %s %s, Q<sub>L</sub> = %s, Q<sub>C</sub> = %s, Z<sub>0</sub> = %s %s', ...
                v.LONG.(q), v.NAMES.(q), W.zfmt(p.ZL), O, mns.jsnum(p.QL), mns.jsnum(p.QC), mns.jsnum(p.Z0), O);
            v.Chart.set('title', ttl, 'Z0', Z0, 'traces', traces, 'annotations', ann, 'hover', hover, 'problem', p, 'legendRows', 0);
            dash = char(8211);
            rows = {'Z<sub>L</sub>', W.zfmt(p.ZL), dash; 'Z<sub>s</sub>*', W.zfmt([p.Zs(1), -p.Zs(2)]), dash};
            if ~isempty(n), rows(end+1, :) = {'Z<sub>in</sub>', W.zfmt(n.Zin), W.pc(n.eta_tot)}; end
            if ~isempty(s.closed), rows(end+1, :) = {'Z<sub>opt</sub>', W.zfmt(s.closed.opt.Zin), W.pc(s.closed.opt.eta_tot)}; end
            v.PtTab.set({'Point', ['Z (' O ')'], '&eta;<sub>tot</sub> (%)'}, rows, 'align', 'lrr');
        end
    end

    methods (Static)
        function r = nice(x)
            p = 10^floor(log10(x)); m = x/p;
            if m < 1.5, k = 1; elseif m < 3, k = 2; elseif m < 7, k = 5; else, k = 10; end
            r = k*p;
        end
    end
end
