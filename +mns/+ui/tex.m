function t = tex(s)
%TEX  The web edition's rich text (<b>, <sub>, entities) as TeX for text objects.
s = char(s);
s = strrep(s, '\', '\\');
s = regexprep(s, '([_^{}])', '\\$1');
s = regexprep(s, '<sub>(.*?)</sub>', '_{$1}');
s = regexprep(s, '<sup>(.*?)</sup>', '^{$1}');
s = regexprep(s, '<b>(.*?)</b>', '{\\bf $1}');
s = regexprep(s, '<br\s*/?>', newline);
s = regexprep(s, '<[^>]*>', '');
% named entities of the web edition's text: Greek letters as TeX, the rest as characters
for g = {'eta', 'Omega', 'Gamma', 'kappa', 'sigma', 'mu', 'Delta', 'theta', 'phi', 'lambda'}
    s = strrep(s, ['&' g{1} ';'], ['\' g{1} ' ']);
end
s = regexprep(s, '\\(\w+) ([_^])', '\\$1$2');      % no space before a sub- or superscript
s = strrep(s, '&times;', char(215)); s = strrep(s, '&minus;', char(8722)); s = strrep(s, '&ndash;', char(8211));
s = strrep(s, '&plusmn;', char(177)); s = strrep(s, '&deg;', char(176)); s = strrep(s, '&middot;', char(183));
s = strrep(s, '&amp;', '&'); s = strrep(s, '&lt;', '<'); s = strrep(s, '&gt;', '>'); s = strrep(s, '&nbsp;', ' ');
t = s;
end
