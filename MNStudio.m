function app = MNStudio(varargin)
%MNSTUDIO  Start MN Studio, the matching network design studio.
%
%   MNStudio opens the application window. app = MNStudio(...) returns the
%   application object; name-value pairs are passed to the figure, for
%   example MNStudio('Position', [50 50 1500 950]).
%
%   Requirements
%     MATLAB R2025a or newer
%     Parallel Computing Toolbox (the computations run on its background
%     pool, so the window stays responsive while they run)
%
%   Both are checked here; MN Studio does not start without them.

check();
here = fileparts(mfilename('fullpath'));
if ~any(strcmpi(strsplit(path, pathsep), here)), addpath(here); end

a = mns.ui.App(varargin{:});
if nargout > 0, app = a; end
end

function check()
if isMATLABReleaseOlderThan('R2025a')
    error('MNStudio:release', ['MN Studio requires MATLAB R2025a or newer. This is MATLAB %s.\n' ...
        'Install R2025a or a later release to run MN Studio.'], version('-release'));
end
hasPct = ~isempty(ver('parallel')) && license('test', 'Distrib_Computing_Toolbox');
if ~hasPct
    error('MNStudio:pct', ['MN Studio requires the Parallel Computing Toolbox, which is not installed ' ...
        'or not licensed in this MATLAB.\nInstall it with the Add-On Explorer (Home > Add-Ons), or ask ' ...
        'your license administrator for it.']);
end
try
    backgroundPool;                       % the pool the computations run on
catch err
    error('MNStudio:pct', 'The Parallel Computing Toolbox cannot start its background pool: %s', err.message);
end
end
