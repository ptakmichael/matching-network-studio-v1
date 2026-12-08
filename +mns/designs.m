function out = designs(p, onOne, isCancelled)
%DESIGNS  Every ladder for the requested element counts and topologies.
%   onOne(d, frac) is called after each design; isCancelled() may stop the run.
%   One random stream is shared by every search, as in the web edition; see
%   mns.designPlan for the state each search starts from. The application
%   runs the searches of the plan side by side on the background pool; this
%   runs them one after another.
if nargin < 2, onOne = []; end
if nargin < 3, isCancelled = []; end
T = mns.designPlan(p); out = {}; tot = numel(T);
for i = 1:tot
    if ~isempty(isCancelled) && isCancelled(), break; end
    d = mns.designOne(p, T(i));
    if ~isempty(d)
        out{end+1} = d; %#ok<AGROW>
        if ~isempty(onOne), onOne(d, i/tot); end
    end
end
out = [out{:}];
if isempty(out), out = struct([]); end
end
