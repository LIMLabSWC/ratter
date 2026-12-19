function rig_health_report(rig)
% rig_health_report(rig)   Write this rig's free space and video folder sizes (rig_health.m) to the lab
% database table rig_health, shown on the rat categorization site (home page: all rigs; Technicians
% page: room 172). Called once when runrats / NeuropixelNeuroblueprint start and after each session,
% when the rig is idle - never during a session. Never throws: without the database nothing happens.
here = pwd;                      % bdata finds its password file relative to the current folder, and at the
back = onCleanup(@() cd(here)); %#ok<NASGU>   % end of a session runrats is still in the rat's settings folder
try
    if isempty(rig) || ~isnumeric(rig) || isnan(rig(1)), return; end
    try
        d = bSettings('get', 'GENERAL', 'Main_Code_Directory');
        if ~ischar(d) || ~exist(d, 'dir'), d = fileparts(which('newstartup')); end
        cd(d);
    catch %#ok<CTCH>
    end
    h = rig_health();
    bdata(['insert into rig_health (rig, free_gb, disk_gb, bonsai_count, videos_gb, videos_top, updated_at) ' ...
           'values ({S}, {S}, {S}, NULL, {S}, "{S}", now()) ' ...
           'on duplicate key update free_gb = values(free_gb), disk_gb = values(disk_gb), bonsai_count = NULL, ' ...
           'videos_gb = values(videos_gb), videos_top = values(videos_top), updated_at = now()'], ...
          num(rig), num(h.free_gb), num(h.disk_gb), num(h.videos_gb), txt(h.videos_top, 250));
catch err
    disp(['rig health: ', err.message]);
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
if ~ischar(x), x = ''; end
s = strtrim(x);
if isempty(s), s = '-'; end
if numel(s) > maxlen, s = s(1:maxlen); end
end
