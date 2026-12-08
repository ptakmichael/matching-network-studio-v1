classdef Plot
    %PLOT  Plotly-style axes: one look for every chart (port of plot.js).

    methods (Static)
        function [ax, p] = axes(parent)
            % an axes in its own panel with the title above it, as a Plotly chart
            T = mns.ui.Theme;
            % the panel lays the axes out again at every size change: an axes laid
            % out while its page was hidden can otherwise keep a stale height
            p = uipanel(parent, 'BorderType', 'none', 'BackgroundColor', [1 1 1], 'AutoResizeChildren', 'off', ...
                'SizeChangedFcn', @mns.ui.Plot.relayout);
            ax = axes(p, 'FontName', T.FONT, 'FontSize', T.SZ_TICK*0.75, 'Color', [1 1 1], ...
                'XColor', T.AXIS, 'YColor', T.AXIS, 'GridColor', T.GRID, 'GridAlpha', 1, 'XGrid', 'on', 'YGrid', 'on', ...
                'Box', 'off', 'TickDir', 'out', 'TickLength', [0.006 0.006], 'LineWidth', 0.75, 'Layer', 'bottom', ...
                'TitleHorizontalAlignment', 'left', 'TitleFontWeight', 'normal', 'TitleFontSizeMultiplier', T.SZ_TITLE/T.SZ_TICK, ...
                'LabelFontSizeMultiplier', T.SZ_AXIS/T.SZ_TICK, 'PositionConstraint', 'outerposition', 'Units', 'normalized', ...
                'OuterPosition', [0 0 1 1]);
            ax.Toolbar = [];        % hidden, it still costs layout time at every resize
            hold(ax, 'on');
            p.UserData = struct('ax', ax, 'leg', []);
        end
        function steps = warm(parent)
            % create and drop one of each plotted object: MATLAB loads the code
            % of each kind on its first use, which otherwise lands on a page's
            % first render. Returns the work as small steps, to be run one at a
            % time between other events, so the interface never waits on them.
            T = mns.ui.Theme; P = mns.ui.Plot;
            ax = []; h = []; l = []; k = [];
            steps = {@s1, @s2, @s3, @s4, @s5, @s6, @s7, @s8};
            function s1(), ax = P.axes(parent); end
            function s2(), h = [histogram(ax, rand(1, 50), 'BinEdges', 0:0.1:1, 'FaceAlpha', 0.7), ...
                    bar(ax, 1:3, [1 2 3], 0.5), barh(ax, 1:2, [1 -1], 0.8)]; end
            function s3(), l = [plot(ax, 1:3, 1:3, '--'), scatter(ax, 1:4, 1:4, 20, 1:4, 'filled')]; end
            function s4(), [~, k] = contour(ax, 1:5, 1:5, magic(5), 3); text(ax, 1, 1, 'x'); imagesc(ax, [0 1], [0 1], rand(3)); end
            function s5(), colorbar(ax); colormap(ax, T.lut()); end
            function s6(), P.legend(ax, [h(1) l(1)], {'a', 'b'}); P.style(ax, '&eta;<sub>tot</sub>', 'x', 'y'); end
            function s7(), P.dt(l(2), {'a', 'b'}, {1:4, 1:4}); drawnow limitrate; end
            function s8(), P.clear(ax); delete(k); end
        end
        function relayout(p, ~)
            u = p.UserData;
            if isempty(u) || ~isvalid(u.ax), return; end
            if ~isempty(u.leg) && isvalid(u.leg), u.leg.layout(); else, u.ax.OuterPosition = [0 0 1 1]; end
        end
        function style(ax, ttl, xl, yl)
            % title, axis titles; tick labels in ink2, axis titles in ink
            T = mns.ui.Theme;
            title(ax, mns.ui.tex(ttl), 'Color', T.INK, 'FontWeight', 'normal', 'Interpreter', 'tex');
            xlabel(ax, mns.ui.tex(xl), 'Color', T.INK, 'Interpreter', 'tex');
            ylabel(ax, mns.ui.tex(yl), 'Color', T.INK, 'Interpreter', 'tex');
            ax.XAxis.TickLabelColor = T.INK2; ax.YAxis.TickLabelColor = T.INK2;
        end
        function lg = legend(ax, peers, names)
            % horizontal legend under the plot; a click shows or hides a trace
            p = ax.Parent; u = p.UserData;
            if ~isempty(u.leg) && isvalid(u.leg), delete(u.leg); end
            lg = mns.ui.Legend(ax, peers, names);
            u.leg = lg; p.UserData = u;
        end
        function clear(ax)
            delete(ax.Children);
            p = ax.Parent; u = p.UserData;
            if isstruct(u) && ~isempty(u.leg)
                if isvalid(u.leg), delete(u.leg); end
                u.leg = []; p.UserData = u; ax.OuterPosition = [0 0 1 1];
            end
            ax.XScale = 'linear'; ax.YScale = 'linear';
            ax.XLimMode = 'auto'; ax.YLimMode = 'auto'; ax.XTickMode = 'auto'; ax.XTickLabelMode = 'auto';
            ax.YTickMode = 'auto'; ax.YTickLabelMode = 'auto'; ax.YDir = 'normal';
            colorbar(ax, 'off');
        end
        function [x, y] = ecdf(v)
            % empirical CDF as step points
            x = sort(v(:))'; n = numel(x); y = (1:n)/n;
        end
        function e = bins(varargin)
            % common bin edges for overlaid histograms: 48 bins over the joint range
            a = cellfun(@(v) v(:)', varargin, 'UniformOutput', false); a = [a{:}];
            lo = min(a); hi = max(a); s = (hi - lo)/48; if ~(s > 0), s = 1; end
            e = lo:s:(hi + s);
        end
        function [X, Y] = stairs(x, y)
            % 'hv' line shape of Plotly
            n = numel(x); X = reshape([x; x], 1, []); Y = reshape([y; y], 1, []);
            X = X(2:end); Y = Y(1:end-1);
            if n == 0, X = []; Y = []; end
        end
        function dt(h, labels, vals)
            % data tip rows for a plotted object
            try
                h.DataTipTemplate.Interpreter = 'tex';
                rows = h.DataTipTemplate.DataTipRows;
                for i = 1:numel(labels)
                    if i <= numel(rows) && isempty(vals{i}), rows(i).Label = labels{i};
                    else, rows(i) = dataTipTextRow(labels{i}, vals{i}); end %#ok<AGROW>
                end
                h.DataTipTemplate.DataTipRows = rows(1:numel(labels));
            catch
            end
        end
    end
end
