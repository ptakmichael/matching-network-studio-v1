function spots = labelSpots(lines, minDist, inside, cx, cy)
%LABELSPOTS  Label positions for isolines (port of contour.js labelSpots).
%   Every level gets one label first, along a fixed bearing from (cx, cy);
%   the remaining space is then filled. inside(x, y) accepts vectors.
if nargin < 4, cx = 0; end
if nargin < 5, cy = 0; end
spots = zeros(0, 4);                    % x y angle level
bearings = [-0.6, 2.3];
for i = 1:numel(lines)
    seg = double(lines(i).seg); if isempty(seg), continue; end
    x = 0.5*(seg(:, 1) + seg(:, 3)); y = 0.5*(seg(:, 2) + seg(:, 4));
    bb = bearings(mod(i - 1, 2) + 1);
    t = atan2(y - cy, x - cx) - bb;
    dd = abs(atan2(sin(t), cos(t)));
    ok = inside(x, y) & farMask(x, y, minDist*0.3);
    dd(~ok) = Inf;
    [bd, q] = min(dd);              % first minimum, as the strict < scan
    if isfinite(bd), spots(end+1, :) = make(seg, q, lines(i).level); end %#ok<AGROW>
end
for i = 1:numel(lines)
    seg = double(lines(i).seg); ns = size(seg, 1); n = 0;
    for k = floor(ns*0.13):7:ns-1
        q = k + 1;
        x = 0.5*(seg(q, 1) + seg(q, 3)); y = 0.5*(seg(q, 2) + seg(q, 4));
        if ~inside(x, y) || ~farMask(x, y, minDist), continue; end
        spots(end+1, :) = make(seg, q, lines(i).level); %#ok<AGROW>
        n = n + 1;
        if size(spots, 1) > 50, return; end
        if n >= 2, break; end
    end
end
    function m = farMask(x, y, dmin)
        m = true(size(x));
        for s = 1:size(spots, 1), m = m & hypot(spots(s, 1) - x, spots(s, 2) - y) >= dmin; end
    end
end

function s = make(seg, q, level)
x = 0.5*(seg(q, 1) + seg(q, 3)); y = 0.5*(seg(q, 2) + seg(q, 4));
a = atan2(seg(q, 4) - seg(q, 2), seg(q, 3) - seg(q, 1));
if a > pi/2, a = a - pi; elseif a < -pi/2, a = a + pi; end
s = [x y a level];
end
