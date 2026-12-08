classdef SetWs < handle
    properties
        id = 'set'
        label = 'Load set'
        hint = ''
        views
        App
    end
    methods
        function w = SetWs(app)
            w.App = app;
            w.views = struct('id', {'main'}, 'label', {'Load set'}, 'view', {mns.ui.MapsView(app)});
        end
        function buildSide(w, g), mns.ui.W.h2(g, 'Load set'); end
        function cancel(w), end
    end
end
