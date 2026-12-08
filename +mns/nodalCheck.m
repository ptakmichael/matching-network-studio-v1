function eta = nodalCheck(lines, f0)
%NODALCHECK  Independent check: parse the netlist text and solve it by nodal
%   analysis at f0. Shares no code with the ABCD cascade.
w = 2*pi*f0; names = {'0'}; ids = -1;
vnode = NaN; Pav = NaN; br = struct('a', {}, 'b', {}, 'y', {}, 'z', {}); iRL = 0;
    function k = id(n)
        q = find(strcmp(names, n), 1);
        if isempty(q), names{end+1} = n; ids(end+1) = numel(names) - 2; q = numel(names); end
        k = ids(q);
    end
for i = 1:numel(lines)
    l = strtrim(lines{i});
    if isempty(l) || l(1) == '*', continue; end
    if l(1) == '.'
        m = regexp(l, '^\.param P_avail = (.*)$', 'tokens', 'once');
        if ~isempty(m), Pav = str2double(m{1}); end
        continue;
    end
    t = strsplit(l);
    if strcmp(t{1}, 'V1'), vnode = id(t{2}); id(t{3}); continue; end
    v = str2double(t{4}); rs = 0;
    if numel(t) >= 5, q = strsplit(t{5}, '='); rs = str2double(q{2}); end
    switch t{1}(1)
        case 'R', z = [v 0];
        case 'L', z = [rs, w*v];
        case 'C', z = [rs, -1/(w*v)];
        otherwise, error('mns:netlist', 'Unknown element %s', t{1});
    end
    d = z(1)^2 + z(2)^2;
    br(end+1) = struct('a', id(t{2}), 'b', id(t{3}), 'y', [z(1)/d, -z(2)/d], 'z', z); %#ok<AGROW>
    if strcmp(t{1}, 'R_L'), iRL = numel(br); end
end
% unknowns: every node except ground (-1) and the driven node
free = setdiff(unique([br.a, br.b]), [-1, vnode]);
n = numel(free); A = zeros(n); rhs = zeros(n, 1);
pos = @(k) find(free == k, 1);
for q = 1:numel(br)
    b = br(q); y = complex(b.y(1), b.y(2)); ia = pos(b.a); ib = pos(b.b);
    if ~isempty(ia)
        A(ia, ia) = A(ia, ia) + y;
        if ~isempty(ib), A(ia, ib) = A(ia, ib) - y; elseif b.b == vnode, rhs(ia) = rhs(ia) + y; end
    end
    if ~isempty(ib)
        A(ib, ib) = A(ib, ib) + y;
        if ~isempty(ia), A(ib, ia) = A(ib, ia) - y; elseif b.a == vnode, rhs(ib) = rhs(ib) + y; end
    end
end
V = A\rhs;
    function v = volt(k)
        if k == vnode, v = 1; elseif k == -1, v = 0; else, v = V(pos(k)); end
    end
b = br(iRL);
I = (volt(b.a) - volt(b.b))/b.z(1);
eta = 0.5*abs(I)^2*b.z(1)/Pav;
end
