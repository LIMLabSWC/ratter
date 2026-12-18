function h = rig_health(varargin)
% h = rig_health()   Free space and video folder sizes of this rig, for the lab site (table rig_health):
%   free_gb, disk_gb   free / total space on the drive with C:\ratter (videos fill it up)
%   videos_gb          size of C:\ratter\training_videos, videos_top: its largest rat folders
%                      ('experimenter/rat 12.3 GB, ...')
% Run once at start-up and after each session (rig_health_report), never during a session: walking
% the video folders takes a moment. Never throws; whatever cannot be found stays NaN / ''.
% Options (tests): rig_health('videos_dir', '...', 'disk_root', '...')
%
% (No Bonsai count: a protocol that uses Bonsai closes any leftover one itself when it starts it,
% BonsaiCameraInterface 'init'. No MATLAB licence check: the university licence is renewed by
% signing in about every 30 days, which no file on the rig shows.)

opts = struct('videos_dir', '', 'disk_root', '');
for k = 1:2:numel(varargin), opts.(varargin{k}) = varargin{k+1}; end

h = struct('free_gb', NaN, 'disk_gb', NaN, 'videos_gb', NaN, 'videos_top', '');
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

% ---- videos ----
try
    vdir = opts.videos_dir;
    if isempty(vdir) && ~isempty(ratter), vdir = fullfile(ratter, 'training_videos'); end
    [h.videos_gb, h.videos_top] = video_sizes(vdir);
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


function [gb, top] = video_sizes(vdir)
% total size of the videos folder and its three largest <experimenter>/<rat> folders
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
        sizes(end+1, :) = {[exps(i).name '/' rats(j).name], b}; %#ok<AGROW>  % '/' survives the database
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
