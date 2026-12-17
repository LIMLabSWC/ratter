function st = runrats_state(multi_string, is_broken)
% st = runrats_state(multi_string, is_broken)
% What this rig is doing, from the text on runrats' big Multi button (the same text the technician sees):
%   idle     'Load Protocol'          ready     'Run: AR13'           running  'End Session'
%   testing  'Manual Test'            saving    'Saving...'/'Reloading'
%   loading  'Loading...', 'Unloading...', 'Loading Test', 'Updating AR13', ...
%   crashed  'Crashed ...'            broken    the rig is marked broken
s = lower(strtrim(char(multi_string)));
if is_broken
    st = 'broken';
elseif strncmp(s, 'run', 3)
    st = 'ready';
elseif ~isempty(strfind(s, 'end session'))
    st = 'running';
elseif ~isempty(strfind(s, 'manual test'))
    st = 'testing';
elseif ~isempty(strfind(s, 'saving')) || ~isempty(strfind(s, 'reloading'))
    st = 'saving';
elseif ~isempty(strfind(s, 'crash'))
    st = 'crashed';
elseif ~isempty(strfind(s, 'load protocol'))
    st = 'idle';
elseif ~isempty(regexp(s, 'load|updat|complet|test', 'once'))
    st = 'loading';
else
    st = 'busy';
end
end
