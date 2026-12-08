classdef App < handle
    %APP  Application shell: four workflows, the inputs they share, navigation,
    %   status and background jobs (port of shell.js).
    %
    %   The application is four independent workflows. Each owns its inputs (left
    %   panel), its results and its views; nothing computed in one appears in
    %   another unless the user sends it there.

    properties (Constant)
        GRID_STOPS = [41 61 91 121 181 241 361]
        RENDER_GAP = 0.25       % seconds between renders while results stream in
        DEFAULTS = struct('zsr', '50', 'zsx', '0', 'ql', '50', 'qc', '1000', 'f0', '433', 'z0', '50', ...
            'zlr', '0.2404', 'zlx', '90.56', 'n', '2-4', 'topo', 'all', 'grid', 4)
        ENV_KEYS = {'zsr', 'zsx', 'ql', 'qc', 'f0', 'z0'}
        HEADER_TABS = [122 103 111 86]       % widths of the workflow tabs, as on the web page
    end

    properties
        Fig
        WS = {}                 % workflow objects, in tab order
        S                       % results the workflows share by hand-off
        Saved                   % stored inputs
        Cur = struct('ws', '', 'view', struct())
    end
    properties (Access = private)
        Tabs = struct('id', {}, 'label', {}, 'top', {}, 'bot', {}, 'hit', {})
        SubGrid
        SubTabs = {}
        Sides = struct()
        SideBuilt = struct()    % per workflow: its side panel has been built
        Pages = struct()        % key -> struct(panel, view, mounted, dirty)
        PageBox
        Status = struct()
        StatusLbl
        BarTrack
        BarFill
        CancelBtn
        Slider
        SliderOut
        EnvFields = {}          % {key, editfield}
        RenderTimer
        PendingRender = false
        Busy = false
        Charts = {}
        DragChart = []
        WarmTimer
        LastRender = []
        WarmSteps = {}
        WarmPanel = []
    end

    methods
        function app = App(varargin)
            app.S = struct('single', struct('p', [], 'closed', [], 'nets', [], 'geo', [], 'geoLevels', [], 'active', [], 'key', ''), ...
                'set', struct('data', [], 'cfg', [], 'nets', [], 'limits', [], 'req', [], 'active', [], 'key', ''), ...
                'tol', struct('id', ''));
            app.loadPrefs();
            app.build(varargin{:});
        end

        function delete(app)
            for i = 1:numel(app.WS)
                try, app.WS{i}.cancel(); catch, end
            end
            if ~isempty(app.RenderTimer) && isvalid(app.RenderTimer), stop(app.RenderTimer); delete(app.RenderTimer); end
            if ~isempty(app.WarmTimer) && isvalid(app.WarmTimer), stop(app.WarmTimer); delete(app.WarmTimer); end
            if ~isempty(app.Fig) && isvalid(app.Fig), delete(app.Fig); end
        end

        % ------------------------------------------------------------ inputs
        function v = stored(app, k)
            v = app.Saved.(k);
        end
        function store(app, k, v)
            app.Saved.(k) = v;
            try, setpref('MNStudio', 'inputs', app.Saved); catch, end
        end
        function e = readEnv(app)
            % source, components, frequency and chart reference, validated
            e = struct('Zs', [app.num('zsr', 'the source impedance'), app.num('zsx', 'the source impedance')], ...
                'QL', app.num('ql', 'Q_L'), 'QC', app.num('qc', 'Q_C'), 'f0', app.num('f0', 'the frequency')*1e6, ...
                'Z0', app.num('z0', 'the chart Z0'));
            O = char(937);
            if ~(e.Z0 > 0), error('mns:input', 'Chart Z0 must be above 0 %s.', O); end
            if ~(e.Zs(1) > 0), error('mns:input', 'Source resistance must be above 0 %s.', O); end
            if ~(e.QL > 0) || ~(e.QC > 0), error('mns:input', 'Component Q must be above 0.'); end
            if ~(e.f0 > 0), error('mns:input', 'Frequency must be above 0.'); end
        end
        function k = envKey(app)
            k = strjoin(cellfun(@(q) strtrim(char(string(app.Saved.(q)))), app.ENV_KEYS, 'UniformOutput', false), '|');
        end
        function n = gridN(app)
            n = app.GRID_STOPS(app.gridIdx());
        end

        function envFields(app, g, ws, withF0)
            % the source and component fields of one workflow's panel; every
            % copy shows the same value
            if nargin < 4, withF0 = true; end
            mns.ui.W.h2(g, ['Source impedance, Z<sub>s</sub>']);
            r = mns.ui.W.grid(g, {'fit'}, {'1x', '1x'}, 'ColumnSpacing', 8);
            app.envField(r, 'zsr', ['R (' char(937) ')'], ws);
            app.envField(r, 'zsx', ['X (' char(937) ')'], ws);
            mns.ui.W.h2(g, 'Components');
            r = mns.ui.W.grid(g, {'fit'}, {'1x', '1x'}, 'ColumnSpacing', 8);
            app.envField(r, 'ql', 'Inductor Q<sub>L</sub>', ws);
            app.envField(r, 'qc', 'Capacitor Q<sub>C</sub>', ws);
            r = mns.ui.W.grid(g, {'fit'}, {'1x', '1x'}, 'ColumnSpacing', 8);
            if withF0, app.envField(r, 'f0', 'Frequency (MHz)', ws); end
            f = app.envField(r, 'z0', ['Chart Z<sub>0</sub> (' char(937) ')'], ws);
            if ~withF0, f.Layout.Column = 1; end
        end

        % ------------------------------------------------------- navigation
        function invalidate(app, varargin)
            % mark views as needing a redraw: a workflow id marks all its views
            keys = fieldnames(app.Pages);
            for i = 1:numel(varargin)
                n = strrep(varargin{i}, ':', '__');
                for k = 1:numel(keys)
                    if strcmp(keys{k}, n) || startsWith(keys{k}, [n '__'])
                        app.Pages.(keys{k}).dirty = true;
                    end
                end
            end
            app.scheduleRender();
        end
        function tf = isCurrent(app, key)
            tf = strcmp(app.pageKey(), strrep(key, ':', '__'));
        end
        function idle(app)
            % after the first solve: load the plotting code the other pages
            % use, so the first visit to each is not slow. One small step per
            % timer tick: events in between are handled as usual.
            if ~isempty(app.WarmTimer), return; end
            app.WarmTimer = timer('StartDelay', 0.3, 'Period', 0.12, 'ExecutionMode', 'fixedSpacing', 'BusyMode', 'drop', ...
                'Name', 'MNStudioWarm', 'TimerFcn', @(~, ~) app.warmStep(), 'ErrorFcn', @(~, e) fprintf(2, 'warm: %s\n', e.Data.message));
            start(app.WarmTimer);
        end
        function showWs(app, id, view)
            if nargin > 2 && ~isempty(view), app.Cur.view.(id) = view; end
            app.Cur.ws = id;
            app.ws(id);                                  % its side panel, built on first use
            for i = 1:numel(app.WS)
                w = app.WS{i}; on = strcmp(w.id, id);
                t = app.Tabs(i);
                if on, t.label.BackgroundColor = mns.ui.Theme.HEAD2; t.label.FontColor = [1 1 1]; t.label.FontWeight = 'bold';
                    t.bot.BackgroundColor = mns.ui.Theme.TABLINE; t.top.BackgroundColor = mns.ui.Theme.HEAD2;
                else, t.label.BackgroundColor = mns.ui.Theme.HEAD; t.label.FontColor = mns.ui.Theme.HEADTXT; t.label.FontWeight = 'normal';
                    t.bot.BackgroundColor = mns.ui.Theme.HEAD; t.top.BackgroundColor = mns.ui.Theme.HEAD; end
                app.Sides.(w.id).Visible = on;
            end
            app.buildSubnav();
            app.showView(app.Cur.view.(id));
            w = app.ws(id);
            if ismethod(w, 'shown'), w.shown(); end
            app.showStatus();
        end
        function showView(app, vid)
            app.Cur.view.(app.Cur.ws) = vid;
            key = app.pageKey();
            for i = 1:numel(app.SubTabs)
                t = app.SubTabs{i}; on = strcmp(t.id, vid);
                if on, t.label.FontColor = mns.ui.Theme.INK; t.label.FontWeight = 'bold'; t.bot.BackgroundColor = mns.ui.Theme.ACCENT;
                else, t.label.FontColor = mns.ui.Theme.INK2; t.label.FontWeight = 'normal'; t.bot.BackgroundColor = [1 1 1]; end
            end
            keys = fieldnames(app.Pages);
            app.mountPage(key);
            for k = 1:numel(keys)
                pg = app.Pages.(keys{k});
                if pg.mounted, pg.panel.Visible = strcmp(keys{k}, key); end
            end
            app.renderView(key);
            v = app.Pages.(key).view;
            if ismethod(v, 'shown'), v.shown(); end
        end
        function w = ws(app, id)
            % a workflow, with its side panel built (the panels are built on
            % first use, so the window opens with only the first one)
            w = [];
            for i = 1:numel(app.WS)
                if strcmp(app.WS{i}.id, id), w = app.WS{i}; app.ensureSide(w); return; end
            end
        end
        function ensureSide(app, w)
            if app.SideBuilt.(w.id), return; end
            app.SideBuilt.(w.id) = true;
            g = app.Sides.(w.id);
            w.buildSide(g);
            g.RowHeight = repmat({'fit'}, 1, numel(g.Children));
            if ismethod(w, 'sideReady'), w.sideReady(); end
        end

        % ----------------------------------------------------------- status
        function status(app, ws, text, frac)
            if nargin < 4, frac = []; end
            app.Status.(ws) = struct('text', text, 'frac', frac);
            if strcmp(ws, app.Cur.ws), app.showStatus(); end
        end
        function s = statusOf(app, ws)
            if isfield(app.Status, ws), s = app.Status.(ws); else, s = struct('text', '', 'frac', []); end
        end
        function registerChart(app, c)
            app.Charts{end+1} = c;
        end
        function c = activeChart(app)
            % the chart on the page on screen, if any
            c = []; key = app.pageKey();
            for i = 1:numel(app.Charts)
                q = app.Charts{i};
                if isvalid(q) && strcmp(q.PageKey, key) && q.Box.Visible, c = q; return; end
            end
        end
        function t = navTargets(app)
            % what a click on the top tabs and the page tabs lands on (the
            % interface tests press them)
            t = struct('tabs', struct(), 'pages', struct());
            for i = 1:numel(app.Tabs), t.tabs.(app.Tabs(i).id) = app.Tabs(i).hit; end
            for i = 1:numel(app.SubTabs), t.pages.(app.SubTabs{i}.id) = app.SubTabs{i}.hit; end
            t.grid = app.Slider; t.cancel = app.CancelBtn;
        end
        function flushRender(app)
            % render pending views now (tests call this; the timer does it otherwise)
            app.PendingRender = false;
            app.renderView(app.pageKey());
        end
    end

    methods (Access = private)
        function v = num(app, k, what)
            s = strtrim(char(string(app.Saved.(k)))); v = str2double(s);
            if isempty(s) || ~isfinite(v), error('mns:input', 'Enter a number for %s.', what); end
        end
        function i = gridIdx(app)
            g = app.Saved.grid; if ischar(g) || isstring(g), g = str2double(g); end
            if ~isfinite(g), g = 0; end
            i = min(numel(app.GRID_STOPS), max(1, round(g) + 1));
        end
        function loadPrefs(app)
            app.Saved = app.DEFAULTS;
            try
                if ispref('MNStudio', 'inputs')
                    p = getpref('MNStudio', 'inputs');
                    f = fieldnames(app.DEFAULTS);
                    for i = 1:numel(f), if isfield(p, f{i}), app.Saved.(f{i}) = p.(f{i}); end, end
                end
            catch
            end
        end
        function k = pageKey(app)
            k = [app.Cur.ws '__' app.Cur.view.(app.Cur.ws)];
        end
        function f = envField(app, parent, k, label, ws)
            [g, f] = mns.ui.W.field(parent, label, app.Saved.(k));
            f.Tag = [ws '-' k];
            f.ValueChangingFcn = @(s, e) app.envEdited(k, e.Value, s);
            f.ValueChangedFcn = @(s, e) app.envEdited(k, s.Value, s);
            app.EnvFields(end+1, :) = {k, f};
            f = g;
        end
        function envEdited(app, k, v, src)
            app.store(k, v);
            for i = 1:size(app.EnvFields, 1)
                if strcmp(app.EnvFields{i, 1}, k) && app.EnvFields{i, 2} ~= src, app.EnvFields{i, 2}.Value = v; end
            end
            for i = 1:numel(app.WS)
                w = app.WS{i};
                if app.SideBuilt.(w.id) && ismethod(w, 'envChanged'), w.envChanged(); end
            end
        end

        function scheduleRender(app)
            % many invalidations in one burst cost one render; while results
            % stream in, renders come at most every RENDER_GAP seconds
            if app.PendingRender, return; end
            app.PendingRender = true;
            if isempty(app.RenderTimer) || ~isvalid(app.RenderTimer)
                app.RenderTimer = timer('StartDelay', 0.02, 'ExecutionMode', 'singleShot', 'BusyMode', 'queue', ...
                    'TimerFcn', @(~, ~) app.timedRender(), 'Name', 'MNStudioRender');
            end
            if strcmp(app.RenderTimer.Running, 'off')
                since = Inf; if ~isempty(app.LastRender), since = toc(app.LastRender); end
                app.RenderTimer.StartDelay = round(max(0.02, app.RENDER_GAP - since), 3);
                start(app.RenderTimer);
            end
        end
        function timedRender(app)
            if ~isvalid(app) || isempty(app.Fig) || ~isvalid(app.Fig), return; end
            app.flushRender();
            app.LastRender = tic;
        end
        function renderView(app, key)
            if ~isfield(app.Pages, key), return; end
            pg = app.Pages.(key);
            if ~pg.dirty || ~pg.mounted, return; end
            app.Pages.(key).dirty = false;
            pg.view.render();
        end
        function mountPage(app, key)
            pg = app.Pages.(key);
            if pg.mounted, return; end
            pg.panel = uipanel(app.PageBox, 'BorderType', 'none', 'BackgroundColor', mns.ui.Theme.BG);
            pg.panel.Layout.Row = 1; pg.panel.Layout.Column = 1;
            pg.view.mount(pg.panel);
            pg.mounted = true; pg.dirty = true;
            app.Pages.(key) = pg;
        end

        function onGrid(app, v, final)
            i = round(v); app.Slider.Value = i;
            n = app.GRID_STOPS(i + 1);
            app.SliderOut.Text = sprintf('%d %s %d', n, char(215), n);
            if final && i ~= app.gridIdx() - 1
                app.store('grid', i);
                for k = 1:numel(app.WS)
                    w = app.WS{k};
                    if app.SideBuilt.(w.id) && ismethod(w, 'gridChanged'), w.gridChanged(); end
                end
            end
        end
        function showStatus(app)
            s = app.statusOf(app.Cur.ws); busy = ~isempty(s.frac);
            app.StatusLbl.Text = s.text;
            app.BarTrack.Visible = busy; app.CancelBtn.Visible = busy;
            if busy
                w = max(0, min(1, s.frac));
                app.BarFill.Position = [0 0 max(0.01, 120*w) 6];
            end
        end
        function cancelCurrent(app)
            w = app.ws(app.Cur.ws);
            if ismethod(w, 'cancel'), w.cancel(); end
        end

        % ------------------------------------------------------------ build
        function build(app, varargin)
            T = mns.ui.Theme; W = mns.ui.W;
            app.WS = {mns.ui.SingleWs(app), mns.ui.SetWs(app), mns.ui.TolWs(app), mns.ui.LimitsWs(app)};
            sz = get(groot, 'ScreenSize');
            pos = [max(1, (sz(3) - 1600)/2), max(40, (sz(4) - 1000)/2), min(1600, sz(3) - 20), min(1000, sz(4) - 80)];
            app.Fig = uifigure('Name', 'Matching Network Studio', 'Position', pos, 'Color', T.BG, 'Theme', 'light', ...
                'Visible', 'off', 'AutoResizeChildren', 'off', 'DeleteFcn', @(~, ~) app.delete(), varargin{:});
            root = W.grid(app.Fig, {54, '1x'}, {312, 1, '1x'}, 'BackgroundColor', T.BG);
            % header
            nT = numel(app.WS);
            head = W.grid(root, {'1x'}, [{18, 294}, num2cell(app.HEADER_TABS(1:nT)), {'1x', 'fit', 'fit'}], 'BackgroundColor', T.HEAD);
            W.place(head, 1, [1 3]);
            b = W.label(head, 'Matching Network Studio', 'FontSize', 18, 'FontWeight', 'bold', 'FontColor', [1 1 1], 'WordWrap', 'off');
            W.place(b, 1, 2);
            for i = 1:nT
                w = app.WS{i};
                cell_ = W.grid(head, {3, '1x', 3}, {'1x'}, 'BackgroundColor', T.HEAD); W.place(cell_, 1, 2 + i);
                top = W.rule(cell_, T.HEAD); W.place(top, 1, 1);
                lbl = W.label(cell_, w.label, 'FontSize', 15.5, 'FontColor', T.HEADTXT, 'HorizontalAlignment', 'center', ...
                    'BackgroundColor', T.HEAD, 'WordWrap', 'off', 'Tooltip', w.hint); W.place(lbl, 2, 1);
                bot = W.rule(cell_, T.HEAD); W.place(bot, 3, 1);
                ov = W.overlay(cell_, @() app.showWs(w.id)); W.place(ov, [1 3], 1); ov.Tooltip = w.hint;
                app.Tabs(i) = struct('id', w.id, 'label', lbl, 'top', top, 'bot', bot, 'hit', ov);
            end
            % Smith chart grid control
            gc = W.grid(head, {9, 36, 9}, {1, 16, 'fit', 10, 170, 10, 78, 16, 1}, 'BackgroundColor', T.HEAD);
            W.place(gc, 1, 3 + nT + 1);
            W.place(W.rule(gc, T.HEADLINE), 2, 1); W.place(W.rule(gc, T.HEADLINE), 2, 9);
            tip = 'Points per axis of every grid over the Smith chart: the Dijkstra solver, the efficiency maps and the Limits map. Closed-form results and ladders use no grid.';
            l = W.label(gc, 'Smith chart grid', 'FontSize', 14, 'FontColor', T.HEADTXT, 'WordWrap', 'off', 'Tooltip', tip); W.place(l, 2, 3);
            app.Slider = uislider(gc, 'Limits', [0 numel(app.GRID_STOPS) - 1], 'MajorTicks', 0:numel(app.GRID_STOPS) - 1, ...
                'MajorTickLabels', repmat({''}, 1, numel(app.GRID_STOPS)), 'MinorTicks', [], 'Value', app.gridIdx() - 1, ...
                'FontColor', T.HEADTXT, 'Tooltip', tip, ...
                'ValueChangingFcn', @(~, e) app.onGrid(e.Value, false), 'ValueChangedFcn', @(s, ~) app.onGrid(s.Value, true));
            W.place(app.Slider, 2, 5);
            n = app.gridN();
            app.SliderOut = W.label(gc, sprintf('%d %s %d', n, char(215), n), 'FontSize', 14, 'FontWeight', 'bold', 'FontColor', [1 1 1], 'WordWrap', 'off');
            W.place(app.SliderOut, 2, 7);
            % status
            st = W.grid(head, {'1x', 6, 6, 6, '1x'}, {18, 'fit', 12, 120, 12, 'fit', 18}, 'BackgroundColor', T.HEAD);
            W.place(st, 1, 3 + nT + 2);
            app.StatusLbl = W.label(st, '', 'FontSize', 14, 'FontColor', T.HEADTXT, 'WordWrap', 'off'); W.place(app.StatusLbl, [1 5], 2);
            app.BarTrack = uipanel(st, 'BackgroundColor', T.HEADLINE, 'BorderType', 'none', 'Visible', 'off'); W.place(app.BarTrack, 3, 4);
            app.BarFill = uipanel(app.BarTrack, 'BackgroundColor', T.TABLINE, 'BorderType', 'none', 'Position', [0 0 1 6]);
            app.CancelBtn = uibutton(st, 'Text', 'Cancel', 'FontName', T.FONT, 'FontSize', 14, 'BackgroundColor', T.HEAD, ...
                'FontColor', [1 1 1], 'Visible', 'off', 'ButtonPushedFcn', @(~, ~) app.cancelCurrent());
            W.place(app.CancelBtn, [2 4], 6);
            % side panels
            side = W.grid(root, {'1x'}, {'1x'}); W.place(side, 2, 1);
            W.place(W.rule(root, T.LINE), 2, 2);
            for i = 1:nT
                w = app.WS{i};
                g = uigridlayout(side, 'Scrollable', 'on', 'Padding', [16 20 16 14], 'RowSpacing', 8, 'ColumnSpacing', 8, ...
                    'BackgroundColor', T.PANEL, 'ColumnWidth', {'1x'}, 'Visible', 'off');
                W.place(g, 1, 1);
                app.Sides.(w.id) = g; app.SideBuilt.(w.id) = false;
            end
            % main: second-level navigation over the pages
            main = W.grid(root, {44, 1, '1x'}, {'1x'}, 'BackgroundColor', T.BG); W.place(main, 2, 3);
            app.SubGrid = W.grid(main, {'1x'}, {14, '1x'}); W.place(app.SubGrid, 1, 1);
            W.place(W.rule(main, T.LINE), 2, 1);
            container = W.grid(main, {'1x'}, {'1x'}, 'BackgroundColor', T.BG); W.place(container, 3, 1);
            app.PageBox = container;
            for i = 1:nT
                w = app.WS{i};
                app.Cur.view.(w.id) = w.views(1).id;
                for v = w.views
                    app.Pages.([w.id '__' v.id]) = struct('panel', [], 'view', v.view, 'mounted', false, 'dirty', true);
                end
            end
            app.Fig.WindowScrollWheelFcn = @(~, e) app.onWheel(e);
            app.Fig.WindowButtonDownFcn = @(f, ~) app.onDown(f);
            app.Fig.WindowButtonMotionFcn = @(f, ~) app.onMove(f);
            app.Fig.WindowButtonUpFcn = @(f, ~) app.onUp(f);
            app.showWs(app.WS{1}.id);
            app.Fig.Visible = 'on';
            % the window is drawn before any computation starts: the pool's
            % workers would otherwise take the processor from its first drawing
            drawnow;
            for i = 1:nT, if ismethod(app.WS{i}, 'start'), app.WS{i}.start(); end, end
        end
        function warmStep(app)
            if ~isvalid(app) || isempty(app.Fig) || ~isvalid(app.Fig), return; end
            try
                if isempty(app.WarmPanel)
                    app.WarmPanel = uipanel(app.Fig, 'Visible', 'off', 'Units', 'pixels', 'Position', [1 1 480 360], 'AutoResizeChildren', 'off');
                    app.WarmSteps = mns.ui.Plot.warm(app.WarmPanel);
                    return;
                end
                f = app.WarmSteps{1}; app.WarmSteps(1) = [];
                f();
            catch e
                fprintf(2, 'warm step: %s\n', e.message);
                app.WarmSteps = {};
            end
            if isempty(app.WarmSteps)
                if isvalid(app.WarmPanel), delete(app.WarmPanel); end
                stop(app.WarmTimer);
            end
        end

        % pointer events go to the chart on screen
        function onWheel(app, e)
            c = app.activeChart(); if ~isempty(c), c.wheel(e.VerticalScrollCount); end
        end
        function onDown(app, f)
            c = app.activeChart(); app.DragChart = [];
            if ~isempty(c), c.down(f.CurrentPoint, f.SelectionType); app.DragChart = c; end
        end
        function onMove(app, f)
            c = app.DragChart; if isempty(c), c = app.activeChart(); end
            if ~isempty(c), c.move(f.CurrentPoint); end
        end
        function onUp(app, f)
            c = app.DragChart; app.DragChart = [];
            if ~isempty(c), c.up(f.CurrentPoint); end
        end

        function buildSubnav(app)
            T = mns.ui.Theme; W = mns.ui.W;
            delete(app.SubGrid.Children);
            w = app.ws(app.Cur.ws);
            app.SubTabs = {};
            if numel(w.views) == 1
                app.SubGrid.ColumnWidth = {14, '1x'};
                l = W.label(app.SubGrid, w.views(1).label, 'FontSize', 15, 'FontWeight', 'bold', 'WordWrap', 'off');
                W.place(l, 1, 2);
                return;
            end
            widths = cellfun(@(s) 28 + 8.2*numel(s), {w.views.label}, 'UniformOutput', false);
            app.SubGrid.ColumnWidth = [{14}, reshape([widths; repmat({4}, 1, numel(widths))], 1, []), {'1x'}];
            for i = 1:numel(w.views)
                v = w.views(i);
                c = W.grid(app.SubGrid, {'1x', 2}, {'1x'}); W.place(c, 1, 2*i);
                lbl = W.label(c, v.label, 'FontSize', 15, 'FontColor', T.INK2, 'HorizontalAlignment', 'center', 'WordWrap', 'off');
                W.place(lbl, 1, 1);
                bot = W.rule(c, [1 1 1]); W.place(bot, 2, 1);
                ov = W.overlay(c, @() app.showView(v.id)); W.place(ov, [1 2], 1);
                app.SubTabs{end+1} = struct('id', v.id, 'label', lbl, 'bot', bot, 'hit', ov);
            end
        end
    end
end
