function limits(post, q)
%LIMITS  Background job: rows j0..j1 of the Limits map.
r = mns.limitsRows(q.p, q.x0, q.x1, q.y0, q.y1, q.n, q.j0, q.j1);
post('limits', r);
end
