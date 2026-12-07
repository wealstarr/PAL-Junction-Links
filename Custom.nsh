${SegmentFile}

!define StrRep "!insertmacro StrRep"
!macro StrRep output string old new
	Push `${string}`
	Push `${old}`
	Push `${new}`
	Call StrRep
	Pop ${output}
!macroend

Function StrRep
	Exch $R2 ;new
	Exch 1
	Exch $R1 ;old
	Exch 2
	Exch $R0 ;string
	Push $R3
	Push $R4
	Push $R5
	Push $R6
	Push $R7
	Push $R8
	Push $R9

	StrCpy $R3 0
	StrLen $R4 $R1
	StrLen $R6 $R0
	StrLen $R9 $R2
	loop:
		StrCpy $R5 $R0 $R4 $R3
		StrCmp $R5 $R1 found
		StrCmp $R3 $R6 done
		IntOp $R3 $R3 + 1
		Goto loop
	found:
		StrCpy $R5 $R0 $R3
		IntOp $R8 $R3 + $R4
		StrCpy $R7 $R0 "" $R8
		StrCpy $R0 $R5$R2$R7
		StrLen $R6 $R0
		IntOp $R3 $R3 + $R9
		Goto loop
	done:

	Pop $R9
	Pop $R8
	Pop $R7
	Pop $R6
	Pop $R5
	Pop $R4
	Pop $R3
	Push $R0
	Push $R1
	Pop $R0
	Pop $R1
	Pop $R0
	Pop $R2
	Exch $R1
FunctionEnd

Function ExpandRedirectPath
	Exch $0
	Push $1
	${StrRep} $0 $0 "%PAL:AppDir%" "$EXEDIR\App"
	${StrRep} $0 $0 "%PAL:DataDir%" "$EXEDIR\Data"
	${StrRep} $0 $0 "%UserProfile%" "$PROFILE"
	SetShellVarContext all
	${StrRep} $0 $0 "%AllUsersProfile%" "$APPDATA"
	${StrRep} $0 $0 "%ProgramData%" "$APPDATA"
	SetShellVarContext current
	${StrRep} $0 $0 "%LocalAppData%" "$LOCALAPPDATA"
	${StrRep} $0 $0 "%AppData%" "$APPDATA"
	${StrRep} $0 $0 "%Documents%" "$DOCUMENTS"
	StrCpy $1 "$WINDIR" 2
	${StrRep} $0 $0 "%SystemDrive%" "$1"
	${StrRep} $0 $0 "%AppDataLocalLow%" "$PROFILE\AppData\LocalLow"
	Pop $1
	Exch $0
FunctionEnd

Function CreateJunctions
	Var /GLOBAL jIniPath
	Var /GLOBAL jCount
	Var /GLOBAL jPath
	Var /GLOBAL jTarget
	Var /GLOBAL jParent

	StrCpy $jIniPath "$EXEPATH"
	${WordFind} "$jIniPath" "\" "-1" $jIniPath
	StrCpy $jIniPath "$jIniPath" -4
	StrCpy $jIniPath "$EXEDIR\App\AppInfo\Launcher\$jIniPath.ini"
	StrCpy $jCount 1

	link_loop:
		ReadINIStr $jPath $jIniPath "JunctionRedirect$jCount" "Path"
		${If} $jPath == ""
			Goto link_done
		${EndIf}

		ReadINIStr $jTarget $jIniPath "JunctionRedirect$jCount" "Target"
		${If} $jTarget == ""
			MessageBox MB_OK|MB_ICONSTOP "JunctionRedirect$jCount Target is empty."
			Abort
		${EndIf}

		StrCpy $jTarget "$EXEDIR\Data\$jTarget"
		Push $jPath
		Call ExpandRedirectPath
		Pop $jPath

		${WordFind} "$jPath" "\" "-2{*" $jParent
		CreateDirectory "$jParent"
		CreateDirectory "$jTarget"

		IfFileExists "$jPath\*.*" 0 create_junc
			Rename "$jPath" "$jPath PAF Backup"

		create_junc:
		nsExec::Exec '"$SYSDIR\cmd.exe" /c "mklink /J "$jPath" "$jTarget""'
		Pop $0
		${If} $0 != 0
			MessageBox MB_OK|MB_ICONSTOP "Failed to create directory junction at $jPath. Ensure the drive is NTFS."
			Call RemoveJunctions
			Quit
		${EndIf}

		IntOp $jCount $jCount + 1
		Goto link_loop

	link_done:
FunctionEnd

Function RemoveJunctions
	Var /GLOBAL rRoot
	StrCpy $jCount 1

	unlink_loop:
		ReadINIStr $jPath $jIniPath "JunctionRedirect$jCount" "Path"
		${If} $jPath == ""
			Goto unlink_done
		${EndIf}

		Push $jPath
		Call ExpandRedirectPath
		Pop $jPath

		System::Call "kernel32::RemoveDirectoryW(w `$jPath`) i.r0"

		${WordFind} "$jPath" "\" "-2{*" $jParent
		removeparent_loop:
			System::Call "kernel32::RemoveDirectoryW(w `$jParent`) i.r0"
			${If} $r0 == 0
				Goto restore_backup
			${EndIf}
			${WordFind} "$jParent" "\" "-2{*" $jParent
			${WordFind} "$jParent" "\" "+1" $rRoot
			${If} $jParent == $rRoot
				Goto restore_backup
			${EndIf}
			Goto removeparent_loop

		restore_backup:
		IfFileExists "$jPath PAF Backup\*.*" 0 next_unlink
			Rename "$jPath PAF Backup" "$jPath"

		next_unlink:
		IntOp $jCount $jCount + 1
		Goto unlink_loop

	unlink_done:
FunctionEnd

${SegmentPreExec}
	Call CreateJunctions
!macroend

${SegmentPost}
	Call RemoveJunctions
!macroend