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
            ax.Toolbar.Visible = 'off';
            hold(ax, 'on');
            p.UserData = ax;
        end
        function relayout(p, ~)
            ax = p.UserData;
            if ~isempty(ax) && isvalid(ax), ax.OuterPosition = [0 0 1 1]; end
        end
        function style(ax, ttl, xl, yl)
            % title, axis titles; tick labels in ink2, axis titles in ink
            T = mns.ui.Theme;
            title(ax, mns.ui.tex(ttl), 'Color', T.INK, 'FontWeight', 'normal', 'Interpreter', 'tex');
            xlabel(ax, mns.ui.tex(xl), 'Color', T.INK, 'Interpreter', 'tex');
            ylabel(ax, mns.ui.tex(yl), 'Color', T.INK, 'Interpreter', 'tex');
            ax.XAxis.TickLabelColor = T.INK2; ax.YAxis.TickLabelColor = T.INK2;
        end
        function lg = legend(ax, varargin)
            % horizontal legend under the plot; a click shows or hides a trace
            T = mns.ui.Theme;
            lg = legend(ax, varargin{:}, 'Location', 'southoutside', 'Orientation', 'horizontal', 'Box', 'off', ...
                'FontName', T.FONT, 'FontSize', T.SZ_LEGEND*0.75, 'TextColor', T.INK, 'Interpreter', 'tex', ...
                'ItemHitFcn', @mns.ui.Plot.toggle, 'AutoUpdate', 'off');
            lg.NumColumnsMode = 'auto';
        end
        function toggle(~, e)
            p = e.Peer;
            if strcmp(p.Visible, 'on'), p.Visible = 'off'; else, p.Visible = 'on'; end
        end
        function clear(ax)
            delete(ax.Children); legend(ax, 'off');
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
