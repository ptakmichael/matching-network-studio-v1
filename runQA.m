function results = runQA(which)
%RUNQA  Run MN Studio's quality assurance tests and report the results.
%
%   runQA            every suite: engine parity with the web edition,
%                    workflow parity, the vectorized Limits solver, and the
%                    application driven through its interface
%   runQA('engine')  only the suites without a window (about 1 minute)
%   runQA('gui')     only the interface suite (about 4 minutes; it opens
%                    the application window)
%
%   The results are printed and written to tests/qa/results.xml (JUnit).
%   The interface suite starts the application with its default inputs and
%   puts any saved inputs back when it ends.
%
%   Requires MATLAB R2025a or newer and the Parallel Computing Toolbox.

if nargin < 1, which = 'all'; end
here = fileparts(mfilename('fullpath'));
addpath(here); addpath(fullfile(here, 'tests'));
import matlab.unittest.TestSuite
import matlab.unittest.TestRunner
import matlab.unittest.plugins.XMLPlugin

engine = {'EngineParityTest', 'WorkflowParityTest', 'ZoptManyTest'};
gui = {'GuiTest'};
switch lower(which)
    case 'engine', names = engine;
    case 'gui', names = gui;
    otherwise, names = [engine gui];
end
parts = cellfun(@(n) TestSuite.fromFile(fullfile(here, 'tests', [n '.m'])), names, 'UniformOutput', false);
suite = [parts{:}];
runner = TestRunner.withTextOutput;
xml = fullfile(here, 'tests', 'qa', 'results.xml');
runner.addPlugin(XMLPlugin.producingJUnitFormat(xml));
t0 = tic;
results = runner.run(suite);
fprintf('\n%d tests: %d passed, %d failed, %d incomplete, in %.0f s. Report: %s\n', numel(results), ...
    nnz([results.Passed]), nnz([results.Failed]), nnz([results.Incomplete]), toc(t0), xml);
if nargout == 0, clear results; end
end
