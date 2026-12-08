function out = nrange(spec, nmax, kmax)
%NRANGE  Parse an element-count list: '6', '2-8', '2,4,6', '3-9:2', '2-4, 8'.
if nargin < 2, nmax = 12; end
if nargin < 3, kmax = 8; end
s = regexprep(char(string(spec)), '\s', ''); s = strrep(s, ';', ',');
if isempty(s), error('mns:input', 'Enter an element count, for example 4, 2-6 or 2,4,6.'); end
N = [];
toks = strsplit(s, ',');
for i = 1:numel(toks)
    tok = toks{i};
    if isempty(tok), continue; end
    if isempty(regexp(tok, '^\d+(-\d+)?(:\d+)?$', 'once'))
        error('mns:input', '"%s" is not a valid element count.', tok);
    end
    st = 1; ab = tok;
    q = find(tok == ':', 1);
    if ~isempty(q), st = str2double(tok(q+1:end)); ab = tok(1:q-1); end
    q = find(ab == '-', 1);
    if isempty(q), a = str2double(ab); b = a; else, a = str2double(ab(1:q-1)); b = str2double(ab(q+1:end)); end
    if st < 1, error('mns:input', 'Step in "%s" must be at least 1.', tok); end
    if b < a, [a, b] = deal(b, a); end
    N = [N, a:st:b]; %#ok<AGROW>
end
out = unique(N);
if isempty(out), error('mns:input', 'No element counts found.'); end
if out(1) < 1, error('mns:input', 'Element count must be at least 1.'); end
if out(end) > nmax, error('mns:input', 'Element count must be %d or less.', nmax); end
if numel(out) > kmax, error('mns:input', 'At most %d element counts per run.', kmax); end
end
