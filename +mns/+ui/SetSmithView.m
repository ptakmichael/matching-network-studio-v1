classdef SetSmithView < handle
    %SETSMITHVIEW  Load set, Smith chart: the states, the path of every network
    %   and the conjugate source (smithView of ws_set.js).

    properties
        Ws
        Chart
        G = zeros(0, 2)         % the states in the reflection plane
    end
    properties (Access = private)
        None; Body
    end

    methods
        function v = SetSmithView(ws), v.Ws = ws; end

        function mount(v, page)
            W = mns.ui.W; T = mns.ui.Theme;
            g = W.grid(page, {0, '1x'}, {'1x'}, 'Padding', 14, 'BackgroundColor', T.BG);
            v.None = mns.ui.SetStatesView.emptyCard(g, v.Ws.NO_STATES);
            [v.Body, c] = W.cardGrid(g, {34, '1x'}, {'1x'}, 'RowSpacing', 6);
            tb = W.grid(c, {34}, {'fit', 'fit', '1x'}, 'ColumnSpacing', 8);
            W.button(tb, 'Zoom to states', @() v.zoomStates());
            W.button(tb, 'Full chart', @() v.Chart.reset());
            v.Chart = mns.ui.SmithChart(c, v.Ws.App, 'PageKey', 'set__smith');
            W.place(v.Chart.Box, 2, 1);
        end

        function render(v)
            s = v.Ws.App.S.set; p = v.Ws.env(); has = ~isempty(s.data);
            g = v.Body.Parent;
            v.None.Visible = ~has; v.Body.Visible = has;
            rh = {'fit', 0}; if has, rh = {0, '1x'}; end
            if ~isequal(g.RowHeight, rh), g.RowHeight = rh; end
            if ~has || isempty(p), return; end
            C = mns.ui.Common; T = mns.ui.Theme; W = mns.ui.W; Z0 = p.Z0; d = s.data; n = s.active;
            v.G = mns.z2gamma(d.R, d.X, Z0);
            hover = struct('gx', num2cell(v.G(:, 1)'), 'gy', num2cell(v.G(:, 2)'), ...
                'title', arrayfun(@(i) sprintf('State %d', i), 1:d.n, 'UniformOutput', false), 'rows', {{}});
            if ~isempty(n)
                for i = 1:d.n, hover(i).rows = {['\eta, ' n.method_name], [W.pc(n.score.eta(i)) ' %']}; end
            end
            traces = mns.ui.tr([], []); traces(1) = [];
            for q = s.nets
                main = ~isempty(n) && strcmp(q.id, n.id);
                [t, h] = C.pathTraces(q, Z0, main, false); traces = [traces t]; hover = [hover h]; %#ok<AGROW>
            end
            traces(end+1) = mns.ui.tr(v.G(:, 1), v.G(:, 2), 'mode', 'markers', 'markerSize', 6, 'markerColor', T.PINK, ...
                'edgeColor', T.INK, 'edgeWidth', 0.5, 'name', 'Load states', 'showlegend', true);
            [t, a, h] = C.pointTrace([p.Zs(1), -p.Zs(2)], Z0, 'Z<sub>s</sub>*', 'symbol', 'star', 'size', 17, 'ax', 30, 'ay', 28);
            traces(end+1) = t; hover(end+1) = h;
            prob = [];
            if ~isempty(n), prob = struct('ZL', n.ZL, 'Zs', p.Zs, 'QL', p.QL, 'QC', p.QC, 'Z0', Z0); end
            ttl = sprintf('Load states and network paths, Z<sub>0</sub> = %s %s', mns.jsnum(Z0), char(937));
            v.Chart.set('title', ttl, 'Z0', Z0, 'traces', traces, 'annotations', a, 'hover', hover, 'problem', prob, 'legendRows', 2);
        end

        function zoomStates(v)
            if isempty(v.G), return; end
            gx = v.G(:, 1); gy = v.G(:, 2);
            m = max([max(gx) - min(gx), max(gy) - min(gy), 1e-3])*0.25;
            v.Chart.zoomTo([min(gx) - m, max(gx) + m, min(gy) - m, max(gy) + m]);
        end
    end
end
