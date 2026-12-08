function c = cleanPrefs()
%CLEANPREFS  Start MN Studio with its default inputs, and put the user's saved
%   inputs back afterwards: c = qa.cleanPrefs(); ... clear c (or let it go
%   out of scope). The application keeps its inputs between sessions in
%   MATLAB preferences (group MNStudio); the tests must not change them.
had = ispref('MNStudio');
saved = [];
if had, saved = getpref('MNStudio'); rmpref('MNStudio'); end
c = onCleanup(@() restore(had, saved));
end
function restore(had, saved)
if ispref('MNStudio'), rmpref('MNStudio'); end
if had
    f = fieldnames(saved);
    for i = 1:numel(f), setpref('MNStudio', f{i}, saved.(f{i})); end
end
end
