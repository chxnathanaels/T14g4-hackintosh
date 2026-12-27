property t : "XeGfx HDMI"
on run
	set here to "/bin/bash " & quoted form of ((POSIX path of (path to me)) & "Contents/Resources/hdmi/hdmi.sh")
	try
		set s to do shell script here & " state"
		if s is "off" or s is "old" then
			if s is "off" then set {w, b} to {"Install HDMI support for XeGfx 0.3.0 on the ThinkPad T14 Gen 4?", "Install"}
			if s is "old" then set {w, b} to {"Update HDMI support to this version?", "Update"}
			display dialog w & return & return & "Save your work first. It needs your password and a restart, and can take a few minutes with nothing on the screen." buttons {"Cancel", b} default button b cancel button "Cancel" with title t
			my say_(my admin(here & " on"))
			return
		end if
		set {a, v} to {"Turn on HDMI at every start", "auto"}
		if s is "auto" then set {a, v} to {"Stop turning on HDMI at every start", "manual"}
		set c to choose from list {"Make a report", a, "Undo the install"} with title t with prompt "HDMI is installed." default items {"Make a report"}
		if c is false then return
		set c to item 1 of c
		if c is "Undo the install" then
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
