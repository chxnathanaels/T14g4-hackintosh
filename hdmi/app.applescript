property t : "XeGfx HDMI"
on run
	set here to "/bin/bash " & quoted form of ((POSIX path of (path to me)) & "Contents/Resources/hdmi/hdmi.sh")
	try
		set s to do shell script here & " state"
		if s is "off" or s is "old" then
			set {w, b} to {"Install HDMI support for XeGfx 0.3.0 on the ThinkPad T14 Gen 4?", "Install"}
			if s is "old" then set {w, b} to {"Update HDMI support to this version?", "Update"}
			display dialog w & return & return & "After one restart, HDMI is ready at every start: just plug in the cable. If a start ever gets stuck, HDMI is off at the next one." & return & return & "It needs your password, and can take a few minutes with nothing on the screen." buttons {"Cancel", b} default button b cancel button "Cancel" with title t
			my say_(my admin(here & " on"))
			return
		end if
		set {r, u} to {"Make a report", "Undo the install"}
		set {a, v, p} to {"Turn on HDMI at every start", "auto", "HDMI is off."}
		if s is "auto" then set {a, v, p} to {"Turn off HDMI", "manual", "HDMI is on at every start."}
		if s is "failed" then set p to "A start with HDMI did not come through, so HDMI turned itself off."
		set c to choose from list {r, a, u} with title t with prompt p default items {r}
		if c is false then return
		set c to item 1 of c
		if c is u then
			my say_(my admin(here & " off"))
		else if c is a then
			my say_(my admin(here & " " & v))
		else
			my admin(here & " report " & quoted form of ((POSIX path of (path to desktop folder)) & "hdmi-report.txt"))
			my say_("Done. The file hdmi-report.txt is on your Desktop.")
		end if
	on error msg number n
		if n is not -128 then display alert t message msg as critical
	end try
end run
on admin(c)
	with timeout of 1800 seconds
		return do shell script c with administrator privileges
	end timeout
end admin
on say_(m)
	display dialog m buttons {"OK"} default button "OK" with title t
end say_
