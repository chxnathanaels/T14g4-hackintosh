-- Touchpad for the ThinkPad T14 Gen 4
property t : "T14 Touchpad"
on admin(c)
	return do shell script c & " 2>&1" with administrator privileges with prompt "T14 Touchpad needs your Mac password."
end admin
on run
	set here to "/bin/bash " & quoted form of ((POSIX path of (path to me)) & "Contents/Resources/tp/t.sh")
	try
		set s to do shell script here & " state"
		if s is "no" then
			set p to "The new touchpad driver is not running yet."
			set d to "Install"
		else if s is "1" then
			set p to "The new touchpad driver is running."
			set d to "Compare old and new"
		else
			set p to "The new touchpad driver is running, with the old way of reading."
			set d to "Compare old and new"
		end if
		set c to choose from list {"Install", "Compare old and new", "Go back to the old driver"} with title t with prompt p default items {d}
		if c is false then return
		set c to item 1 of c
		if c is "Install" then
			set r to my admin(here & " install")
		else if c is "Go back to the old driver" then
			set r to my admin(here & " undo")
		else
			display dialog "Unplug the charger. After you enter your password, move one finger on the touchpad without stopping until a message appears, about 90 seconds." buttons {"Cancel", "Start"} default button "Start" cancel button "Cancel" with title t
			set r to my admin(here & " measure " & quoted form of ((POSIX path of (path to desktop folder)) & "touchpad.txt"))
			set r to r & return & return & "The file touchpad.txt is on your Desktop."
		end if
		if r contains "Restart to use it" then
			if button returned of (display dialog r buttons {"Later", "Restart"} default button "Restart" with title t) is "Restart" then tell application "System Events" to restart
		else
			display dialog r buttons {"OK"} default button "OK" with title t
		end if
	on error e number n
		if n is not -128 then display dialog e buttons {"OK"} default button "OK" with title t
	end try
end run
