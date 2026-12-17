function msg = svn_rat_folders(dirData, exp, rat, settings_only)
% msg = svn_rat_folders(dirData, experimenter, rat, [settings_only])
%
% Makes this rat's folders usable on this rig by fetching them from the central SVN repository,
% instead of creating them here (a folder created on the rig clashes with the same folder that
% already exists in the repository, which is what broke commits when a rat moved to another rig):
%   Settings/<experimenter>/<rat>  with all its files (settings and stage files are small), updated
%   Data/<experimenter>/<rat>      as an empty folder: old data is NOT downloaded, but today's data
%                                  file can be added and committed into it
% A rat that has no folder in the repository yet (a new rat) gets it created there first.
% settings_only = true skips the Data folder (used for the TEMPLATE folder).
%
% Never throws: returns '' when everything worked, otherwise a short message to show/log.

if nargin < 4, settings_only = false; end
msg = '';
try
    auth = svn_auth();
    root = svn_url(dirData);
    if isempty(root)
        msg = 'SoloData is not an SVN working copy';
        return;
    end
    parts = {'Settings', 'infinity'; 'Data', 'empty'};
    if settings_only, parts = parts(1, :); end
    for k = 1:size(parts, 1)
        rel    = [parts{k, 1} '/' exp '/' rat];
        localp = fullfile(dirData, parts{k, 1}, exp, rat);
        % 1. the folder must exist in the repository
        if ~svn_ok(['svn info "' root '/' rel '"' auth], true)
            if ~svn_ok(['svn mkdir --parents "' root '/' rel '" -m "Add ' rel ' (runrats)"' auth])
                msg = ['could not create ' rel ' in SVN'];
                continue;
            end
        end
        % 2. an old folder made on this rig but never committed would block the update: move it aside
        if exist(localp, 'dir') && ~svn_ok(['svn info "' localp '"'], true)
            aside = [localp '_unversioned_' datestr(now, 'yymmdd_HHMMSS')];
            movefile(localp, aside);
            msg = ['moved an old unversioned folder to ' aside];
        end
        % 3. fetch it (or bring it up to date, so settings saved on another rig are used)
        if exist(localp, 'dir')
            ok = svn_ok(['svn update "' localp '"' auth]);
        else
            ok = svn_ok(['svn update --parents --set-depth ' parts{k, 2} ' "' localp '"' auth]);
        end
        if ~ok && isempty(msg)
            msg = ['SVN update failed for ' rel];
        end
    end
catch err
    msg = ['SVN: ' err.message];
end
end


function ok = svn_ok(cmd, quiet)
% run an svn command; print its error unless quiet (used for 'does it exist?' checks)
[status, out] = system(cmd);
ok = (status == 0);
if ~ok && (nargin < 2 || ~quiet)
    fprintf(2, 'svn_rat_folders: %s\n', strtrim(out));
end
end


function url = svn_url(folder)
% URL of a working-copy folder in the repository ('' if it is not one)
url = '';
[status, out] = system(['svn info "' folder '"']);
if status == 0
    t = regexp(out, '^URL: (.*?)\s*$', 'tokens', 'lineanchors', 'once');
    if ~isempty(t), url = strtrim(t{1}); end
end
end


function auth = svn_auth()
% --username/--password from PASSWORD_CONFIG-DO_NOT_VERSIONCONTROL.mat (the file runrats already uses
% to commit), '' if it cannot be found (then svn uses the login cached on this rig).
auth = '';
f = which('PASSWORD_CONFIG-DO_NOT_VERSIONCONTROL.mat');
if isempty(f)
    code = bSettings('get', 'GENERAL', 'Main_Code_Directory');
    candidates = {fullfile(pwd, '..', 'PASSWORD_CONFIG-DO_NOT_VERSIONCONTROL.mat')};
    if ischar(code)
        candidates{end+1} = fullfile(code, '..', 'PASSWORD_CONFIG-DO_NOT_VERSIONCONTROL.mat');
    end
    for i = 1:numel(candidates)
        if exist(candidates{i}, 'file'), f = candidates{i}; break; end
    end
end
if isempty(f), return; end
c = load(f);
if isfield(c, 'svn_user') && isfield(c, 'svn_password')
    auth = sprintf(' --username "%s" --password "%s" --non-interactive', char(c.svn_user), char(c.svn_password));
end
end
