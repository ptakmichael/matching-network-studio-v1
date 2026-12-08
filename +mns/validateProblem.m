function validateProblem(p)
%VALIDATEPROBLEM  The checks the web edition makes before solving.
if ~(p.ZL(1) > 0), error('mns:input', 'Load resistance must be above 0 %s.', char(937)); end
if ~(p.Zs(1) > 0), error('mns:input', 'Source resistance must be above 0 %s.', char(937)); end
if ~(p.QL > 0) || ~(p.QC > 0), error('mns:input', 'Component Q must be above 0.'); end
if ~(p.f0 > 0), error('mns:input', 'Frequency must be above 0.'); end
end
