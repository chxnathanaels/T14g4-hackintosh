property t : "XeGfx T14"
on run
	set here to "/bin/bash " & quoted form of ((POSIX path of (path to me)) & "Contents/Resources/xe/x.sh")
	try
		set s to do shell script here & " state"
		if s is "none" then
			display dialog "XeGfx is not installed on this Mac." buttons {"OK"} default button "OK" with title t
			return
		else if s is "other" then
			display dialog "This is for XeGfx 0.3.0 on the ThinkPad T14 Gen 4. Another version is installed, so nothing was changed." buttons {"OK"} default button "OK" with title t
			return
		else if s is "old" or s is "stale" then
			set w to "Update XeGfx 0.3.0 to 0.3.1 for the ThinkPad T14 Gen 4?"
			if s is "stale" then set w to "Put in this newer build of XeGfx 0.3.1 for the T14?"
			display dialog w & return & return & "HDMI, the Blender fix and the Affinity fix are in it. XeGfx 0.3.0 is kept: if the first start gets stuck, hold the power button and turn the Mac on again. It then puts 0.3.0 back and restarts by itself." & return & return & "It needs your password, and can take a few minutes with nothing on the screen." buttons {"Cancel", "Update"} default button "Update" cancel button "Cancel" with title t
			my say_(my admin(here & " update"))
			return
		end if
		set {r, u} to {"Make a report", "Go back to XeGfx 0.3.0"}
		set {a, v, p} to {"Turn on HDMI at every start", "hdmi-on", "XeGfx 0.3.1 is installed. HDMI is off."}
		if s is "new" then set {a, v, p} to {"Turn off HDMI", "hdmi-off", "XeGfx 0.3.1 is installed. HDMI is on at every start."}
		if s is "new-failed" then set p to "XeGfx 0.3.1 is installed. A start with HDMI did not come through, so HDMI turned itself off."
		set c to choose from list {r, a, u} with title t with prompt p default items {r}
		if c is false then return
		set c to item 1 of c
		if c is u then
			my say_(my admin(here & " undo"))
		else if c is a then
			my say_(my admin(here & " " & v))
		else
			my admin(here & " report " & quoted form of ((POSIX path of (path to desktop folder)) & "xegfx-report.txt"))
			my say_("Done. The file xegfx-report.txt is on your Desktop.")
		end if
	on error msg number n
		if n is not -128 then display alert t message msg as critical
	end try
end run
on admin(c)
	with timeout of 3600 seconds
		return do shell script c with administrator privileges
	end timeout
end admin
on say_(m)
	display dialog m buttons {"OK"} default button "OK" with title t
end say_
