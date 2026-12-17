function [settings_file, protocol, msg] = rat_template(dirData, exp, rat)
% [settings_file, protocol, msg] = rat_template(dirData, experimenter, rat)
%
% For a rat that has no settings file yet (a new rat): the protocol of its schedule entry and that
% protocol's starting settings from Settings/<experimenter>/TEMPLATE/
%   settings_@<Protocol>_<experimenter>_TEMPLATE_<date>.mat   (newest one)
% If the template also has a session-automator stage file
%   pipeline_<Protocol>_<experimenter>_TEMPLATE_<date>.m
% it is copied into the rat's own folder as pipeline_<Protocol>_<experimenter>_<rat>_<today>.m (file
% name AND the function name inside), so the session automator picks it up when the protocol loads,
% and is added to SVN (committed with the settings at the end of the session).
%
% The rat's name inside the template is fixed by runrats right after loading. At the end of the first
% session BControl saves the rat's own settings file as usual; from then on the template is not used.
% Never throws: settings_file = '' and a message when there is no usable template.

settings_file = ''; protocol = ''; msg = '';
try
    protocol = plan_protocol(rat);
    if isempty(protocol)
        msg = 'no protocol in the schedule for this rat (Technicians page)';
        return;
    end
    svnmsg = svn_rat_folders(dirData, exp, 'TEMPLATE', true);
    if ~isempty(svnmsg), fprintf(2, 'rat_template: %s\n', svnmsg); end
    tdir = fullfile(dirData, 'Settings', exp, 'TEMPLATE');
    f = dir(fullfile(tdir, ['settings_@' protocol '_' exp '_TEMPLATE_*.mat']));
    if isempty(f)
        msg = ['no template for ' protocol ' in Settings/' exp '/TEMPLATE'];
        protocol = '';
        return;
    end
    names = sort({f.name});
    settings_file = fullfile(tdir, names{end});

    p = dir(fullfile(tdir, ['pipeline_' protocol '_' exp '_TEMPLATE_*.m']));
    if ~isempty(p)
        pnames = sort({p.name});
        src = fullfile(tdir, pnames{end});
        [~, oldname] = fileparts(src);
        newname = sprintf('pipeline_%s_%s_%s_%s', protocol, exp, rat, yearmonthday);
        dst = fullfile(dirData, 'Settings', exp, rat, [newname '.m']);
        if ~exist(dst, 'file')
            txt = strrep(fileread(src), oldname, newname);
            fid = fopen(dst, 'w');
            if fid < 0, error('cannot write %s', dst); end
            fwrite(fid, txt);
            fclose(fid);
            system(['svn add "' dst '"']);
        end
    end
catch err
    msg = ['template: ' err.message];
    settings_file = '';
end
end
