function h = rig_health(varargin)
% h = rig_health()   What can stop this rig tomorrow, for the Technicians page (table rig_health):
%   free_gb, disk_gb   free / total space on the drive with C:\ratter (videos fill it up)
%   licence_end        latest end date of the MATLAB licence in this computer's licence files
%                      ('yyyy-mm-dd', 'perpetual', or '' when no file was found)
%   licence_file       the file that date came from
%   bonsai             how many Bonsai.exe are running (NaN when unknown)
%   videos_gb          size of C:\ratter\training_videos, videos_top: its largest rat folders
% Never throws; whatever cannot be found stays NaN / ''.
% Options (tests): rig_health('licence_dirs', {...}, 'videos_dir', '...', 'disk_root', '...')
%
% Video sizes are counted at most every 30 minutes (walking the folder takes a moment).

persistent vid_at vid_gb vid_top
opts = struct('licence_dirs', {{}}, 'videos_dir', '', 'disk_root', '');
for k = 1:2:numel(varargin), opts.(varargin{k}) = varargin{k+1}; end

h = struct('free_gb', NaN, 'disk_gb', NaN, 'licence_end', '', 'licence_file', '', ...
           'bonsai', NaN, 'videos_gb', NaN, 'videos_top', '');

ratter = ratter_root();

% ---- disk space ----
try
    root = opts.disk_root;
    if isempty(root)
        if ispc && ~isempty(ratter), root = ratter(1:3); elseif ispc, root = 'C:\'; else, root = '/'; end
    end
    f = java.io.File(root);
    h.free_gb = double(f.getUsableSpace()) / 1e9;
    h.disk_gb = double(f.getTotalSpace()) / 1e9;
    if h.disk_gb <= 0, h.free_gb = NaN; h.disk_gb = NaN; end
catch %#ok<CTCH>
end

% ---- MATLAB licence end date ----
try
    dirs = opts.licence_dirs;
    if isempty(dirs)
        dirs = {fullfile(matlabroot, 'licenses')};
        try dirs{end+1} = [prefdir '_licenses']; catch, end %#ok<CTCH,AGROW>  % ...\MATLAB\R2023b_licenses
    end
    [h.licence_end, h.licence_file] = licence_end(dirs);
catch %#ok<CTCH>
end

% ---- Bonsai processes ----
try
    if ispc
        [st, out] = system('tasklist /FI "IMAGENAME eq Bonsai.exe" /NH');
        if st == 0, h.bonsai = numel(regexpi(out, 'Bonsai\.exe')); end
    end
catch %#ok<CTCH>
end

% ---- videos ----
try
    vdir = opts.videos_dir;
    if isempty(vdir) && ~isempty(ratter), vdir = fullfile(ratter, 'training_videos'); end
    if isempty(vid_at) || now - vid_at > 30/1440 || ~isempty(opts.videos_dir)
        vid_at = now;
        [vid_gb, vid_top] = video_sizes(vdir);
    end
    h.videos_gb = vid_gb; h.videos_top = vid_top;
catch %#ok<CTCH>
end
end


function r = ratter_root()
% the ratter folder (the one that holds ExperPort), '' if unknown
r = '';
try
    p = fileparts(which('newstartup'));          % ...\ratter\ExperPort
    if ~isempty(p), r = fileparts(p); end
catch %#ok<CTCH>
end
end


function [best, file] = licence_end(dirs)
% latest MATLAB end date in the licence files ('INCREMENT MATLAB MLM 38 30-sep-2027 ...');
% 01-jan-0000 means perpetual
best = ''; file = ''; bestnum = -Inf; perpetual = '';
months = {'jan','feb','mar','apr','may','jun','jul','aug','sep','oct','nov','dec'};
for i = 1:numel(dirs)
    if ~exist(dirs{i}, 'dir'), continue; end
    fl = [dir(fullfile(dirs{i}, '*.lic')); dir(fullfile(dirs{i}, '*.dat'))];
    for j = 1:numel(fl)
        fn = fullfile(dirs{i}, fl(j).name);
        txt = fileread(fn);
        tok = regexpi(txt, 'INCREMENT\s+MATLAB\s+\S+\s+\S+\s+(\d{1,2})-([a-z]{3})-(\d{4})', 'tokens');
        for k = 1:numel(tok)
            d = str2double(tok{k}{1}); m = find(strcmpi(tok{k}{2}, months)); y = str2double(tok{k}{3});
            if isempty(m) || isnan(d) || isnan(y), continue; end
            if y == 0, perpetual = fn; continue; end
            n = datenum(y, m, d);
            if n > bestnum
                bestnum = n; best = datestr(n, 'yyyy-mm-dd'); file = fn;
            end
        end
    end
end
if isempty(best) && ~isempty(perpetual)
    best = 'perpetual'; file = perpetual;
end
end


function [gb, top] = video_sizes(vdir)
% total size of the videos folder and its three largest <experimenter>\<rat> folders
gb = NaN; top = '';
if isempty(vdir) || ~exist(vdir, 'dir'), return; end
sizes = {}; total = 0;
exps = dir(vdir);
for i = 1:numel(exps)
    if ~exps(i).isdir || any(strcmp(exps(i).name, {'.', '..'})), continue; end
    rats = dir(fullfile(vdir, exps(i).name));
    for j = 1:numel(rats)
        if ~rats(j).isdir || any(strcmp(rats(j).name, {'.', '..'})), continue; end
        b = folder_bytes(fullfile(vdir, exps(i).name, rats(j).name));
        total = total + b;
        sizes(end+1, :) = {[exps(i).name '\' rats(j).name], b}; %#ok<AGROW>
    end
end
gb = total / 1e9;
if ~isempty(sizes)
    [~, o] = sort(cell2mat(sizes(:, 2)), 'descend');
    parts = {};
    for k = o(1:min(3, numel(o)))'
        parts{end+1} = sprintf('%s %.1f GB', sizes{k, 1}, sizes{k, 2} / 1e9); %#ok<AGROW>
    end
    top = strjoin(parts, ', ');
end
end


function b = folder_bytes(d)
b = 0;
f = dir(d);
for i = 1:numel(f)
    if any(strcmp(f(i).name, {'.', '..'})), continue; end
    if f(i).isdir
        b = b + folder_bytes(fullfile(d, f(i).name));
    else
        b = b + f(i).bytes;
    end
end
end
