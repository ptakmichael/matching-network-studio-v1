function t = tr(x, y, varargin)
%TR  A trace for mns.ui.SmithChart: points in the reflection plane and how to draw them.
%   Fields follow the Plotly traces of the web edition: mode ('lines',
%   'markers', 'lines+markers'), line color, width (px) and dash ('solid',
%   'dash', 'dot', 'dashdot', 'longdash'), marker size (px), color (RGB, or a
%   vector of values drawn through the color scale), symbol ('circle',
%   'square', 'diamond', 'triangle-up', 'star', 'x'), edge color and width,
%   name, legend group, showlegend and legendOnly (a key entry that does not toggle).
t = struct('x', x(:)', 'y', y(:)', 'mode', 'lines', 'lineColor', [0 0 0], 'lineWidth', 2, 'dash', 'solid', ...
    'markerSize', 8, 'markerColor', [0 0 0], 'symbol', 'circle', 'edgeColor', [], 'edgeWidth', 1, ...
    'name', '', 'legendgroup', '', 'showlegend', false, 'legendOnly', false, 'lineAlpha', 1);
for i = 1:2:numel(varargin), t.(varargin{i}) = varargin{i+1}; end
end
