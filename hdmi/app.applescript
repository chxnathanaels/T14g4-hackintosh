on run
	set here to POSIX path of (path to me) & "Contents/Resources/hdmi/hdmi.sh"
	set t to "XeGfx HDMI"
	try
		set isOn to (do shell script "/bin/bash " & quoted form of here & " state") is "on"
		if isOn then
			set b to button returned of (display dialog "HDMI support is installed." buttons {"Undo", "Make report", "Close"} default button "Close" with title t)
			if b is "Close" then return
			if b is "Make report" then
				set f to (POSIX path of (path to desktop folder)) & "hdmi-report.txt"
				do shell script "/bin/bash " & quoted form of here & " report " & quoted form of f with administrator privileges
				display dialog "Done. The file hdmi-report.txt is on your Desktop." buttons {"OK"} default button "OK" with title t
				return
			end if
			set verb to "off"
		else
			display dialog "Install HDMI support for XeGfx 0.3.0 on the ThinkPad T14 Gen 4?" & return & return & "Save your work first. It needs your password and a restart. It can take a few minutes with nothing on the screen." buttons {"Cancel", "Install"} default button "Install" cancel button "Cancel" with title t
			set verb to "on"
		end if
		with timeout of 1800 seconds
			set answer to do shell script "/bin/bash " & quoted form of here & " " & verb with administrator privileges
		end timeout
		display dialog answer buttons {"OK"} default button "OK" with title t
	on error msg number n
		if n is not -128 then display alert t message msg as critical
	end try
end run
