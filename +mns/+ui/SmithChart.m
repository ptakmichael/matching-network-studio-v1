classdef SmithChart < handle
    %SMITHCHART  Interactive Smith chart in the reflection plane (port of smith.js).
    %
    %   This class alone owns the view. Wheel and drag events change the view,
    %   and the axes limits follow; nothing else can move the chart. The
    %   efficiency field is a bitmap placed by its own window: during a zoom the
    %   existing bitmap is rescaled, and a sharper one replaces it after the
    %   pointer stops (onView, after SETTLE seconds). The grid is regenerated
    %   for the visible window, so constant-r and constant-x lines stay present
    %   at any depth, and hover values are computed at the pointer.

    properties (Constant)
        FULL = [-1.14 1.14 -1.14 1.14]
        MIN_SPAN = 2e-5
        MAX_SPAN = 3.2
        SETTLE = 0.13
        LINE = mns.ui.Theme.hex('#c9ced6')
        LINE2 = mns.ui.Theme.hex('#8f97a3')
        DASH = struct('solid', '-', 'dash', '--', 'dot', ':', 'dashdot', '-.', 'longdash', '--')
    end

    properties
        View = [-1.14 1.14 -1.14 1.14]        % x0 x1 y0 y1
        OnView = []
        OnPick = []
        OnLeave = []                           % the pointer left the plot while a tip showed
        Data = struct('traces', [], 'hover', [], 'annotations', [], 'title', '', 'problem', [], 'Z0', 50, ...
            'tip', [], 'legendRows', 0)
        Layers = []                            % base, detail, lines, labels, bar
        BarOnly = []
        Stamp = 0
        Hidden = {}
        PageKey = ''                           % page this chart lives on
        App
    end
    properties (SetAccess = private)
        Box; Root; Title; PlotPanel; Ax; BarAx; LegAx; Btns
        W = 0; H = 0
        Want = [-1.14 1.14 -1.14 1.14]       % the window asked for; the view is it fitted to the plot
    end
    properties (Access = private)
        hDisk; hBase; hDetail; hLines; hHalo; hLab; hMask; hGrid; hRim; hTags
        hTraces = gobjects(0); hAnn = gobjects(0); hAnnLine = gobjects(0); hTip
        LinePool = gobjects(0)     % trace lines, reused from draw to draw
        Drawn = false
        AnnData = []
        SettleTimer
        Drag = []
        LegItems = {}
    end

    methods
        function c = SmithChart(parent, app, varargin)
            T = mns.ui.Theme; W = mns.ui.W;
            c.App = app;
            for i = 1:2:numel(varargin), c.(varargin{i}) = varargin{i+1}; end
            c.Box = uipanel(parent, 'BorderType', 'none', 'BackgroundColor', [1 1 1]);
            c.Root = W.grid(c.Box, {28, '1x', 0}, {'1x', 0});
            c.Title = W.label(c.Root, '', 'FontSize', T.SZ_TITLE, 'WordWrap', 'off'); W.place(c.Title, 1, [1 2]);
            c.Title.Interpreter = 'html';
            c.PlotPanel = uipanel(c.Root, 'BorderType', 'none', 'BackgroundColor', [1 1 1], 'AutoResizeChildren', 'off', ...
                'SizeChangedFcn', @(~, ~) c.resize());
            W.place(c.PlotPanel, 2, 1);
            c.Ax = axes(c.PlotPanel, 'Units', 'pixels', 'Position', [1 1 10 10], 'Visible', 'off', 'XLim', c.View(1:2), ...
                'YLim', c.View(3:4), 'SortMethod', 'childorder', 'Clipping', 'on', 'HitTest', 'off', 'PickableParts', 'none', ...
                'Colormap', T.lut(), 'XLimMode', 'manual', 'YLimMode', 'manual', 'ZLimMode', 'manual', ...
                'XTickMode', 'manual', 'YTickMode', 'manual', 'ZTickMode', 'manual');
            c.Ax.Toolbar = []; disableDefaultInteractivity(c.Ax); hold(c.Ax, 'on');
            c.Ax.Interactions = [];
            ax = c.Ax; no = {'HitTest', 'off', 'PickableParts', 'none'};
            c.hDisk = patch(ax, cos(linspace(0, 2*pi, 361)), sin(linspace(0, 2*pi, 361)), T.hex('#dfe2e7'), 'EdgeColor', 'none', 'Visible', 'off', no{:});
            c.hBase = image(ax, 'XData', [0 1], 'YData', [0 1], 'CData', zeros(2, 2, 3), 'Visible', 'off', no{:});
            c.hDetail = image(ax, 'XData', [0 1], 'YData', [0 1], 'CData', zeros(2, 2, 3), 'Visible', 'off', no{:});
            try, c.hBase.Interpolation = 'bilinear'; c.hDetail.Interpolation = 'bilinear'; catch, end
            c.hLines = line(ax, NaN, NaN, 'Color', [15 20 30 0.55*255]/255, 'LineWidth', 0.68, no{:});
            c.hGrid = line(ax, NaN, NaN, 'Color', c.LINE, 'LineWidth', 0.75, no{:});
            c.hHalo = gobjects(0); c.hLab = gobjects(0);
            c.hMask = patch(ax, NaN, NaN, [1 1 1], 'EdgeColor', 'none', no{:});
            c.hRim = line(ax, cos(linspace(0, 2*pi, 721)), sin(linspace(0, 2*pi, 721)), 'Color', c.LINE2, 'LineWidth', 1.05, no{:});
            c.hTags = gobjects(0);
            c.hTip = text(ax, 0, 0, '', 'Visible', 'off', 'BackgroundColor', [1 1 1], 'EdgeColor', T.hex('#9aa3b0'), ...
                'Margin', 5, 'FontName', T.FONT, 'FontUnits', 'pixels', 'FontSize', 14, 'Interpreter', 'tex', ...
                'VerticalAlignment', 'top', 'Clipping', 'off', 'Color', T.INK, no{:});
            % zoom and export buttons, top right of the plot
            c.Btns = [uibutton(c.PlotPanel, 'Text', '+', 'FontSize', 15, 'FontName', T.FONT, 'BackgroundColor', [1 1 1], 'Tooltip', 'Zoom in', ...
                'ButtonPushedFcn', @(~, ~) c.zoomCenter(1/1.6)), ...
                uibutton(c.PlotPanel, 'Text', char(8722), 'FontSize', 15, 'FontName', T.FONT, 'BackgroundColor', [1 1 1], 'Tooltip', 'Zoom out', ...
                'ButtonPushedFcn', @(~, ~) c.zoomCenter(1.6)), ...
                uibutton(c.PlotPanel, 'Text', 'PNG', 'FontSize', 15, 'FontName', T.FONT, 'BackgroundColor', [1 1 1], ...
                'ButtonPushedFcn', @(~, ~) c.png())];
            % color bar and legend
            barPanel = uipanel(c.Root, 'BorderType', 'none', 'BackgroundColor', [1 1 1], 'AutoResizeChildren', 'off', ...
                'SizeChangedFcn', @(s, ~) c.layoutBar(s)); W.place(barPanel, 2, 2);
            c.BarAx = axes(barPanel, 'Units', 'pixels', 'Position', [1 1 92 100], 'Visible', 'off', 'HitTest', 'off', ...
                'PickableParts', 'none', 'XLim', [0 92], 'YLim', [0 100], 'Colormap', T.lut());
            c.BarAx.Toolbar = []; disableDefaultInteractivity(c.BarAx); hold(c.BarAx, 'on');
            legPanel = uipanel(c.Root, 'BorderType', 'none', 'BackgroundColor', [1 1 1], 'AutoResizeChildren', 'off', ...
                'SizeChangedFcn', @(s, ~) c.layoutLegend(s)); W.place(legPanel, 3, [1 2]);
            c.LegAx = axes(legPanel, 'Units', 'pixels', 'Position', [1 1 100 30], 'Visible', 'off', 'XLim', [0 100], 'YLim', [0 30]);
            c.LegAx.Toolbar = []; disableDefaultInteractivity(c.LegAx); hold(c.LegAx, 'on');
            c.SettleTimer = timer('StartDelay', c.SETTLE, 'ExecutionMode', 'singleShot', 'TimerFcn', @(~, ~) c.fireView(), ...
                'Name', 'MNStudioSettle', 'ErrorFcn', @(~, ~) []);
            if ~isempty(app), app.registerChart(c); end
        end
        function delete(c)
            if ~isempty(c.SettleTimer) && isvalid(c.SettleTimer), stop(c.SettleTimer); delete(c.SettleTimer); end
        end

        % -------------------------------------------------------------- API
        function set(c, varargin)
            % set(field, value, ...): traces, hover, annotations, title, problem, Z0, tip, legendRows
            d = c.Data;
            for i = 1:2:numel(varargin), d.(varargin{i}) = varargin{i+1}; end
            if c.Drawn && isequal(d, c.Data), return; end      % nothing to redraw
            old = c.Data; c.Data = d; c.Drawn = true;
            if ~strcmp(c.Title.Text, d.title), c.Title.Text = d.title; end
            if ~isfield(old, 'traces') || ~isequal(old.traces, d.traces) || ~isequal(old.annotations, d.annotations)
                c.drawTraces();
            end
            if ~isfield(old, 'traces') || ~isequal(old.traces, d.traces) || ~isequal(old.legendRows, d.legendRows)
                c.drawLegend();
            end
        end
        function setLayers(c, L)
            c.Layers = L;
            c.drawLayers();
            c.drawBar();
            c.drawGrid();
        end
        function bar(c, b)
            % a color bar without a field, for colored markers
            c.BarOnly = b; c.drawBar();
        end
        function zoomTo(c, v)
            c.Want = v; c.View = c.fit(v); c.Stamp = c.Stamp + 1; c.applyView(); c.settleNow();
        end
        function reset(c), c.zoomTo(c.FULL); end
        function tf = isFull(c)
            v = c.View; tf = v(4) - v(3) > 2.2 && v(2) - v(1) > 2.2;
        end
        function zoomAt(c, gx, gy, k)
            v = c.View; span = (v(2) - v(1))*k;
            if span < c.MIN_SPAN*(c.W/max(c.H, 1)) && k < 1, return; end
            if v(4) - v(3) >= c.MAX_SPAN && v(2) - v(1) >= c.MAX_SPAN && k > 1, return; end
            c.View = [gx + (v(1) - gx)*k, gx + (v(2) - gx)*k, gy + (v(3) - gy)*k, gy + (v(4) - gy)*k];
            c.Stamp = c.Stamp + 1;
            c.clamp(); c.Want = c.View; c.applyView(); c.settle();
        end
        function zoomCenter(c, k)
            v = c.View; c.zoomAt((v(1) + v(2))/2, (v(3) + v(4))/2, k);
        end
        function panTo(c, v)
            c.View = v; c.Stamp = c.Stamp + 1; c.clamp(); c.Want = c.View; c.applyView(); c.settle();
        end
        function settleNow(c)
            stop(c.SettleTimer);
            if ~isempty(c.OnView), c.OnView(c.View); end
        end
        function [gx, gy] = toG(c, px, py)
            % pixel inside the plot (from its top left) to the reflection plane
            v = c.View; gx = v(1) + (v(2) - v(1))*px/c.W; gy = v(4) - (v(4) - v(3))*py/c.H;
        end

        % ------------------------------------------- pointer, from the App
        function [inside, gx, gy] = pointer(c)
            p = c.Ax.CurrentPoint; gx = p(1, 1); gy = p(1, 2); v = c.View;
            inside = gx >= v(1) && gx <= v(2) && gy >= v(3) && gy <= v(4);
        end
        function wheel(c, count)
            [in, gx, gy] = c.pointer();
            if ~in, return; end
            c.hideTip();
            dy = max(-300, min(300, 100*count));
            c.zoomAt(gx, gy, exp(dy*0.0016));
        end
        function down(c, figPt, selType)
            [in, gx, gy] = c.pointer();
            if ~in, return; end
            v = c.View; px = (gx - v(1))/(v(2) - v(1))*c.W; py = (v(4) - gy)/(v(4) - v(3))*c.H;
            if py < 40 && px > c.W - 150, return; end       % the zoom and PNG buttons
            if strcmp(selType, 'open'), c.reset(); c.Drag = []; return; end
            c.Drag = struct('p', figPt, 'p0', figPt, 'v', c.View, 'g', [gx gy]);
            c.hideTip();
        end
        function tf = move(c, figPt)
            % returns true when the chart handled the motion
            tf = false;
            if ~isempty(c.Drag)
                v = c.Drag.v; kx = (v(2) - v(1))/c.W; ky = (v(4) - v(3))/c.H;
                dx = -(figPt(1) - c.Drag.p(1))*kx; dy = -(figPt(2) - c.Drag.p(2))*ky;
                c.View = [v(1) + dx, v(2) + dx, v(3) + dy, v(4) + dy];
                c.Stamp = c.Stamp + 1; c.clamp(); c.Want = c.View; c.applyView(); c.settle();
                tf = true; return;
            end
            [in, gx, gy] = c.pointer();
            if ~in, c.hideTip(); return; end
            c.hover(gx, gy); tf = true;
        end
        function up(c, figPt)
            if isempty(c.Drag), return; end
            d = c.Drag; c.Drag = [];
            if ~isempty(c.OnPick) && hypot(figPt(1) - d.p0(1), figPt(2) - d.p0(2)) < 4 && hypot(d.g(1), d.g(2)) < 1
                c.OnPick(d.g(1), d.g(2));
            end
        end
        function hideTip(c)
            if isvalid(c.hTip) && strcmp(c.hTip.Visible, 'on')
                c.hTip.Visible = 'off';
                if ~isempty(c.OnLeave), c.OnLeave(); end
            end
        end

        % --------------------------------------------------------- export
        function png(c, file)
            if nargin < 2
                [f, p] = uiputfile('*.png', 'Save the chart as PNG', 'smith_chart.png');
                if isequal(f, 0), return; end
                file = fullfile(p, f);
            end
            set(c.Btns, 'Visible', 'off'); c.hideTip();
            cleanup = onCleanup(@() set(c.Btns, 'Visible', 'on'));
            exportapp_(c.Box, file);
            function exportapp_(obj, file)
                exportgraphics(obj, file, 'Resolution', 192, 'BackgroundColor', 'white');
            end
        end
    end

    methods (Access = private)
        function resize(c)
            if isempty(c.PlotPanel) || isempty(c.Ax) || isempty(c.Btns), return; end
            pos = c.PlotPanel.Position; w = pos(3); h = pos(4);
            if w < 2 || h < 2, return; end
            first = c.W < 2;
            c.W = w; c.H = h;
            c.Ax.Position = [1 1 w h];
            bw = [32 32 50]; x = w - 8;
            for i = 3:-1:1, x = x - bw(i); c.Btns(i).Position = [x, h - 36, bw(i), 30]; x = x - 4; end
            c.View = c.fit(c.Want);
            c.applyView();
            % the first real size: whoever waits for a view can now ask for one
            if first, c.settleNow(); end
        end
        function v = fit(c, v)
            % expand a window to the aspect ratio of the plot
            if c.W < 2, return; end
            dx = v(2) - v(1); dy = v(4) - v(3); want = c.W/c.H;
            if dx/dy < want, e = (dy*want - dx)/2; v = [v(1) - e, v(2) + e, v(3), v(4)];
            else, e = (dx/want - dy)/2; v = [v(1), v(2), v(3) - e, v(4) + e]; end
        end
        function clamp(c)
            v = c.View; sx = v(2) - v(1); sy = v(4) - v(3);
            dx = max(0, v(1) + sx/2 - 1.25) + min(0, v(1) + sx/2 + 1.25);
            dy = max(0, v(3) + sy/2 - 1.25) + min(0, v(3) + sy/2 + 1.25);
            if dx || dy, c.View = [v(1) - dx, v(2) - dx, v(3) - dy, v(4) - dy]; end
        end
        function settle(c)
            stop(c.SettleTimer); start(c.SettleTimer);
        end
        function fireView(c)
            if ~isvalid(c) || isempty(c.Ax) || ~isvalid(c.Ax), return; end      % closed meanwhile
            if ~isempty(c.OnView), c.OnView(c.View); end
        end
        function applyView(c)
            v = c.fit(c.View); c.View = v;
            c.Ax.XLim = v(1:2); c.Ax.YLim = v(3:4);
            c.drawGrid();
            c.drawMask();
            c.placeAnnotations();
            c.placeLabels();
        end

        % ----------------------------------------------------------- field
        function drawLayers(c)
            L = c.Layers;
            on = ~isempty(L);
            c.hDisk.Visible = on;
            if ~on
                c.hBase.Visible = 'off'; c.hDetail.Visible = 'off'; c.hLines.XData = NaN; c.hLines.YData = NaN;
                c.placeLabels(); return;
            end
            c.putImage(c.hBase, L.base); c.putImage(c.hDetail, L.detail);
            if isfield(L, 'lines') && ~isempty(L.lines)
                [X, Y] = segXY(L.lines);
                c.hLines.XData = X; c.hLines.YData = Y;
            else
                c.hLines.XData = NaN; c.hLines.YData = NaN;
            end
            c.placeLabels();
            function [X, Y] = segXY(lines)
                S = vertcat(lines.seg);
                if isempty(S), X = NaN; Y = NaN; return; end
                S = double(S); m = size(S, 1);
                X = reshape([S(:, 1) S(:, 3) NaN(m, 1)]', 1, []);
                Y = reshape([S(:, 2) S(:, 4) NaN(m, 1)]', 1, []);
            end
        end
        function putImage(~, h, b)
            if isempty(b), h.Visible = 'off'; return; end
            n = size(b.rgb, 2); m = size(b.rgb, 1);
            dx = (b.x1 - b.x0)/n; dy = (b.y1 - b.y0)/m;
            set(h, 'XData', [b.x0 + dx/2, b.x1 - dx/2], 'YData', [b.y0 + dy/2, b.y1 - dy/2], 'CData', b.rgb, 'AlphaData', b.alpha, 'Visible', 'on');
            if isfield(b, 'sharp') && b.sharp, try, h.Interpolation = 'nearest'; catch, end
            else, try, h.Interpolation = 'bilinear'; catch, end, end
        end
        function placeLabels(c)
            % contour labels: white text with a dark halo, turned along the line
            L = c.Layers;
            if isempty(L) || ~isfield(L, 'labels') || isempty(L.labels), n = 0; else, n = size(L.labels, 1); end
            made = false;
            while numel(c.hLab) < n
                c.hHalo(end+1) = text(c.Ax, 0, 0, '', 'Color', [15 20 30]/255, 'FontName', mns.ui.Theme.FONT, 'FontUnits', 'pixels', ...
                    'FontSize', 13, 'FontWeight', 'bold', 'HorizontalAlignment', 'center', 'VerticalAlignment', 'middle', 'HitTest', 'off', 'PickableParts', 'none');
                c.hLab(end+1) = text(c.Ax, 0, 0, '', 'Color', [1 1 1], 'FontName', mns.ui.Theme.FONT, 'FontUnits', 'pixels', ...
                    'FontSize', 13, 'HorizontalAlignment', 'center', 'VerticalAlignment', 'middle', 'HitTest', 'off', 'PickableParts', 'none');
                made = true;
            end
            if made, c.restack(); end
            v = c.View;
            for i = 1:numel(c.hLab)
                if i > n, c.hLab(i).Visible = 'off'; c.hHalo(i).Visible = 'off'; continue; end
                s = L.labels(i, :); x = s(1); y = s(2);
                vis = x >= v(1) && x <= v(2) && y >= v(3) && y <= v(4);
                ang = s(3)*180/pi;
                set([c.hHalo(i) c.hLab(i)], 'Position', [x y 0], 'Rotation', ang, 'String', L.labelText{i}, 'Visible', vis);
            end
        end
        function drawMask(c)
            % white outside the unit circle: the field, its contours and labels stay inside
            v = c.View; m = 0.02*(v(2) - v(1));
            R = [v(1) - m, v(2) + m, v(3) - m, v(4) + m];
            a = linspace(0, 2*pi, 721);
            span = v(2) - v(1);
            if span < 0.6
                % dense samples where the view meets the rim
                cxv = (v(1) + v(2))/2; cyv = (v(3) + v(4))/2; a0 = atan2(cyv, cxv); w = min(pi, 3*span);
                a = unique([a, mod(a0 + linspace(-w, w, 801), 2*pi)]);
                a = sort(a); a = [a a(1) + 2*pi];
            end
            cx = cos(a); cy = sin(a);
            X = [R(1) R(2) R(2) R(1) R(1) 1 fliplr(cx) 1 R(1)];
            Y = [R(3) R(3) R(4) R(4) R(3) 0 fliplr(cy) 0 R(3)];
            on = ~isempty(c.Layers);
            if on, set(c.hMask, 'XData', X, 'YData', Y, 'Visible', 'on'); else, c.hMask.Visible = 'off'; end
        end

        % ------------------------------------------------------------ grid
        function drawGrid(c)
            g = mns.ui.SmithChart.gridLines(c.View);
            onField = ~isempty(c.Layers);
            if onField, col = [1 1 1 0.42]; else, col = c.LINE; end
            set(c.hGrid, 'XData', g.X, 'YData', g.Y, 'Color', col);
            n = numel(g.lab); grew = false;
            while numel(c.hTags) < n
                c.hTags(end+1) = text(c.Ax, 0, 0, '', 'FontName', mns.ui.Theme.FONT, 'FontUnits', 'pixels', 'FontSize', 13, ...
                    'HorizontalAlignment', 'center', 'VerticalAlignment', 'middle', 'Margin', 1, 'Clipping', 'off', ...
                    'HitTest', 'off', 'PickableParts', 'none');
                grew = true;
            end
            if grew, c.restack(); end
            if onField, bg = [0.47 0.5 0.56]; fg = [1 1 1]; else, bg = [1 1 1]; fg = mns.ui.Theme.INK2; end
            v = c.View; sx = c.W/(v(2) - v(1)); sy = c.H/(v(4) - v(3));
            for i = 1:numel(c.hTags)
                if i > n, c.hTags(i).Visible = 'off'; continue; end
                a = g.lab(i);
                px = (a.x - v(1))*sx; py = (v(4) - a.y)*sy;
                vis = ~(px < -30 || py < -12 || px > c.W + 30 || py > c.H + 12);
                set(c.hTags(i), 'Position', [a.x a.y 0], 'String', a.text, 'BackgroundColor', bg, 'Color', fg, 'Visible', vis);
            end
        end

        % ---------------------------------------------------------- traces
        function drawTraces(c)
            % lines are reused from a pool; only the rare color-scale scatter is made anew
            delete(c.hTraces(isvalid(c.hTraces) & ~ismember(c.hTraces, c.LinePool)));
            c.hTraces = gobjects(0); used = 0; pool0 = numel(c.LinePool); ann0 = numel(c.hAnn);
            t = c.Data.traces;
            for i = 1:numel(t)
                q = t(i);
                if q.legendOnly, continue; end
                if ~isempty(q.legendgroup) && any(strcmp(c.Hidden, q.legendgroup)), continue; end
                if ~isempty(q.name) && isempty(q.legendgroup) && any(strcmp(c.Hidden, q.name)), continue; end
                if contains(q.mode, 'lines')
                    col = q.lineColor; if q.lineAlpha < 1, col = [col q.lineAlpha]; end
                    [h, used] = c.poolLine(used);
                    set(h, 'XData', q.x, 'YData', q.y, 'Color', col, 'LineWidth', 0.75*q.lineWidth, ...
                        'LineStyle', c.DASH.(q.dash), 'Marker', 'none', 'Visible', 'on');
                    c.hTraces(end+1) = h;
                end
                if contains(q.mode, 'markers')
                    [mk, k] = mns.ui.SmithChart.symbolOf(q.symbol);
                    if size(q.markerColor, 2) == 3 && size(q.markerColor, 1) == 1
                        ec = q.edgeColor; if isempty(ec), ec = 'none'; end
                        fc = q.markerColor; if strcmp(mk, 'x'), ec = fc; fc = 'none'; end
                        [h, used] = c.poolLine(used);
                        lc = fc; if ischar(lc), lc = ec; end
                        set(h, 'XData', q.x, 'YData', q.y, 'Color', lc, 'LineStyle', 'none', 'Marker', mk, 'MarkerSize', k*0.75*q.markerSize, ...
                            'MarkerFaceColor', fc, 'MarkerEdgeColor', ec, 'LineWidth', 0.75*max(q.edgeWidth, 0.5), 'Visible', 'on');
                        c.hTraces(end+1) = h;
                    else
                        % values through the color scale
                        v = double(q.markerColor(:)'); lo = min(v); hi = max(v); if hi <= lo, hi = lo + 1; end
                        cidx = round(255*(v - lo)/(hi - lo)) + 1; L = mns.ui.Theme.lut();
                        c.hTraces(end+1) = scatter(c.Ax, q.x, q.y, (0.75*q.markerSize)^2, L(cidx, :), 'filled', mk, ...
                            'HitTest', 'off', 'PickableParts', 'none');
                    end
                end
            end
            set(c.LinePool(used+1:end), 'Visible', 'off');
            c.drawAnnotations();
            % new objects are made on top: put traces, notes and tip back in order
            if numel(c.LinePool) > pool0 || numel(c.hAnn) > ann0 || numel(c.hTraces) > used, c.restack(); end
        end
        function [h, used] = poolLine(c, used)
            used = used + 1;
            if used > numel(c.LinePool)
                c.LinePool(used) = line(c.Ax, NaN, NaN, 'HitTest', 'off', 'PickableParts', 'none');
            end
            h = c.LinePool(used);
        end
        function drawAnnotations(c)
            % text objects are reused; extra ones are hidden
            A = c.Data.annotations; c.AnnData = A; T = mns.ui.Theme;
            for i = 1:numel(A)
                a = A(i);
                ec = a.border; if isempty(ec), ec = 'none'; end
                if i > numel(c.hAnn)
                    c.hAnnLine(i) = line(c.Ax, NaN, NaN, 'Color', T.hex('#6b7380'), 'LineWidth', 0.75, 'HitTest', 'off', 'PickableParts', 'none');
                    c.hAnn(i) = text(c.Ax, 0, 0, '', 'FontName', T.FONT, 'FontUnits', 'pixels', 'Margin', 2, 'Color', T.INK, ...
                        'HorizontalAlignment', 'center', 'VerticalAlignment', 'middle', 'Interpreter', 'tex', 'Clipping', 'on', ...
                        'HitTest', 'off', 'PickableParts', 'none');
                end
                set(c.hAnnLine(i), 'XData', [a.x a.x], 'YData', [a.y a.y], 'Visible', a.showarrow);
                set(c.hAnn(i), 'Position', [a.x a.y 0], 'String', mns.ui.tex(a.text), 'FontSize', a.size, ...
                    'BackgroundColor', a.bg, 'EdgeColor', ec, 'Visible', 'on');
            end
            set(c.hAnn(numel(A)+1:end), 'Visible', 'off'); set(c.hAnnLine(numel(A)+1:end), 'Visible', 'off');
            c.restack();
            c.placeAnnotations();
        end
        function placeAnnotations(c)
            % arrow offsets are in pixels, so positions follow the view
            A = c.AnnData; if isempty(A) || c.W < 2, return; end
            v = c.View; kx = (v(2) - v(1))/c.W; ky = (v(4) - v(3))/c.H;
            for i = 1:numel(A)
                a = A(i);
                if ~isvalid(c.hAnn(i)), continue; end
                if a.showarrow, tx = a.x + a.ax*kx; ty = a.y - a.ay*ky; else, tx = a.x; ty = a.y; end
                c.hAnn(i).Position = [tx ty 0];
                inView = tx > v(1) - 40*kx && tx < v(2) + 40*kx && ty > v(3) - 20*ky && ty < v(4) + 20*ky;
                c.hAnn(i).Visible = inView;
                if a.showarrow, set(c.hAnnLine(i), 'XData', [a.x tx], 'YData', [a.y ty], 'Visible', inView); end
            end
        end
        function restack(c)
            % stacking: field, contours, grid, labels, mask, rim, tags, traces, notes, tip
            % one assignment of the child order (uistack costs tens of ms a call)
            % Children lists the uppermost first; within each set the last drawn is uppermost
            vf = @(h) flip(h(isvalid(h)));
            top = [c.hTip; vf(c.hAnn(:)); vf(c.hAnnLine(:)); vf(c.hTraces(:)); c.hTags(:); c.hRim; c.hMask];
            ch = c.Ax.Children;
            rest = ch(~ismember(ch, top));
            order = [top(ismember(top, ch)); rest];
            if ~isequal(order, ch), c.Ax.Children = order; end
        end

        % ----------------------------------------------------------- hover
        function hover(c, gx, gy)
            d = c.Data; v = c.View; sx = c.W/(v(2) - v(1));
            near = []; bd = 12;
            for i = 1:numel(d.hover)
                h = d.hover(i); q = hypot((h.gx - gx)*sx, (h.gy - gy)*sx);
                if q < bd, bd = q; near = h; end
            end
            inside = hypot(gx, gy) < 1;
            if ~inside && isempty(near), c.hideTip(); return; end
            if inside, px = gx; py = gy; else, px = near.gx; py = near.gy; end
            rows = {}; title = '';
            if ~isempty(near)
                title = near.title;
                if ~isempty(near.rows), rows = [rows; near.rows; {'', ''}]; end
            end
            z = mns.gamma2z(px, py, d.Z0); m = hypot(px, py);
            O = char(937);
            rows = [rows; {'Z', [mns.ui.W.zfmt(z) ' ' O]}; {char(915), sprintf('%.4f %s %.1f%s', m, char(8736), atan2(py, px)*180/pi, char(176))}];
            if m < 1
                if m > 0.9, vs = sprintf('%.1f', (1 + m)/(1 - m)); else, vs = sprintf('%.2f', (1 + m)/(1 - m)); end
            else, vs = char(8211); end
            rows = [rows; {'VSWR', vs}];
            if ~isempty(d.tip)
                extra = d.tip(px, py);
                if ~isempty(extra), rows = [rows; extra]; end
            elseif ~isempty(d.problem)
                f = mns.fieldAt(d.problem, px, py);
                if ~isempty(f)
                    pv = @(q) pvs(q);
                    rows = [rows; {['\eta_{tot}'], pv(f.eta_tot)}; {['\eta_{loss}'], pv(f.eta_loss)}; {['\eta_{match}'], pv(f.eta_match)}];
                end
            end
            lines = cell(size(rows, 1) + ~isempty(title), 1); k = 0;
            if ~isempty(title), k = 1; lines{1} = ['{\bf ' mns.ui.tex(title) '}']; end
            for i = 1:size(rows, 1)
                k = k + 1;
                if isempty(rows{i, 1}) && isempty(rows{i, 2}), lines{k} = ' ';
                else, lines{k} = [texc(rows{i, 1}) '  ' texc(rows{i, 2})]; end
            end
            % place beside the pointer, inside the plot
            kx = (v(2) - v(1))/c.W; ky = (v(4) - v(3))/c.H;
            c.hTip.String = lines; c.hTip.Visible = 'on';
            c.hTip.HorizontalAlignment = 'left'; c.hTip.VerticalAlignment = 'top';
            % the tip's size from its text: reading Extent would wait for the
            % renderer at every mouse move
            plain = regexprep(lines, '\\[a-zA-Z]+|[{}_^]', '');
            wPx = 7.6*max(cellfun(@numel, plain)) + 12; hPx = 18*numel(lines) + 10;
            x = gx + 16*kx; y = gy - 14*ky;
            if x + wPx*kx > v(2), c.hTip.HorizontalAlignment = 'right'; x = gx - 14*kx; end
            if y - hPx*ky < v(3), c.hTip.VerticalAlignment = 'bottom'; y = gy + 10*ky; end
            c.hTip.Position = [x, y, 0];
            function s = pvs(q)
                if isfinite(q), s = sprintf('%.2f %%', 100*q); else, s = 'not reachable'; end
            end
            function s = texc(s)
                if contains(s, '\') || contains(s, '_{'), return; end   % already TeX
                s = mns.ui.tex(s);
            end
        end

        % ------------------------------------------------------ color bar
        function layoutBar(c, p)
            if isempty(c.BarAx) || ~isvalid(c.BarAx), return; end   % sized while being built
            pos = p.Position; c.BarAx.Position = [1 1 max(pos(3), 2) max(pos(4), 2)];
            c.BarAx.XLim = [0 max(pos(3), 2)]; c.BarAx.YLim = [0 max(pos(4), 2)];
            c.drawBar();
        end
        function drawBar(c)
            b = []; if ~isempty(c.Layers) && isfield(c.Layers, 'bar'), b = c.Layers.bar; end
            if isempty(b), b = c.BarOnly; end
            if isempty(b)
                if ~isequal(c.Root.ColumnWidth{2}, 0), c.Root.ColumnWidth{2} = 0; end
                return;
            end
            % opening the column resizes the bar panel, whose SizeChangedFcn draws again
            if ~isequal(c.Root.ColumnWidth{2}, 92), c.Root.ColumnWidth{2} = 92; end
            ax = c.BarAx; delete(ax.Children);
            % the panel may have been sized while its column was closed
            pos = getpixelposition(ax.Parent); wb = max(pos(3), 2); hb = max(pos(4), 2);
            if ~isequal(ax.XLim, [0 wb]) || ~isequal(ax.YLim, [0 hb])
                ax.Position = [1 1 wb hb]; ax.XLim = [0 wb]; ax.YLim = [0 hb];
            end
            H = ax.YLim(2); y0 = 14; y1 = H - 14; x = 6; w = 16;
            n = 256; f = (0:n-1)'/(n-1);
            if isfield(b, 'steps') && b.steps > 0, f = (floor(f*b.steps) + 0.5)/b.steps; f = min(f, 1); end
            L = mns.ui.Theme.lut(); idx = max(1, min(256, round(255*f) + 1));
            % two columns, so the pixel width is defined: edges at x and x + w
            dy = (y1 - y0)/n;
            image(ax, 'XData', [x + w/4, x + 3*w/4], 'YData', [y0 + dy/2, y1 - dy/2], 'CData', repmat(reshape(L(idx, :), n, 1, 3), 1, 2), 'HitTest', 'off');
            T = mns.ui.Theme;
            for t = b.ticks(:)'
                y = y0 + (t - b.lo)/(b.hi - b.lo)*(y1 - y0);
                if y < y0 - 1 || y > y1 + 1, continue; end
                line(ax, [x + w, x + w + 4], [y y], 'Color', T.AXIS, 'LineWidth', 0.75);
                text(ax, x + w + 7, y, sprintf('%.*f', b.dec, t), 'FontName', T.FONT, 'FontUnits', 'pixels', 'FontSize', T.SZ_TICK, ...
                    'Color', T.INK2, 'VerticalAlignment', 'middle');
            end
            % turned a quarter clockwise, the text's top faces the bar
            text(ax, ax.XLim(2) - 6, H/2, mns.ui.tex(b.title), 'Rotation', -90, 'FontName', T.FONT, 'FontUnits', 'pixels', ...
                'FontSize', T.SZ_AXIS, 'Color', T.INK, 'HorizontalAlignment', 'center', 'VerticalAlignment', 'top', 'Interpreter', 'tex');
        end

        % --------------------------------------------------------- legend
        function layoutLegend(c, p)
            if isempty(c.LegAx) || ~isvalid(c.LegAx), return; end
            pos = p.Position; c.LegAx.Position = [1 1 max(pos(3), 2) max(pos(4), 2)];
            c.LegAx.XLim = [0 max(pos(3), 2)]; c.LegAx.YLim = [0 max(pos(4), 2)];
            c.drawLegend(false);
        end
        function drawLegend(c, relayout)
            if nargin < 2, relayout = true; end
            d = c.Data; ax = c.LegAx;
            delete(ax.Children); c.LegItems = {};
            items = [];
            seen = {};
            if d.legendRows > 0
                for i = 1:numel(d.traces)
                    t = d.traces(i);
                    if isempty(t.name) || ~(t.showlegend || t.legendOnly) || any(strcmp(seen, t.name)), continue; end
                    seen{end+1} = t.name; items = [items t]; %#ok<AGROW>
                end
            end
            if isempty(items)
                if relayout && ~isequal(c.Root.RowHeight{3}, 0), c.Root.RowHeight{3} = 0; end
                return;
            end
            T = mns.ui.Theme; Wd = ax.XLim(2); x = 8; row = 0; rh = 24;
            pos = zeros(numel(items), 2);
            for i = 1:numel(items)
                t = items(i);
                % width estimate: swatch, gap, text
                wtxt = 7.6*numel(regexprep(t.name, '<[^>]*>', '')) + 4;
                wsw = 30; if ~contains(t.mode, 'lines') || isempty(t.mode), wsw = 16; end
                wi = wsw + 6 + wtxt + 16;
                if x + wi > Wd && x > 8, row = row + 1; x = 8; end
                pos(i, :) = [x, row]; x = x + wi;
            end
            nrow = row + 1; Hn = 10 + nrow*rh;
            if relayout && ~isequal(c.Root.RowHeight{3}, Hn), c.Root.RowHeight{3} = Hn; end
            H = ax.YLim(2);
            for i = 1:numel(items)
                t = items(i); k = t.legendgroup; if isempty(k), k = t.name; end
                off = any(strcmp(c.Hidden, k)) && ~t.legendOnly;
                alpha = 1 - 0.6*off;
                x = pos(i, 1); y = H - 8 - rh*pos(i, 2) - rh/2;
                hs = gobjects(0);
                if contains(t.mode, 'lines') && ~contains(t.mode, 'markers')
                    col = t.lineColor; if numel(col) == 3, col = [col alpha]; end
                    hs(end+1) = line(ax, [x + 1, x + 29], [y y], 'Color', col, 'LineWidth', 0.75*min(3, t.lineWidth), ...
                        'LineStyle', c.DASH.(t.dash)); %#ok<AGROW>
                    tx = x + 36;
                else
                    [mk, kk] = mns.ui.SmithChart.symbolOf(t.symbol);
                    fc = t.markerColor; if size(fc, 1) ~= 1 || numel(fc) ~= 3, fc = [0.53 0.53 0.53]; end
                    ec = t.edgeColor; if isempty(ec) || isequal(ec, [1 1 1]), ec = T.INK; end
                    hs(end+1) = line(ax, x + 8, y, 'LineStyle', 'none', 'Marker', mk, 'MarkerSize', kk*min(9, 0.75*max(8, t.markerSize)), ...
                        'MarkerFaceColor', fc, 'MarkerEdgeColor', ec); %#ok<AGROW>
                    tx = x + 22;
                end
                hs(end+1) = text(ax, tx, y, mns.ui.tex(t.name), 'FontName', T.FONT, 'FontUnits', 'pixels', 'FontSize', 14, ...
                    'Color', [T.INK*(1 - 0.6*off) + 0.6*off*[1 1 1]], 'VerticalAlignment', 'middle', 'Interpreter', 'tex'); %#ok<AGROW>
                if ~t.legendOnly
                    set(hs, 'ButtonDownFcn', @(~, ~) c.toggle(k), 'HitTest', 'on', 'PickableParts', 'visible');
                end
            end
        end
        function toggle(c, k)
            if any(strcmp(c.Hidden, k)), c.Hidden(strcmp(c.Hidden, k)) = []; else, c.Hidden{end+1} = k; end
            c.drawTraces(); c.drawLegend(false);
        end
    end

    methods (Static)
        function [m, k] = symbolOf(s)
            % MATLAB marker for a Plotly symbol, and a size factor that matches the area
            switch s
                case 'square', m = 's'; k = 0.95;
                case 'diamond', m = 'd'; k = 1.15;
                case 'triangle-up', m = '^'; k = 1.05;
                case 'star', m = 'p'; k = 1.5;
                case 'x', m = 'x'; k = 1;
                otherwise, m = 'o'; k = 1;
            end
        end

        function g = gridLines(v)
            % constant-r and constant-x arcs for a window (port of gridLines)
            span = max(v(2) - v(1), v(4) - v(3));
            if span > 1.4
                rs = [0.2 0.5 1 2 5];
                xs = [-5 -2 -1 -0.5 -0.2 0 0.2 0.5 1 2 5];
            else
                [I, J] = ndgrid(0:16, 0:16);
                gx = v(1) + (v(2) - v(1))*I(:)/16; gy = v(3) + (v(4) - v(3))*J(:)/16;
                in = hypot(gx, gy) < 0.999999;
                if any(in)
                    z = mns.gamma2z(gx(in), gy(in), 1);
                    rs = mns.ui.SmithChart.ticks(max(min(z(:, 1)), 1e-6), max(z(:, 1)), 6);
                    xs = mns.ui.SmithChart.xTicks(min(z(:, 2)), max(z(:, 2)), 6);
                else
                    rs = []; xs = [];
                end
            end
            X = {}; Y = {}; lab = struct('x', {}, 'y', {}, 'text', {});
            fmt = @(q) mns.jsnum(mns.toPrecision(q, 3));
            for r = rs
                cx = r/(1 + r); rad = 1/(1 + r);
                arcs = mns.ui.SmithChart.clipCircle(cx, 0, rad, v);
                for a = 1:size(arcs, 1), [X{end+1}, Y{end+1}] = arc(cx, 0, rad, arcs(a, :)); end %#ok<AGROW>
                gx = (r - 1)/(r + 1);
                if gx >= v(1) && gx <= v(2) && v(3) <= 0 && v(4) >= 0
                    lab(end+1) = struct('x', gx, 'y', 0, 'text', fmt(r)); %#ok<AGROW>
                elseif ~isempty(arcs)
                    t = 0.5*(arcs(1, 1) + arcs(1, 2));
                    lab(end+1) = struct('x', cx + rad*cos(t), 'y', rad*sin(t), 'text', ['r ' fmt(r)]); %#ok<AGROW>
                end
            end
            for x = xs
                if x == 0
                    if v(3) <= 0 && v(4) >= 0, X{end+1} = [max(v(1), -1) min(v(2), 1) NaN]; Y{end+1} = [0 0 NaN]; end %#ok<AGROW>
                    continue;
                end
                cy = 1/x; rad = abs(1/x);
                arcs = mns.ui.SmithChart.clipCircle(1, cy, rad, v);
                for a = 1:size(arcs, 1), [X{end+1}, Y{end+1}] = arc(1, cy, rad, arcs(a, :)); end %#ok<AGROW>
                rx = (x*x - 1)/(x*x + 1); ry = 2*x/(x*x + 1);
                if x > 0, sg = '+'; else, sg = char(8722); end
                if span > 1.4
                    lab(end+1) = struct('x', rx*1.055, 'y', ry*1.055, 'text', [sg 'j' fmt(abs(x))]); %#ok<AGROW>
                elseif ~isempty(arcs)
                    t = 0.5*(arcs(1, 1) + arcs(1, 2));
                    lab(end+1) = struct('x', 1 + rad*cos(t), 'y', cy + rad*sin(t), 'text', [sg 'j' fmt(abs(x))]); %#ok<AGROW>
                end
            end
            if isempty(X), g.X = NaN; g.Y = NaN; else, g.X = [X{:}]; g.Y = [Y{:}]; end
            % drop labels that would touch one already placed
            keep = struct('x', {}, 'y', {}, 'text', {}); sx = 0.075*(v(2) - v(1)); sy = 0.04*(v(4) - v(3));
            for i = 1:numel(lab)
                a = lab(i); ok = true;
                for j = 1:numel(keep)
                    if abs(a.x - keep(j).x) < sx && abs(a.y - keep(j).y) < sy, ok = false; break; end
                end
                if ok, keep(end+1) = a; end %#ok<AGROW>
            end
            g.lab = keep;
            function [x, y] = arc(cx, cy, r, ab)
                t = ab(1) + (ab(2) - ab(1))*(0:56)/56;
                x = [cx + r*cos(t), NaN]; y = [cy + r*sin(t), NaN];
            end
        end
        function arcs = clipCircle(cx, cy, r, v)
            % arcs [a b] of the circle inside the window and inside the unit disc
            cuts = [0, 2*pi];
            for side = 1:4
                if side <= 2, d = v(side) - cx; else, d = v(side) - cy; end
                if abs(d) > r, continue; end
                b = acos(d/r);
                if side <= 2, as = [b, -b]; else, as = [pi/2 - b, pi/2 + b]; end
                cuts = [cuts, mod(as + 4*pi, 2*pi)]; %#ok<AGROW>
            end
            dc = hypot(cx, cy);
            if dc > 1e-12 && dc < 1 + r && dc > abs(1 - r)
                a0 = atan2(-cy, -cx); q = (r*r + dc*dc - 1)/(2*r*dc);
                if abs(q) <= 1, b = acos(q); cuts = [cuts, mod([a0 + b, a0 - b] + 4*pi, 2*pi)]; end
            end
            cuts = sort(cuts);
            a = cuts(1:end-1); b = cuts(2:end);
            keep = b - a >= 1e-9;
            a = a(keep); b = b(keep);
            m = 0.5*(a + b); mx = cx + r*cos(m); my = cy + r*sin(m);
            ok = mx >= v(1) & mx <= v(2) & my >= v(3) & my <= v(4) & hypot(mx, my) <= 1 + 1e-9;
            arcs = [a(ok)', b(ok)'];
        end
        function s = niceStep(raw)
            p = 10^floor(log10(raw)); m = raw/p;
            if m < 1.5, k = 1; elseif m < 3, k = 2; elseif m < 7, k = 5; else, k = 10; end
            s = k*p;
        end
        function out = ticks(a, b, target)
            out = [];
            if ~(b > a), return; end
            if a > 0 && b/a > 6
                for e = floor(log10(a)):ceil(log10(b))
                    for m = [1 2 5], v = m*10^e; if v >= a && v <= b, out(end+1) = v; end, end %#ok<AGROW>
                end
                return;
            end
            s = mns.ui.SmithChart.niceStep((b - a)/target);
            v = ceil(a/s)*s;
            while v <= b + 1e-12*abs(b)
                out(end+1) = mns.toPrecision(v, 10); v = v + s; %#ok<AGROW>
            end
        end
        function out = xTicks(a, b, target)
            if a >= 0, out = mns.ui.SmithChart.ticks(max(a, 1e-9), b, target); return; end
            if b <= 0, out = -mns.ui.SmithChart.ticks(max(-b, 1e-9), -a, target); return; end
            m = max(-a, b);
            t = mns.ui.SmithChart.ticks(m/500, m, target);
            pos = t(t <= b); neg = -t(-t >= a);
            out = [fliplr(neg), 0, pos];
        end
    end
end
