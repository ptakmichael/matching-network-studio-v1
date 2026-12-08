classdef LimitsWs < handle
    properties
        id = 'limits'
        label = 'Limits'
        hint = ''
        views
        App
    end
    methods
        function w = LimitsWs(app)
            w.App = app;
            w.views = struct('id', {'main'}, 'label', {'Limits'}, 'view', {mns.ui.MapsView(app)});
        end
        function buildSide(w, g), mns.ui.W.h2(g, 'Limits'); end
        function cancel(w), end
    end
end
