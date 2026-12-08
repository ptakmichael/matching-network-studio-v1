classdef MapsView < handle
    properties, App, end
    methods
        function v = MapsView(app, varargin), v.App = app; end
        function mount(v, page), mns.ui.W.label(page, 'MapsView', 'Position', [20 20 300 30]); end
        function render(v), end
    end
end
