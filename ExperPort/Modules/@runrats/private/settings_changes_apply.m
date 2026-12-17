function summary = settings_changes_apply(protocol, rat, sessid)
% summary = settings_changes_apply(protocol, rat, sessid)
%
% "Changes for next session" from the rat dashboard (table settings_changes): after the rat's settings
% have loaded, apply its waiting changes, one at a time, the way a change typed into the protocol window
% is applied (set the value, then run that setting's own callback so everything that depends on it
% updates). The change then becomes part of this session's saved settings, so it carries on afterwards.
%
% Safe when the protocol code changes: a change is SKIPPED, the old value kept and the reason recorded
% (shown on the rig and on the dashboard) when the setting no longer exists, the value does not fit its
% type or menu options, or applying it raises an error. Nothing here can stop the protocol from loading.
%
% A change applied in a session that never saved (crash) is applied again next time; runrats marks
% changes 'saved' at the end of a session that saved its settings.

summary = '';
try
    [id, param, newv] = bdata(['select id, param, new_value from settings_changes where ratname = "{S}" ' ...
        'and protocol = "{S}" and status in ("waiting", "applied") order by id'], rat, protocol);
catch %#ok<CTCH>
    return;                     % no database / no table: nothing to do
end
if isempty(id), return; end
if ~iscell(param), param = {param}; newv = {newv}; end
applied = {}; skipped = {};
for i = 1:numel(id)
    newtxt = strtrim(char(newv{i}));
    [ok, oldtxt, why] = apply_one(protocol, strtrim(char(param{i})), newtxt);
    try
        if ok
            bdata(['update settings_changes set status = "applied", ' ...
                   'old_value = if(old_value is null, "{S}", old_value), applied_at = now(), ' ...
                   'applied_sessid = {S}, result = "applied when the settings loaded" where id = {S}'], ...
                  txt(oldtxt), num(sessid), num(id(i)));
            applied{end+1} = sprintf('%s %s -> %s', param{i}, oldtxt, newtxt); %#ok<AGROW>
        else
            bdata('update settings_changes set status = "skipped", result = "{S}", applied_at = now() where id = {S}', ...
                  txt(why), num(id(i)));
            skipped{end+1} = sprintf('%s (%s)', param{i}, why); %#ok<AGROW>
        end
    catch %#ok<CTCH>
    end
end
if ~isempty(applied), summary = ['Changes from the dashboard: ' strjoin(applied, '; ')]; end
if ~isempty(skipped), summary = [summary, ' | NOT applied: ', strjoin(skipped, '; ')]; end
end


function [ok, oldtxt, why] = apply_one(protocol, param, newtxt)
ok = false; oldtxt = ''; why = '';
try
    h = get_sphandle('owner', protocol, 'name', param);
catch %#ok<CTCH>
    h = {};
end
if isempty(h),    why = 'setting no longer exists in the protocol'; return; end
if numel(h) > 1,  why = 'more than one setting has this name';       return; end
h = h{1};
old = value(h);
oldtxt = to_txt(old);
t = get_type(h);

% the new value in the type of the setting
if strcmpi(t, 'menu')
    try
        opts = get(get_ghandle(h), 'String');
        if ischar(opts), opts = cellstr(opts); end
        opts = cellfun(@(o) strtrim(num2str(o)), opts, 'UniformOutput', false);
    catch %#ok<CTCH>
        opts = {};
    end
    if ~isempty(opts) && ~any(strcmp(opts, newtxt))
        why = ['"' newtxt '" is not one of the menu options'];
        return;
    end
    if isnumeric(old), newval = str2double(newtxt); else newval = newtxt; end
elseif isnumeric(old) || islogical(old)
    newval = str2double(newtxt);
    if numel(old) ~= 1 || isnan(newval)
        why = ['"' newtxt '" is not a number for this setting'];
        return;
    end
    if strcmpi(t, 'solotoggler') && ~any(newval == [0 1])
        why = 'an on/off setting needs 0 or 1';
        return;
    end
elseif ischar(old)
    newval = newtxt;
else
    why = 'this kind of setting cannot be changed from the dashboard';
    return;
end

% apply it like a change made in the window; on any error put the old value back
try
    h.value = newval;
    callback(h);
    ok = true;
catch err
    try h.value = old; callback(h); catch, end %#ok<CTCH>
    why = ['error while applying: ' err.message];
end
end


function s = to_txt(x)
if ischar(x), s = x; elseif isnumeric(x) || islogical(x), s = num2str(x); else s = class(x); end
s = strtrim(s);
if numel(s) > 250, s = s(1:250); end
end

function s = txt(x)
s = strtrim(char(x)); if isempty(s), s = '-'; end
if numel(s) > 250, s = s(1:250); end
end

function s = num(x)
if isempty(x) || ~isnumeric(x) || ~isfinite(double(x(1))), s = 'NULL'; else s = sprintf('%.10g', double(x(1))); end
end
