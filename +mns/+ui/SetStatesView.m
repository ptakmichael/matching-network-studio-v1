classdef SetStatesView < handle
    %SETSTATESVIEW  Load set, Load states: KPIs, the states in the R-X plane and
    %   the two-element values that match each state (statesView of ws_set.js).
    %   The plots are built once; a render only changes their data.

    properties
        Ws
        Col                     % marker color dropdown (tests drive it)
    end
    properties (Access = private)
        None; Body; K = {}; RX = struct(); Req = struct(); ReqCard; Mounted = false; OptKey = []
    end
    properties (Constant)
        PARAM_NONE = '__none'
    end

    methods
        function v = SetStatesView(ws), v.Ws = ws; end

        function mount(v, page)
            W = mns.ui.W; T = mns.ui.Theme; P = mns.ui.Plot;
            g = W.grid(page, {'fit', 'fit'}, {'1x'}, 'Padding', 14, 'RowSpacing', 0, 'BackgroundColor', T.BG, 'Scrollable', 'on');
            v.None = mns.ui.SetStatesView.emptyCard(g, v.Ws.NO_STATES);
            v.Body = W.grid(g, {74, 'fit'}, {'1x'}, 'RowSpacing', 12, 'BackgroundColor', T.BG);
            kg = W.grid(v.Body, {'1x'}, repmat({'1x'}, 1, 4), 'ColumnSpacing', 10, 'BackgroundColor', T.BG);
            for i = 1:4, v.K{i} = W.kpi(kg); end
            g2 = W.grid(v.Body, {'fit'}, {'1x', '1x'}, 'ColumnSpacing', 12, 'BackgroundColor', T.BG);
            % left: states in the R-X plane, with the marker color choice above
            [~, c] = W.cardGrid(g2, {57, 460}, {'1x'}, 'RowSpacing', 4);
            tb = W.grid(c, {57}, {150, '1x'});
            [~, v.Col] = W.select(tb, 'Marker color', {'None'}, {v.PARAM_NONE}, v.PARAM_NONE);
            v.Col.ValueChangedFcn = @(~, ~) v.drawRX();
            [ax, ~] = P.axes(c);
            v.RX.ax = ax;
            v.RX.pts = scatter(ax, NaN, NaN, (0.75*8)^2, T.BLUE, 'filled', 'MarkerFaceAlpha', 0.8, ...
                'MarkerEdgeColor', [1 1 1], 'LineWidth', 0.6*0.75);
            v.RX.nom = mns.ui.SetStatesView.star(ax);
            P.legend(ax, [v.RX.pts v.RX.nom], {'States', 'Nominal'});
            colormap(ax, T.lut());
            v.RX.cb = [];
            % right: the required element values
            [v.ReqCard, c] = W.cardGrid(g2, {62, 460}, {'1x'}, 'RowSpacing', 0);
            W.lab(c, '');
            [ax, ~] = P.axes(c);
            v.Req.ax = ax;
            v.Req.pts = scatter(ax, NaN, NaN, (0.75*8)^2, T.BLUE, 'filled', 'MarkerFaceAlpha', 0.8, ...
                'MarkerEdgeColor', [1 1 1], 'LineWidth', 0.6*0.75);
            v.Req.nom = mns.ui.SetStatesView.star(ax);
            P.legend(ax, [v.Req.pts v.Req.nom], {'States', 'Nominal'});
            v.Mounted = true;
            v.colorOptions();
        end

        function render(v)
            s = v.Ws.App.S.set;
            mns.ui.W.show(v.None, isempty(s.data)); mns.ui.W.show(v.Body, ~isempty(s.data));
            if isempty(s.data), return; end
            d = s.data; W = mns.ui.W; O = char(937);
            v.colorOptions();
            p4 = @(x) mns.jsnum(mns.toPrecision(x, 4));
            v.K{1}.set('States', num2str(d.n), false);
            v.K{2}.set(['R range (' O ')'], [p4(min(d.R)) ' to ' p4(max(d.R))], true);
            v.K{3}.set(['X range (' O ')'], [p4(min(d.X)) ' to ' p4(max(d.X))], true);
            v.K{4}.set(['Nominal Z<sub>L</sub> (' O ')'], W.zfmt(d.nominal), true);
            v.drawRX(); v.drawRequired();
        end

        function colorOptions(v)
            % the parameters of the states, as marker colors
            if ~v.Mounted, return; end
            d = v.Ws.App.S.set.data;
            if isempty(d), names = {}; else, names = {d.params.name}; end
            if isequal(names, v.OptKey), return; end
            v.OptKey = names;
            v.Col.Items = [{'None', [char(951) ', selected network']}, names];
            v.Col.ItemsData = [{v.PARAM_NONE, '__eta'}, names];
            v.Col.Value = v.PARAM_NONE;
        end
    end

    methods (Access = private)
        function drawRX(v)
            s = v.Ws.App.S.set; d = s.data;
            if isempty(d), return; end
            T = mns.ui.Theme; P = mns.ui.Plot; O = char(937);
            key = v.Col.Value; n = s.active; cdata = []; ct = '';
            if strcmp(key, '__eta') && ~isempty(n)
                cdata = 100*n.score.eta(:); ct = '&eta; (%)';
            elseif ~strcmp(key, v.PARAM_NONE)
                k = find(strcmp({d.params.name}, key), 1);
                if ~isempty(k), cdata = d.params(k).values(:); ct = key; end
            end
            h = v.RX.pts;
            set(h, 'XData', d.R, 'YData', d.X);
            if isempty(cdata)
                h.CData = T.BLUE;
                if ~isempty(v.RX.cb), delete(v.RX.cb); v.RX.cb = []; end
                P.dt(h, {'State', ['R (' O ')'], ['X (' O ')']}, {1:d.n, d.R, d.X});
            else
                h.CData = cdata;
                if isempty(v.RX.cb)
                    v.RX.cb = colorbar(v.RX.ax, 'Location', 'eastoutside', 'Box', 'off', 'TickDirection', 'out', ...
                        'FontSize', T.SZ_TICK*0.75, 'Color', T.INK2);
                    v.RX.cb.Label.FontSize = T.SZ_AXIS*0.75; v.RX.cb.Label.Color = T.INK;
                end
                v.RX.cb.Label.String = mns.ui.tex(ct);
                lo = min(cdata); hi = max(cdata); if ~(hi > lo), hi = lo + 1; end
                v.RX.ax.CLim = [lo hi];
                P.dt(h, {'State', ['R (' O ')'], ['X (' O ')'], mns.ui.tex(ct)}, {1:d.n, d.R, d.X, cdata});
            end
            set(v.RX.nom, 'XData', d.nominal(1), 'YData', d.nominal(2));
            P.style(v.RX.ax, sprintf('Load states in the R-X plane, %d states', d.n), ...
                ['Resistance, R (' O ')'], ['Reactance, X (' O ')']);
            mns.ui.SetStatesView.pad(v.RX.ax, [d.R; d.nominal(1)], [d.X; d.nominal(2)]);
        end

        function drawRequired(v)
            r = v.Ws.App.S.set.req;
            v.ReqCard.Visible = ~isempty(r);
            if isempty(r), return; end
            sc = @(q) mns.ui.SetStatesView.unit(q, 1); un = @(q) mns.ui.SetStatesView.unit(q, 2);
            u = r.units;
            a = r.a*sc(u{1}); b = r.b*sc(u{2});
            set(v.Req.pts, 'XData', a, 'YData', b);
            set(v.Req.nom, 'XData', r.nominal(1)*sc(u{1}), 'YData', r.nominal(2)*sc(u{2}));
            mns.ui.Plot.dt(v.Req.pts, {[r.labels{1} ' (' un(u{1}) ')'], [r.labels{2} ' (' un(u{2}) ')']}, {a, b});
            mns.ui.Plot.style(v.Req.ax, 'Two-element values for exact match at each state', ...
                sprintf('%s, next to load (%s)', r.labels{1}, un(u{1})), sprintf('%s, at port (%s)', r.labels{2}, un(u{2})));
            mns.ui.SetStatesView.pad(v.Req.ax, [a; r.nominal(1)*sc(u{1})], [b; r.nominal(2)*sc(u{2})]);
        end
    end

    methods (Static)
        function p = emptyCard(parent, msg)
            % the web edition's empty state: a card with a centred note
            [p, g] = mns.ui.W.cardGrid(parent, {'fit'}, {'1x'}, 'Padding', 34);
            mns.ui.W.label(g, msg, 'FontColor', mns.ui.Theme.INK2, 'HorizontalAlignment', 'center');
        end
        function pad(ax, x, y)
            % Plotly's autorange: the data and about 5 % on each side for markers
            x = x(isfinite(x)); y = y(isfinite(y));
            if isempty(x) || isempty(y), return; end
            ax.XLim = mns.ui.SetStatesView.range(x); ax.YLim = mns.ui.SetStatesView.range(y);
        end
        function h = star(ax)
            % the nominal state: a line marker, so the legend shows it full size
            h = plot(ax, NaN, NaN, 'p', 'MarkerSize', 13.5, 'MarkerFaceColor', mns.ui.Theme.CINK, 'MarkerEdgeColor', [1 1 1], 'LineWidth', 0.75);
        end
        function out = unit(q, what)
            % farads shown in pF, henries in nH
            if strcmp(q, 'F'), u = {1e12, 'pF'}; else, u = {1e9, 'nH'}; end
            out = u{what};
        end
        function r = range(x)
            lo = min(x); hi = max(x); m = 0.06*(hi - lo);
            if ~(m > 0), m = max(abs(lo)*0.05, 1e-9); end
            r = [lo - m, hi + m];
        end
    end
end
