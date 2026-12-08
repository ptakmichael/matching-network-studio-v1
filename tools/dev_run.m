function dev_run(what)
%DEV_RUN  Developer entry point for batch runs: tests and timings.
root = fileparts(fileparts(mfilename('fullpath')));
addpath(root); cd(root);
if nargin < 1, what = 'tests'; end
switch what
    case 'tests'
        r = runtests('tests/EngineParityTest.m');
        disp(table(r));
    case 'bench'
        p.ZL = [0.2404 90.56]; p.Zs = [50 0]; p.QL = 50; p.QC = 1000;
        mns.zopt(p.ZL, p.Zs, p.QL, p.QC);
        tic; for k = 1:20, mns.zopt(p.ZL, p.Zs, p.QL, p.QC); end; fprintf('zopt: %.2f ms per load\n', toc/20*1e3);
        R = load_ref(); C = R.zopt; tic; for i = 1:200, c = C(i); mns.zopt(c.ZL', c.Zs', c.QL, c.QC); end
        fprintf('zopt random loads: %.2f ms per load\n', toc/200*1e3);
        tic; for k = 1:2000, mns.exact(0.24, 90, 30, 10, 50, 1000); end; fprintf('exact: %.2f us\n', toc/2000*1e6);
        tic; g = mns.geo(p.ZL, p.Zs, p.QL, p.QC, 91, 76, 2, 60); fprintf('geo 91: %.2f s\n', toc);
        tic; g = mns.geo(p.ZL, p.Zs, p.QL, p.QC, 241, 200, 2, 60); fprintf('geo 241: %.2f s (%d edges)\n', toc, g.edges);
        tic; s = mns.ladder(4, p.ZL, p.Zs, p.QL, p.QC, 'free', 30, mns.rng_new(1)); fprintf('ladder N4 free: %.2f s\n', toc);
        tic; s = mns.ladder(3, p.ZL, p.Zs, p.QL, p.QC, 'lowpass', 30, mns.rng_new(1)); fprintf('ladder N3 lp: %.2f s\n', toc);
end
end
function R = load_ref()
R = jsondecode(fileread(fullfile('tests', 'ref', 'reference.json')));
end
