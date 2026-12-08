function p = parseFile(text, name, f0MHz)
%PARSEFILE  Parse one load-state file. Recognises HFSS report tables, HFSS wide
%   trace exports (Zre_*.csv, Zim_*.csv: returned with kind 'wide'), columns
%   named R and X, two unnamed numeric columns, one complex column such as
%   1+2j, and Touchstone .s1p. Port of loadset.js parseFile.
%   Flat result: struct R, X (rows), params (struct array name/values), format.
text = char(text);
if ~isempty(regexpi(name, '\.s1p$', 'once')) || ~isempty(regexp(text, '^\s*[!#]', 'once'))
    p = parseTouchstone(text); return;
end
lines = regexp(text, '\r?\n', 'split');
lines = lines(~cellfun(@(l) isempty(strtrim(l)), lines));
if isempty(lines), error('mns:input', 'The file is empty.'); end
head = splitCsv(lines{1});
hasHeader = any(cellfun(@(h) isnan(num(h)) && isempty(parseComplexCell(h)), head));
if hasHeader, rows = lines(2:end); else, rows = lines; end
body = cellfun(@splitCsv, rows, 'UniformOutput', false);
if isempty(body), error('mns:input', 'The file has a header but no data rows.'); end
low = lower(head);

% wide export: frequency in column 1, one trace per column, one quantity per file
nRe = sum(~cellfun(@isempty, regexp(low, '^re\(z', 'once')));
nIm = sum(~cellfun(@isempty, regexp(low, '^im\(z', 'once')));
if hasHeader && ((nRe > 1 && nIm == 0) || (nIm > 1 && nRe == 0))
    fcol = cellfun(@(r) num(r{1}), body);
    bi = 1;
    for i = 1:numel(fcol)
        if abs(fcol(i) - f0MHz) < abs(fcol(bi) - f0MHz), bi = i; end
    end
    labels = regexprep(regexprep(head(2:end), '^.*?\]\s*-\s*', ''), '^.*?-\s*', '');
    vals = cellfun(@num, body{bi}(2:end));
    p = struct('kind', 'wide', 'isRe', nRe > 1, 'labels', {labels}, 'values', vals, 'freq', fcol(bi));
    return;
end

cr = 0; ci = 0;
if hasHeader
    cr = firstMatch(low, 're\s*\(\s*z'); ci = firstMatch(low, 'im\s*\(\s*z');
    if cr == 0, cr = firstMatch(low, '^(r|rin|re|real|resistance|zre|z_re|re_z|real\(z\))\>'); end
    if ci == 0, ci = firstMatch(low, '^(x|xin|im|imag|reactance|zim|z_im|im_z|imag\(z\))\>'); end
end
if cr == 0 || ci == 0
    % single complex column, or the first two numeric columns
    b1 = body{1}; cplx = 0;
    for i = 1:numel(b1), if ~isempty(parseComplexCell(b1{i})), cplx = i; break; end, end
    if cplx > 0
        R = []; X = [];
        for r = 1:numel(body)
            if numel(body{r}) < cplx, continue; end
            v = parseComplexCell(body{r}{cplx});
            if ~isempty(v), R(end+1) = v(1); X(end+1) = v(2); end %#ok<AGROW>
        end
        p = struct('kind', 'flat', 'R', R, 'X', X, 'params', emptyParams(), 'format', 'Complex column');
        return;
    end
    numeric = find(cellfun(@(c) isfinite(num(c)), b1));
    if numel(numeric) < 2
        error('mns:input', 'Could not find resistance and reactance columns. Use columns named R and X.');
    end
    if numel(numeric) == 2, cr = numeric(1); ci = numeric(2);
    else
        error('mns:input', 'Could not identify the resistance and reactance columns. Name them R and X, or use re(Z(1 1)) and im(Z(1 1)).');
    end
end
pcols = [];
if hasHeader
    for i = 1:numel(head)
        if i == cr || i == ci, continue; end
        if ~isempty(regexpi(head{i}, 'variation|^\*$|^db\(|^index$|^id$', 'once')), continue; end
        if numel(body{1}) >= i && isfinite(num(body{1}{i})), pcols(end+1) = i; end %#ok<AGROW>
    end
end
R = []; X = []; PV = cell(1, numel(pcols));
for r = 1:numel(body)
    row = body{r};
    rv = cellnum(row, cr); xv = cellnum(row, ci);
    if ~isfinite(rv) || ~isfinite(xv), continue; end
    R(end+1) = rv; X(end+1) = xv; %#ok<AGROW>
    for q = 1:numel(pcols), PV{q}(end+1) = cellnum(row, pcols(q)); end
end
if isempty(R), error('mns:input', 'No numeric rows found.'); end
params = emptyParams();
for q = 1:numel(pcols), params(q) = struct('name', head{pcols(q)}, 'values', PV{q}); end
if ~isempty(regexpi(head{cr}, 're\(z', 'once')), fmt = 'HFSS table'; else, fmt = 'Two-column list'; end
p = struct('kind', 'flat', 'R', R, 'X', X, 'params', params, 'format', fmt);
end

function P = emptyParams()
P = struct('name', {}, 'values', {});
end
function v = cellnum(row, i)
if i <= numel(row), v = num(row{i}); else, v = NaN; end
end
function i = firstMatch(c, pat)
i = find(~cellfun(@isempty, regexp(c, pat, 'once')), 1);
if isempty(i), i = 0; end
end

function v = num(s)
s = strtrim(char(s)); s = regexprep(s, '^"|"$', '');
m = regexp(s, '^[-+]?(\d+\.?\d*|\.\d+)([eE][-+]?\d+)?', 'match', 'once');
if isempty(m), v = NaN; else, v = str2double(m); end
end

function out = splitCsv(line)
line = char(line);
if isempty(regexp(line, '[,;\t]', 'once'))
    out = strsplit(strtrim(line), {' ', '\t'}, 'CollapseDelimiters', true);
    return;
end
out = {}; cur = ''; q = false;
for ch = line
    if ch == '"', q = ~q;
    elseif (ch == ',' || ch == ';' || ch == sprintf('\t')) && ~q, out{end+1} = cur; cur = ''; %#ok<AGROW>
    else, cur(end+1) = ch; end %#ok<AGROW>
end
out{end+1} = cur;
out = cellfun(@strtrim, out, 'UniformOutput', false);
end

function v = parseComplexCell(s)
s = regexprep(char(s), '\s', ''); s = regexprep(s, '^"|"$', '');
m = regexp(s, '^([-+]?(?:\d+\.?\d*|\.\d+)(?:[eE][-+]?\d+)?)([-+](?:\d+\.?\d*|\.\d+)?(?:[eE][-+]?\d+)?)[ij]$', 'tokens', 'once');
if isempty(m), v = []; return; end
if strcmp(m{2}, '+'), im = 1; elseif strcmp(m{2}, '-'), im = -1; else, im = str2double(m{2}); end
v = [str2double(m{1}), im];
end

function p = parseTouchstone(text)
unit = 1e9; fmt = 'MA'; par = 'S'; R0 = 50; rows = {};
L = regexp(text, '\r?\n', 'split');
for i = 1:numel(L)
    line = L{i}; k = find(line == '!', 1); if ~isempty(k), line = line(1:k-1); end
    line = strtrim(line);
    if isempty(line), continue; end
    if line(1) == '#'
        t = strsplit(upper(strtrim(line(2:end))));
        j = 1;
        while j <= numel(t)
            w = t{j};
            switch w
                case 'HZ', unit = 1; case 'KHZ', unit = 1e3; case 'MHZ', unit = 1e6; case 'GHZ', unit = 1e9;
                case {'S', 'Z', 'Y'}, par = w;
                case {'RI', 'MA', 'DB'}, fmt = w;
                case 'R', if j < numel(t), R0 = str2double(t{j+1}); end, j = j + 1;
            end
            j = j + 1;
        end
        continue;
    end
    v = str2double(strsplit(line));
    if numel(v) >= 3 && all(isfinite(v)), rows{end+1} = v; end %#ok<AGROW>
end
if isempty(rows), error('mns:input', 'No data rows found in the Touchstone file.'); end
n = numel(rows); R = zeros(1, n); X = R; f = R;
for i = 1:n
    r = rows{i};
    if strcmp(fmt, 'RI'), a = r(2); b = r(3);
    else
        if strcmp(fmt, 'DB'), mag = 10^(r(2)/20); else, mag = r(2); end
        ph = r(3)*pi/180; a = mag*cos(ph); b = mag*sin(ph);
    end
    switch par
        case 'S'
            dr = 1 - a; di = -b; d = dr*dr + di*di; nr = 1 + a; ni = b;
            zr = R0*(nr*dr + ni*di)/d; zi = R0*(ni*dr - nr*di)/d;
        case 'Z', zr = a*R0; zi = b*R0;
        otherwise, d = a*a + b*b; zr = R0*a/d; zi = -R0*b/d;
    end
    R(i) = zr; X(i) = zi; f(i) = r(1)*unit/1e6;
end
p = struct('kind', 'flat', 'R', R, 'X', X, 'params', struct('name', 'Frequency (MHz)', 'values', f), 'format', 'Touchstone');
end
