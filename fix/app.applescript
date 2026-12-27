on run
	set here to POSIX path of (path to me) & "Contents/Resources/fix/fix.sh"
	try
		set isOn to (do shell script "/bin/bash " & quoted form of here & " state") is "on"
	on error msg
		display alert "XeGfx Fixes" message msg as critical
		return
	end try
	if isOn then
		set b to button returned of (display dialog "The Affinity canvas fix is installed." buttons {"Undo", "Close"} default button "Close" with title "XeGfx Fixes")
		if b is "Close" then return
		set verb to "off"
	else
		set b to button returned of (display dialog "Install the Affinity canvas fix for XeGfx 0.3.0?" & return & return & "Save your work first. It needs your password and a restart." buttons {"Cancel", "Install"} default button "Install" cancel button "Cancel" with title "XeGfx Fixes")
		set verb to "on"
	end if
	try
		set answer to do shell script "/bin/bash " & quoted form of here & " " & verb with administrator privileges
		display dialog answer buttons {"OK"} default button "OK" with title "XeGfx Fixes"
	on error msg number n
		if n is not -128 then display alert "XeGfx Fixes" message msg as critical
	end try
end run
