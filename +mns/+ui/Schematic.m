classdef Schematic < handle
    %SCHEMATIC  The circuit of a matching network, from source to load, drawn
    %   from the netlist parts (port of schematic.js).
    %
    %   One builder lays the drawing out once, as a list of parts. Each part is
    %   kept twice: as the SVG text the web edition writes (the .svg export,
    %   identical to the web edition's file) and as geometry for MATLAB
    %   graphics (the drawing on the page and the .png export). Drawing and
    %   export therefore cannot differ.
    %
    %   s = mns.ui.Schematic(net, p)      % net: X, kind, Rser, comps; p: ZL, Zs, f0
    %   s.svg(scale)                      % SVG text
    %   s.draw(ax, scale)                 % into an axes of s.W*scale x s.H*scale pixels

    properties (Constant)
        COL = 176; TOP = 128; BOT = 296
        INK = '#14171c'; INK2 = '#434a55'
        T1 = 17; T2 = 16
    end
    properties (SetAccess = private)
        W = 0; H = 0
        Head = {}       % SVG text before the circuit group: bands, planes
        Parts = {}      % SVG text inside the circuit group
        Lab = {}        % SVG text of the labels
        Geo = struct('type', {}, 'x', {}, 'y', {}, 'width', {}, 'color', {}, 'face', {}, 'dash', {}, ...
            'str', {}, 'size', {}, 'weight', {}, 'anchor', {})
    end

    methods
        function s = Schematic(net, p)
            s.build(net, p);
        end

        function t = svg(s, scale)
            if nargin < 2, scale = 1; end
            j = @mns.jsnum;
            t = [sprintf(['<svg xmlns="http://www.w3.org/2000/svg" width="%s" height="%s" viewBox="0 0 %s %s" ' ...
                'font-family="Segoe UI, Arial, sans-serif" role="img" aria-label="Schematic of the matching network">'], ...
                j(s.W*scale), j(s.H*scale), j(s.W), j(s.H)), newline, ...
                sprintf('<rect width="%s" height="%s" fill="#fff"/>', j(s.W), j(s.H)), [s.Head{:}], newline, ...
                sprintf('<g stroke="%s" stroke-width="2" fill="none" stroke-linecap="round">', s.INK), [s.Parts{:}], '</g>', ...
                [s.Lab{:}], '</svg>'];
        end

        function draw(s, ax, scale)
            % the same parts in an axes: one line object per style, so a long
            % ladder costs a handful of objects
            if nargin < 3, scale = 1; end
            delete(ax.Children);
            hold(ax, 'on');
            set(ax, 'XLim', [0 s.W], 'YLim', [0 s.H], 'YDir', 'reverse', 'Visible', 'off', 'Clipping', 'off');
            pt = 0.75*scale;                 % one SVG pixel in points
            patch(ax, [0 s.W s.W 0], [0 0 s.H s.H], [1 1 1], 'EdgeColor', 'none', 'HitTest', 'off');
            G = s.Geo;
            for i = 1:numel(G)
                g = G(i);
                switch g.type
                    case 'patch'
                        if isempty(g.color), ec = 'none'; else, ec = g.color; end
                        patch(ax, g.x, g.y, g.face, 'EdgeColor', ec, 'LineWidth', max(g.width, 0.01)*pt, 'HitTest', 'off');
                end
            end
            % lines grouped by width, color and dash
            L = G(strcmp({G.type}, 'line'));
            if ~isempty(L)
                key = arrayfun(@(g) sprintf('%g|%s|%s', g.width, mat2str(g.color, 4), g.dash), L, 'UniformOutput', false);
                [u, ~, k] = unique(key, 'stable');
                for q = 1:numel(u)
                    m = L(k == q);
                    X = cell2mat(arrayfun(@(g) [g.x(:)' NaN], m, 'UniformOutput', false));
                    Y = cell2mat(arrayfun(@(g) [g.y(:)' NaN], m, 'UniformOutput', false));
                    line(ax, X, Y, 'Color', m(1).color, 'LineWidth', m(1).width*pt, 'LineStyle', m(1).dash, 'HitTest', 'off');
                end
            end
            for i = 1:numel(G)
                g = G(i);
                if ~strcmp(g.type, 'text'), continue; end
                al = struct('start', 'left', 'middle', 'center', 'end', 'right');
                text(ax, g.x, g.y, g.str, 'FontName', mns.ui.Theme.FONT, 'FontUnits', 'pixels', 'FontSize', g.size*scale, ...
                    'FontWeight', g.weight, 'Color', g.color, 'HorizontalAlignment', al.(g.anchor), ...
                    'VerticalAlignment', 'baseline', 'Interpreter', 'none', 'HitTest', 'off');
            end
            % dots last, over the wires
            D = G(strcmp({G.type}, 'dot'));
            for i = 1:numel(D)
                d = D(i); th = linspace(0, 2*pi, 25);
                patch(ax, d.x + d.width*cos(th), d.y + d.width*sin(th), d.face, 'EdgeColor', 'none', 'HitTest', 'off');
            end
        end
    end

    methods (Access = private)
        function build(s, net, p)
            j = @mns.jsnum; T = mns.ui.Theme; S = s;
            TOP_ = S.TOP; BOT_ = S.BOT; COL_ = S.COL; T1_ = S.T1;
            w0 = 2*pi*p.f0; cs = net.comps; n = numel(cs);
            order = cs(end:-1:1);              % source side first
            srcX = 76; x = 170;
            Om = char(937);
            % source series parts
            srcParts = struct('t', 'R', 'ref', 'R_s', 'v', mns.eng(p.Zs(1), Om));
            if abs(p.Zs(2)) > 1e-15
                isL = p.Zs(2) > 0;
                if isL, srcParts(2) = struct('t', 'L', 'ref', 'L_s', 'v', mns.eng(p.Zs(2)/w0, 'H'));
                else, srcParts(2) = struct('t', 'C', 'ref', 'C_s', 'v', mns.eng(1/(w0*abs(p.Zs(2))), 'F')); end
            end
            s.wire(srcX, TOP_, x - 32, TOP_);
            for q = srcParts
                s.symbol(q.t, x, TOP_, false, '');
                s.txt(x, TOP_ - 40, q.ref, 'size', T1_, 'w', 600); s.txt(x, TOP_ - 19, q.v);
                x = x + COL_ - 40;
                s.wire(x - COL_ + 40 + 32, TOP_, x - 32, TOP_);
            end
            netStart = x - 44;
            lastX = x - 32;
            x = x + 34;
            for c = order
                cx = x;
                if strcmp(c.place, 'Series')
                    s.wire(lastX, TOP_, cx - 32, TOP_); s.symbol(c.type, cx, TOP_, false, c.ref);
                    s.txt(cx, TOP_ - 58, c.ref, 'size', T1_, 'w', 600); s.txt(cx, TOP_ - 38, mns.eng(c.value, c.unit));
                    s.txt(cx, TOP_ - 19, ['ESR ' mns.eng(c.Rser, Om, 3)], 'fill', S.INK2);
                    lastX = cx + 32;
                else
                    my = (TOP_ + BOT_)/2;
                    s.wire(lastX, TOP_, cx, TOP_); s.dot(cx, TOP_); s.dot(cx, BOT_); s.wire(cx, TOP_, cx, my - 32);
                    s.symbol(c.type, cx, my, true, c.ref); s.wire(cx, my + 32, cx, BOT_);
                    s.txt(cx + 26, my - 22, c.ref, 'size', T1_, 'w', 600, 'a', 'start');
                    s.txt(cx + 26, my - 1, mns.eng(c.value, c.unit), 'a', 'start');
                    s.txt(cx + 26, my + 20, ['ESR ' mns.eng(c.Rser, Om, 3)], 'a', 'start', 'fill', S.INK2);
                    lastX = cx;
                end
                x = x + COL_;
            end
            netEnd = x - 58;
            % load: series R then reactance, drawn vertically at the right
            lx = x + 8;
            s.wire(lastX, TOP_, lx, TOP_);
            hasX = abs(p.ZL(2)) > 1e-15; isLL = p.ZL(2) > 0;
            if hasX, ry = TOP_ + 46; else, ry = (TOP_ + BOT_)/2; end
            xy = TOP_ + 118;
            s.wire(lx, TOP_, lx, ry - 32); s.symbol('R', lx, ry, true, '');
            s.txt(lx + 26, ry - 4, 'R_L', 'size', T1_, 'w', 600, 'a', 'start'); s.txt(lx + 26, ry + 15, mns.eng(p.ZL(1), Om), 'a', 'start');
            if hasX
                if isLL, ty = 'L'; rf = 'L_L'; vv = mns.eng(p.ZL(2)/w0, 'H'); else, ty = 'C'; rf = 'C_L'; vv = mns.eng(1/(w0*abs(p.ZL(2))), 'F'); end
                s.wire(lx, ry + 32, lx, xy - 32); s.symbol(ty, lx, xy, true, ''); s.wire(lx, xy + 32, lx, BOT_);
                s.txt(lx + 26, xy - 4, rf, 'size', T1_, 'w', 600, 'a', 'start'); s.txt(lx + 26, xy + 15, vv, 'a', 'start');
            else
                s.wire(lx, ry + 32, lx, BOT_);
            end
            % source and return rail
            SY = (TOP_ + BOT_)/2;
            s.wire(srcX, TOP_, srcX, SY - 21);
            s.Parts{end+1} = sprintf('<circle cx="%s" cy="%s" r="21" fill="#fff"/>', j(srcX), j(SY));
            th = linspace(0, 2*pi, 61);
            s.geo('patch', srcX + 21*cos(th), SY + 21*sin(th), 2, T.hex(S.INK), [1 1 1]);
            s.Parts{end+1} = sprintf('<path d="M %s %s q 5.5 -13 11 0 t 11 0" fill="none"/>', j(srcX - 11), j(SY));
            u = linspace(0, 1, 13)';
            q1 = (1 - u).^2.*[srcX - 11, SY] + 2*(1 - u).*u.*[srcX - 5.5, SY - 13] + u.^2.*[srcX, SY];
            q2 = (1 - u).^2.*[srcX, SY] + 2*(1 - u).*u.*[srcX + 5.5, SY + 13] + u.^2.*[srcX + 11, SY];
            qq = [q1; q2(2:end, :)];
            s.geo('line', qq(:, 1), qq(:, 2), 2, T.hex(S.INK));
            s.wire(srcX, SY + 21, srcX, BOT_); s.wire(srcX, BOT_, lx, BOT_); s.ground((srcX + lx)/2, BOT_);
            s.txt(srcX - 28, SY - 4, 'V1', 'size', T1_, 'w', 600, 'a', 'end'); s.txt(srcX - 28, SY + 16, '1 V', 'a', 'end');
            Wd = lx + 126; Ht = BOT_ + 40;
            if n == 1, plural = ''; else, plural = 's'; end
            bands = {14, netStart - 14, '#f2f4f7', 'Source'; netStart, netEnd - netStart, '#e6eefa', sprintf('Matching network, %d element%s', n, plural); ...
                netEnd, Wd - netEnd - 8, '#f2f4f7', 'Load'};
            % bands and planes come before the circuit: draw them first
            labs = s.Lab; s.Lab = {}; geo0 = s.Geo; s.Geo = s.Geo([]);
            for b = 1:3
                [bx, bw, f, t] = bands{b, :};
                s.Head{end+1} = sprintf('<rect x="%s" y="6" width="%s" height="%s" fill="%s" stroke="none"/>', j(bx), j(bw), j(Ht - 12), f);
                s.geo('patch', [bx bx + bw bx + bw bx], [6 6 Ht - 6 Ht - 6], 0, [], T.hex(f));
                s.txt(bx + 8, 26, t, 'a', 'start', 'w', 600, 'size', S.T2, 'fill', S.INK2);
                s.Head{end+1} = s.Lab{end}; s.Lab(end) = [];
            end
            for px = [netStart netEnd]
                s.Head{end+1} = sprintf('<line x1="%s" y1="6" x2="%s" y2="%s" stroke="#8d95a1" stroke-dasharray="5 4" stroke-width="1"/>', j(px), j(px), j(Ht - 6));
                s.geo('line', [px px], [6 Ht - 6], 1, T.hex('#8d95a1'), [], '--');
            end
            s.Lab = labs; s.Geo = [s.Geo geo0];
            s.W = Wd; s.H = Ht;
        end

        % ---------------------------------------------------- primitives
        function wire(s, x1, y1, x2, y2)
            j = @mns.jsnum;
            s.Parts{end+1} = sprintf('<line x1="%s" y1="%s" x2="%s" y2="%s"/>', j(x1), j(y1), j(x2), j(y2));
            s.geo('line', [x1 x2], [y1 y2], 2, mns.ui.Theme.hex(s.INK));
        end
        function dot(s, x, y)
            j = @mns.jsnum;
            s.Parts{end+1} = sprintf('<circle cx="%s" cy="%s" r="3.6" fill="%s" stroke="none"/>', j(x), j(y), s.INK);
            g = s.geo('dot', x, y, 3.6, [], mns.ui.Theme.hex(s.INK)); %#ok<NASGU>
        end
        function txt(s, x, y, str, varargin)
            o = struct('size', s.T2, 'w', 400, 'fill', s.INK, 'a', 'middle');
            for i = 1:2:numel(varargin), o.(varargin{i}) = varargin{i+1}; end
            j = @mns.jsnum;
            e = strrep(strrep(str, '&', '&amp;'), '<', '&lt;');
            s.Lab{end+1} = sprintf('<text x="%s" y="%s" font-size="%s" font-weight="%s" fill="%s" text-anchor="%s" stroke="none">%s</text>', ...
                j(x), j(y), j(o.size), j(o.w), o.fill, o.a, e);
            if o.w >= 600, wt = 'bold'; else, wt = 'normal'; end
            k = numel(s.Geo) + 1;
            s.Geo(k).type = 'text'; s.Geo(k).x = x; s.Geo(k).y = y; s.Geo(k).str = str; s.Geo(k).size = o.size;
            s.Geo(k).weight = wt; s.Geo(k).color = mns.ui.Theme.hex(o.fill); s.Geo(k).anchor = o.a;
        end
        function symbol(s, type, x, y, vertical, ref)
            % symbol centred at (x, y); leads run 32 px each way along the axis
            j = @mns.jsnum; ink = mns.ui.Theme.hex(s.INK);
            if vertical, r = sprintf('rotate(90 %s %s)', j(x), j(y)); else, r = ''; end
            % rotate(90) about (x, y) takes (x + dx, y + dy) to (x - dy, y + dx)
            if vertical, rot = @(dx, dy) deal(x - dy, y + dx); else, rot = @(dx, dy) deal(x + dx, y + dy); end
            switch type
                case 'L'
                    d = sprintf('M %s %s', j(x - 32), j(y));
                    for i = 1:4, d = [d ' a 8 8 0 0 1 16 0']; end %#ok<AGROW>
                    body = sprintf('<path d="%s" fill="none"/>', d);
                    t = linspace(pi, 0, 13); dx = []; dy = [];
                    for i = 0:3, dx = [dx, -32 + 16*i + 8 + 8*cos(t(1 + (i > 0):end))]; dy = [dy, -8*sin(t(1 + (i > 0):end))]; end %#ok<AGROW>
                    [gx, gy] = rot(dx, dy); s.geo('line', gx, gy, 2, ink);
                case 'C'
                    body = [sprintf('<line x1="%s" y1="%s" x2="%s" y2="%s"/>', j(x - 32), j(y), j(x - 6), j(y)), ...
                        sprintf('<line x1="%s" y1="%s" x2="%s" y2="%s"/>', j(x + 6), j(y), j(x + 32), j(y)), ...
                        sprintf('<line x1="%s" y1="%s" x2="%s" y2="%s" stroke-width="2.6"/>', j(x - 6), j(y - 15), j(x - 6), j(y + 15)), ...
                        sprintf('<line x1="%s" y1="%s" x2="%s" y2="%s" stroke-width="2.6"/>', j(x + 6), j(y - 15), j(x + 6), j(y + 15))];
                    [gx, gy] = rot([-32 -6], [0 0]); s.geo('line', gx, gy, 2, ink);
                    [gx, gy] = rot([6 32], [0 0]); s.geo('line', gx, gy, 2, ink);
                    [gx, gy] = rot([-6 -6], [-15 15]); s.geo('line', gx, gy, 2.6, ink);
                    [gx, gy] = rot([6 6], [-15 15]); s.geo('line', gx, gy, 2.6, ink);
                case 'R'
                    P = [-32 0; -24 0; -20 -9; -12 9; -4 -9; 4 9; 12 -9; 20 9; 24 0; 32 0];
                    pts = strjoin(arrayfun(@(i) sprintf('%s,%s', j(x + P(i, 1)), j(y + P(i, 2))), 1:size(P, 1), 'UniformOutput', false), ' ');
                    body = sprintf('<polyline points="%s" fill="none"/>', pts);
                    [gx, gy] = rot(P(:, 1)', P(:, 2)'); s.geo('line', gx, gy, 2, ink);
            end
            s.Parts{end+1} = sprintf('<g transform="%s" data-ref="%s">%s</g>', r, ref, body);
        end
        function ground(s, x, y)
            s.wire(x, y, x, y + 12); s.wire(x - 14, y + 12, x + 14, y + 12); s.wire(x - 9, y + 18, x + 9, y + 18); s.wire(x - 4, y + 24, x + 4, y + 24);
        end
        function g = geo(s, type, x, y, width, color, face, dash)
            if nargin < 7, face = []; end
            if nargin < 8, dash = '-'; end
            k = numel(s.Geo) + 1;
            s.Geo(k).type = type; s.Geo(k).x = x; s.Geo(k).y = y; s.Geo(k).width = width;
            s.Geo(k).color = color; s.Geo(k).face = face; s.Geo(k).dash = dash;
            g = k;
        end
    end
end
