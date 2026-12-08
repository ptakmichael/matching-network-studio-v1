classdef Theme
    %THEME  Colors, fonts and sizes of the web edition's stylesheet and plot system.

    properties (Constant)
        FONT = 'Segoe UI'
        MONO = 'Consolas'
        BG = mns.ui.Theme.hex('#eef0f3')
        PANEL = [1 1 1]
        LINE = mns.ui.Theme.hex('#d7dbe1')
        LINE2 = mns.ui.Theme.hex('#e8ebef')
        INK = mns.ui.Theme.hex('#14171c')
        INK2 = mns.ui.Theme.hex('#434a55')
        INK3 = mns.ui.Theme.hex('#666e7a')
        HEAD = mns.ui.Theme.hex('#14233a')
        HEAD2 = mns.ui.Theme.hex('#1f3350')
        HEADTXT = mns.ui.Theme.hex('#c7d2e2')
        HEADLINE = mns.ui.Theme.hex('#33476a')
        TABLINE = mns.ui.Theme.hex('#6ea8ff')
        ACCENT = mns.ui.Theme.hex('#1f5fbf')
        ACCENT_SOFT = mns.ui.Theme.hex('#e6eefa')
        HOVER = mns.ui.Theme.hex('#f1f4f8')
        BTNLINE = mns.ui.Theme.hex('#aeb6c1')
        FIELDLINE = mns.ui.Theme.hex('#b9c0ca')
        OK = mns.ui.Theme.hex('#17703f')
        BAD = mns.ui.Theme.hex('#b3261e')
        WARN = mns.ui.Theme.hex('#8a5a00')
        WARNBG = mns.ui.Theme.hex('#fbf5e8')
        GRID = mns.ui.Theme.hex('#e3e6eb')
        AXIS = mns.ui.Theme.hex('#8d95a1')
        % plot.js COLOR
        BLUE = mns.ui.Theme.hex('#2a78d6')
        ORANGE = mns.ui.Theme.hex('#eb6834')
        AQUA = mns.ui.Theme.hex('#1baf7a')
        PINK = mns.ui.Theme.hex('#e87ba4')
        CINK = mns.ui.Theme.hex('#2c3138')
        % plot.js SIZE
        SZ_TITLE = 16
        SZ_AXIS = 15
        SZ_TICK = 14
        SZ_LEGEND = 14
        SZ_BODY = 15
        SZ_LABEL = 13.5
    end

    methods (Static)
        function c = hex(h)
            c = sscanf(h(2:end), '%2x%2x%2x', [1 3])/255;
        end
        function s = topoStyle(t)
            % TOPO_STYLE of plot.js: color, line style, marker
            T = mns.ui.Theme;
            switch t
                case 'lowpass', s = struct('color', T.BLUE, 'dash', '-', 'marker', 'o');
                case 'highpass', s = struct('color', T.ORANGE, 'dash', '--', 'marker', 's');
                otherwise, s = struct('color', T.AQUA, 'dash', '-', 'marker', 'd');
            end
        end
        function s = methodStyle(m)
            T = mns.ui.Theme;
            switch m
                case 'nominal', s = struct('color', T.CINK, 'dash', '-', 'marker', 'o');
                case 'worst', s = struct('color', T.ORANGE, 'dash', '--', 'marker', 's');
                case 'pct', s = struct('color', T.BLUE, 'dash', '-', 'marker', 'd');
                case 'average', s = struct('color', T.AQUA, 'dash', ':', 'marker', '^');
                otherwise, s = struct('color', T.PINK, 'dash', '-.', 'marker', 'x');
            end
        end
        function L = lut()
            % 256-entry viridis table, interpolated from the stops of plot.js
            persistent T
            if isempty(T)
                st = [0 0.1 0.2 0.3 0.4 0.5 0.6 0.7 0.8 0.9 1];
                hx = {'#440154', '#482475', '#414487', '#355f8d', '#2a788e', '#21918c', '#22a884', '#44bf70', '#7ad151', '#bddf26', '#fde725'};
                C = cell2mat(cellfun(@(h) mns.ui.Theme.hex(h), hx(:), 'UniformOutput', false))*255;
                f = (0:255)'/255;
                T = zeros(256, 3);
                for c = 1:3, T(:, c) = interp1(st', C(:, c), f); end
                T = round(T)/255;          % stored as bytes, as Uint8ClampedArray
            end
            L = T;
        end
    end
end
