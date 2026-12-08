classdef Common
    %COMMON  Pieces shared by the pages (port of common.js).

    methods (Static)
        function st = styleOf(n)
            if isfield(n, 'group') && strcmp(n.group, 'set'), st = mns.ui.Theme.methodStyle(n.method);
            elseif isfield(n, 'topo'), st = mns.ui.Theme.topoStyle(n.topo);
            else, st = mns.ui.Theme.topoStyle('free'); end
            st.dashName = dashName(st.dash);
            st.symbol = symName(st.marker);
            function d = dashName(d)
                switch d, case '--', d = 'dash'; case ':', d = 'dot'; case '-.', d = 'dashdot'; otherwise, d = 'solid'; end
            end
            function s = symName(m)
                switch m, case 's', s = 'square'; case 'd', s = 'diamond'; case '^', s = 'triangle-up'; case 'x', s = 'x'; otherwise, s = 'circle'; end
            end
        end
        function g = gam(z, Z0)
            g = mns.z2gamma(z(1), z(2), Z0);
        end
        function s = elemStr(n)
            % elements from the port to the load, as written on the slides
            c = n.comps(end:-1:1); p = cell(1, numel(c));
            for k = 1:numel(c), p{k} = sprintf('%s %s %s', c(k).place, c(k).type, mns.eng(c(k).value, c(k).unit, 3)); end
            s = strjoin(p, ', ');
        end
        function [traces, hover, ann] = pathTraces(net, Z0, main, annotate)
            % traces and hover targets of one network path
            if nargin < 3, main = true; end
            if nargin < 4, annotate = true; end
            st = mns.ui.Common.styleOf(net);
            t = mns.trace(net.X, net.kind, net.Rser, net.ZL, 48);
            g = mns.z2gamma(t.re(:), t.im(:), Z0); gx = g(:, 1)'; gy = g(:, 2)';
            if main, w = 3.4; else, w = 2; end
            if main, dash = 'solid'; else, dash = st.dashName; end
            traces = [mns.ui.tr(gx, gy, 'lineColor', [1 1 1], 'lineWidth', w + 3.4, 'legendgroup', net.name), ...
                mns.ui.tr(gx, gy, 'lineColor', st.color, 'lineWidth', w, 'dash', dash, 'name', net.name, 'showlegend', true, 'legendgroup', net.name), ...
                mns.ui.tr(gx(t.nodes), gy(t.nodes), 'mode', 'markers', 'markerSize', 10*main + 8*~main, 'markerColor', [1 1 1], ...
                'edgeColor', st.color, 'edgeWidth', 2.4, 'symbol', st.symbol, 'legendgroup', net.name)];
            hover = struct('gx', {}, 'gy', {}, 'title', {}, 'rows', {});
            ann = struct('x', {}, 'y', {}, 'text', {}, 'showarrow', {}, 'ax', {}, 'ay', {}, 'size', {}, 'bg', {}, 'border', {});
            c = net.comps;
            for k = 1:numel(c)
                a = t.nodes(k); b = t.nodes(k + 1);
                for i = a:3:b
                    hover(end+1) = struct('gx', gx(i), 'gy', gy(i), 'title', sprintf('%s: %s', net.name, c(k).ref), ...
                        'rows', {{'Element', sprintf('%s %s %s', c(k).place, c(k).type, mns.eng(c(k).value, c(k).unit, 4))}}); %#ok<AGROW>
                end
                if main && annotate
                    m = floor((a + b)/2);
                    ann(end+1) = struct('x', gx(m), 'y', gy(m), 'text', c(k).ref, 'showarrow', false, 'ax', 0, 'ay', 0, ...
                        'size', 14, 'bg', [1 1 1], 'border', st.color); %#ok<AGROW>
                end
            end
        end
        function [trace, ann, hover] = pointTrace(z, Z0, label, varargin)
            % a labelled reference point on the chart
            o = struct('size', 13, 'color', mns.ui.Theme.CINK, 'symbol', 'circle', 'ax', 26, 'ay', -24, 'title', label, 'rows', {{}});
            for i = 1:2:numel(varargin), o.(varargin{i}) = varargin{i+1}; end
            g = mns.z2gamma(z(1), z(2), Z0);
            trace = mns.ui.tr(g(1), g(2), 'mode', 'markers', 'markerSize', o.size, 'markerColor', o.color, 'symbol', o.symbol, ...
                'edgeColor', [1 1 1], 'edgeWidth', 1.6);
            ann = struct('x', g(1), 'y', g(2), 'text', ['<b>' label '</b>'], 'showarrow', true, 'ax', o.ax, 'ay', o.ay, ...
                'size', 15, 'bg', [1 1 1], 'border', []);
            hover = struct('gx', g(1), 'gy', g(2), 'title', o.title, 'rows', {o.rows});
        end
    end
end
