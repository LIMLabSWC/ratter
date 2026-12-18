function varargout = remote_rig(action, varargin)
% Database side of remote control from the Technicians page (tables rig_status, rig_requests; see
% limlab_internal/sql/rig_control_setup.sql). Called by runrats('remote_tick') every 5 s.
%
%   remote_rig('report', rig, state, rat, experimenter, protocol, detail)   write this rig's state
%   req = remote_rig('next', rig)            oldest waiting request (struct) or [] ; expires old ones
%   remote_rig('mark', id, status, result)   taken | done | failed | expired
%   [ok, why] = remote_rig('allowed', req, state, current_rat, multi_enabled)
%   remote_rig('health', rig)                 every 5 min: disk space, licence end, Bonsai (rig_health)
%            actions: load | run | stop | unload (cancel a Load before Run)
%
% Every database call is wrapped by the caller; nothing here ever stops runrats.

EXPIRE_S = 600;     % a request the rig has not picked up within 10 minutes is dropped
HEALTH_S = 300;     % disk / licence / Bonsai are reported every 5 minutes
persistent health_at

switch action
    case 'report'
        [rig, state, rat, exp, prot, detail] = varargin{:};
        [n, hitp] = progress();
        if ~any(strcmp(state, {'running', 'saving'})), n = NaN; hitp = NaN; end
        bdata(['insert into rig_status (rig, state, ratname, experimenter, protocol, detail, n_trials, hit_pct, updated_at) ' ...
               'values ({S}, "{S}", "{S}", "{S}", "{S}", "{S}", {S}, {S}, now()) on duplicate key update ' ...
               'state = values(state), ratname = values(ratname), experimenter = values(experimenter), ' ...
               'protocol = values(protocol), detail = values(detail), n_trials = values(n_trials), ' ...
               'hit_pct = values(hit_pct), updated_at = now()'], ...
              num(rig), txt(state), txt(rat), txt(exp), txt(prot), txt(detail, 250), num(n), num(hitp));

    case 'health'
        rig = varargin{1};
        if ~isempty(health_at) && (now - health_at) * 86400 < HEALTH_S, return; end
        health_at = now;
        h = rig_health();
        bdata(['insert into rig_health (rig, free_gb, disk_gb, licence_end, licence_file, bonsai_count, ' ...
               'videos_gb, videos_top, updated_at) values ({S}, {S}, {S}, "{S}", "{S}", {S}, {S}, "{S}", now()) ' ...
               'on duplicate key update free_gb = values(free_gb), disk_gb = values(disk_gb), ' ...
               'licence_end = values(licence_end), licence_file = values(licence_file), ' ...
               'bonsai_count = values(bonsai_count), videos_gb = values(videos_gb), ' ...
               'videos_top = values(videos_top), updated_at = now()'], ...
              num(rig), num(h.free_gb), num(h.disk_gb), txt(h.licence_end, 20), txt(h.licence_file, 250), ...
              num(h.bonsai), num(h.videos_gb), txt(h.videos_top, 250));

    case 'next'
        rig = varargin{1};
        varargout{1} = [];
        [id, act, rat, exp, who, age] = bdata(['select id, action, ratname, experimenter, requested_by, ' ...
            'timestampdiff(second, requested_at, now()) as age from rig_requests where rig = {S} and status = "waiting" ' ...
            'order by id'], num(rig));
        for i = 1:numel(id)
            if age(i) > EXPIRE_S
                remote_rig('mark', id(i), 'expired', 'not picked up within 10 minutes');
                continue;
            end
            varargout{1} = struct('id', id(i), 'action', lower(strtrim(act{i})), 'rat', strtrim(rat{i}), ...
                                  'experimenter', strtrim(exp{i}), 'who', strtrim(who{i}));
            return;
        end

    case 'mark'
        [id, status, result] = varargin{:};
        bdata('update rig_requests set status = "{S}", result = "{S}", handled_at = now() where id = {S}', ...
              status, txt(result, 250), num(id));

    case 'allowed'
        [req, state, currat, enabled] = varargin{:};
        ok = false; why = '';
        switch req.action
            case 'load'
                if any(strcmp(state, {'idle', 'ready'}))
                    ok = true;
                else
                    why = ['the rig is ' state];
                end
            case 'run'
                if ~strcmp(state, 'ready')
                    why = ['the rig is ' state ', not ready'];
                elseif ~strcmpi(currat, req.rat)
                    why = [currat ' is loaded on this rig, not ' req.rat];
                elseif ~enabled
                    why = 'this rat needs the safety confirmation at the rig';
                else
                    ok = true;
                end
            case 'stop'
                if ~strcmp(state, 'running')
                    why = ['the rig is ' state ', not running'];
                elseif ~isempty(req.rat) && ~strcmpi(currat, req.rat)
                    why = [currat ' is running on this rig, not ' req.rat];
                else
                    ok = true;
                end
            case 'unload'
                % cancel a Load: only before Run (manual test, or loaded and waiting), only this rat
                if ~any(strcmp(state, {'testing', 'ready'}))
                    why = ['the rig is ' state ', nothing to cancel'];
                elseif ~strcmpi(currat, req.rat)
                    why = [currat ' is loaded on this rig, not ' req.rat];
                else
                    ok = true;
                end
            otherwise
                why = ['unknown request ' req.action];
        end
        varargout = {ok, why};
end
end


function [n, hitp] = progress()
% trials done and % correct so far in the running session ('' when the protocol does not have them)
n = NaN; hitp = NaN;
try
    h = get_sphandle('fullname', 'n_completed_trials');
    if ~isempty(h), n = value(h{1}); end
    h = get_sphandle('fullname', 'hit_history');
    if ~isempty(h)
        x = value(h{1});
        x = x(~isnan(x));
        if ~isempty(x), hitp = 100 * mean(x); end
    end
catch %#ok<CTCH>
end
end


function s = num(x)
% a number for an unquoted SQL value; NaN / empty / not a number -> NULL
if isempty(x) || ~isnumeric(x) || ~isfinite(double(x(1)))
    s = 'NULL';
else
    s = sprintf('%.10g', double(x(1)));
end
end


function s = txt(x, maxlen)
% text for a quoted SQL value; never empty (bdata turns '' into the text 'NULL')
if iscell(x), x = sprintf('%s ', x{:}); end
if ~ischar(x), x = ''; end
s = strtrim(x);
if isempty(s), s = '-'; end
if nargin > 1 && numel(s) > maxlen, s = s(1:maxlen); end
end
