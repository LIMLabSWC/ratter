function [err] = sendendtime(obj)
% function [err] = sendendtime(obj)
%
% Marks this session as ended in sess_started (was_ended = 1) and stamps its end
% time. Called by runrats and NeuropixelNeuroblueprint right after the data file is
% saved, so every session that has a start row gets an end, whatever the protocol
% and whether or not the protocol saves a summary. The end time itself is set by
% the database procedure set_sess_ended (the first end recorded is kept).

try
	rigID = getRigID;
	if isnan(rigID)
		% not a real rig: nothing was sent at the start either
		err = 42;
		return
	end
	sessid = getSessID(obj);
	bdata('call set_sess_ended("{Si}", "{Si}")', sessid, 1);
	err = 0;
catch
	fprintf(2, 'Failed to send endtime to sql\n');
	showerror
	err = 1;
end
