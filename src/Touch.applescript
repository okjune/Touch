-- Touch: a Finder toolbar button that creates a new text file
-- (named after the Unix `touch` command, which creates empty files).
-- Creates an empty "untitled.txt" in the folder shown in the front Finder window
-- ("untitled 2.txt", "untitled 3.txt", ... if the name is taken),
-- selects it, and presses Return so you can type the new name right away.
--
-- The first time it is opened (the icon helper is not set up yet) it sets itself up instead
-- and shows how to put it in the Finder toolbar.

set appPath to POSIX path of (path to me) -- ".../Touch.app/"
set setup to quoted form of (appPath & "Contents/Resources/setup.sh")
set ready to true
try
	do shell script setup & " --check"
on error
	set ready to false
end try
if not ready then
	firstRun(appPath, setup)
	return
end if

tell application "Finder"
	set dir to insertion location
	set n to "untitled.txt"
	set i to 1
	repeat while exists file n of dir
		set i to i + 1
		set n to "untitled " & i & ".txt"
	end repeat
	set f to make new file at dir with properties {name:n}
	activate
	select f
end tell

-- Start renaming. Bring Finder to the front first so the Return key reaches it.
-- Pressing a key needs the Accessibility permission; without it the file is still there, selected.
-- Finder is usually in front already (the button is in its toolbar), so this rarely waits.
try
	tell application "System Events"
		set frontmost of process "Finder" to true
		repeat 20 times -- up to a second
			if frontmost of process "Finder" then exit repeat
			delay 0.05
		end repeat
		key code 36 -- Return
	end tell
on error
	askForAccessibility()
end try

-- Explains the missing Accessibility permission, unless the user chose not to be asked again.
on askForAccessibility()
	try
		if (do shell script "defaults read io.github.okjune.Touch NoRenameHint") is "1" then return
	end try
	activate
	set answer to button returned of (display dialog "Touch made the file, but it can't start renaming it: that needs the Accessibility permission." & return & return & ¬
		"In System Settings → Privacy & Security → Accessibility (called Device Control and Data Access in newer macOS), turn on Touch. If Touch is already in the list, remove it with − and click the toolbar button again." buttons {"Don't Ask Again", "Open Settings"} default button 2 with title "Touch" with icon caution)
	if answer is "Open Settings" then
		open location "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
	else
		do shell script "defaults write io.github.okjune.Touch NoRenameHint -bool true"
	end if
end askForAccessibility

-- Sets the app up (starts the icon helper) and shows how to add it to the Finder toolbar.
on firstRun(appPath, setup)
	activate
	set userApps to POSIX path of (path to home folder) & "Applications/"
	if appPath does not start with "/Applications/" and appPath does not start with userApps then
		display dialog "Move Touch to your Applications folder, then open it again." buttons {"OK"} default button 1 with title "Touch" with icon caution
		return
	end if
	try
		do shell script setup
	on error msg
		display dialog "Touch could not start its icon helper:" & return & return & msg buttons {"OK"} default button 1 with title "Touch" with icon caution
	end try
	tell application "Finder"
		reveal (POSIX file appPath as alias)
		activate
	end tell
	activate
	display dialog "Touch is ready." & return & return & ¬
		"Hold ⌘ (Command) and drag Touch from the Finder window into the toolbar at the top of the window." & return & return & ¬
		"Then click the button in any folder to make a new text file." buttons {"OK"} default button 1 with title "Touch"
end firstRun
