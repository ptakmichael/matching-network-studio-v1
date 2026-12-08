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
s = strrep(s, '&amp;', '&'); s = strrep(s, '&lt;', '<'); s = strrep(s, '&gt;', '>'); s = strrep(s, '&nbsp;', ' ');
t = s;
end
