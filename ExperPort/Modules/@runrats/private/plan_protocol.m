function p = plan_protocol(rat)
% p = plan_protocol(rat): the protocol of this rat's schedule entry for today (Technicians page),
% '' if there is none or the database cannot be reached.
p = '';
try
    x = bdata(['select protocol from scheduler where ratname="{S}" and start_date <= curdate() ' ...
               'and (end_date is null or end_date >= curdate()) and protocol <> "" ' ...
               'order by kind = "plan" desc, id desc'], rat);
    if iscell(x) && ~isempty(x)
        p = strtrim(x{1});
    end
catch %#ok<CTCH>
end
end
