function dev_dbg()
R = jsondecode(fileread(fullfile('tests', 'ref', 'reference.json')));
for i = 1:numel(R.lsection)
    c = R.lsection(i); s = mns.lsection(c.Z0', c.Z2', c.QL, c.QC);
    if c.found && (~isequal(s.kind, c.kind') || max(abs(s.X - c.X')./abs(c.X')) > 1e-9)
        fprintf('case %d: mine X=%s kind=%s eta=%.15f | js X=%s kind=%s eta=%.15f\n', i, mat2str(s.X), mat2str(s.kind), s.eta_loss, mat2str(c.X'), mat2str(c.kind'), c.eta_loss);
        g = mns.gainq(c.X', c.kind', c.Z0', [c.Z2(1), -c.Z2(2)], c.QL, c.QC); fprintf('   js net from Z0 eta_loss %.15f Zin %s target %s\n', g.eta_loss, mat2str(g.Zin), mat2str(c.Z2'));
    end
end
end
