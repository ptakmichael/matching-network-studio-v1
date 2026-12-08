function S = makeSet(R, X, params, source, dropped)
%MAKESET  A load set: states R + j X (columns), their parameters, a nominal state.
if nargin < 5, dropped = 0; end
if isempty(params), params = struct('name', {}, 'values', {}); end
S = struct('R', R(:), 'X', X(:), 'params', params, 'source', source, 'dropped', dropped, ...
    'n', numel(R), 'nominal', [R(1), X(1)]);
end
