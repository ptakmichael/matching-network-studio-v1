classdef TolWs < handle
    properties
        id = 'tol'
        label = 'Tolerance'
        hint = ''
        views
        App
    end
    methods
        function w = TolWs(app)
            w.App = app;
            w.views = struct('id', {'main'}, 'label', {'Tolerance'}, 'view', {mns.ui.MapsView(app)});
        end
        function buildSide(w, g), mns.ui.W.h2(g, 'Tolerance'); end
        function cancel(w), end
    end
end
