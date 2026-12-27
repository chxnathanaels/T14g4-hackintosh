property t : "XeGfx HDMI"
on run
	set here to "/bin/bash " & quoted form of ((POSIX path of (path to me)) & "Contents/Resources/hdmi/hdmi.sh")
	try
		if (do shell script here & " state") is "off" then
			display dialog "Install HDMI support for XeGfx 0.3.0 on the ThinkPad T14 Gen 4?" & return & return & "HDMI stays off until you turn it on in this app. Save your work first. It needs your password and a restart, and can take a few minutes with nothing on the screen." buttons {"Cancel", "Install"} default button "Install" cancel button "Cancel" with title t
			my say_(my admin(here & " on"))
			return
		end if
		set c to choose from list {"Turn on HDMI", "Make a report", "Undo the install"} with title t with prompt "HDMI lasts until you restart." default items {"Turn on HDMI"}
		if c is false then return
		set c to item 1 of c
		if c is "Undo the install" then
			my say_(my admin(here & " off"))
		else if c is "Make a report" then
			my admin(here & " report " & quoted form of ((POSIX path of (path to desktop folder)) & "hdmi-report.txt"))
			my say_("Done. The file hdmi-report.txt is on your Desktop.")
		else
			display dialog "Save your work first, in case something goes wrong." buttons {"Cancel", "Turn on"} default button "Turn on" cancel button "Cancel" with title t
			set a to my admin(here & " start")
			if a is "LOGOUT" then
				my say_("HDMI is ready, but macOS only sees it after you log out." & return & return & "Choose Log Out in the Apple menu, log in again, then plug in the cable. Don't restart: that turns HDMI off again.")
			else
				my say_(a)
			end if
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
