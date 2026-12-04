-- Touch: a Finder toolbar button that creates a new text file
-- (named after the Unix `touch` command, which creates empty files).
-- Creates an empty "untitled.txt" in the folder shown in the front Finder window
-- ("untitled 2.txt", "untitled 3.txt", ... if the name is taken),
-- selects it, and presses Return so you can type the new name right away.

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
delay 0.5
tell application "System Events"
	set frontmost of process "Finder" to true
	delay 0.3
	key code 36 -- Return
end tell
