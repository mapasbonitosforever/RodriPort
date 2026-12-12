' RodriPort background helper, run by the scheduled task "LibreHardwareMonitor"
' at logon and every 2 minutes (with admin rights).
'   Argument 0: full path to LibreHardwareMonitor.exe
'   Argument 1: full path to top.ps1 (process list helper), optional
' Starts each one only if it is not already running.
If WScript.Arguments.Count < 1 Then WScript.Quit 1
Set sh = CreateObject("WScript.Shell")
Set wmi = GetObject("winmgmts:\\.\root\cimv2")

If wmi.ExecQuery("SELECT ProcessId FROM Win32_Process WHERE Name = 'LibreHardwareMonitor.exe'").Count = 0 Then
  sh.Run Chr(34) & WScript.Arguments(0) & Chr(34), 7, False
End If

If WScript.Arguments.Count >= 2 Then
  If wmi.ExecQuery("SELECT ProcessId FROM Win32_Process WHERE Name = 'powershell.exe' AND CommandLine LIKE '%RodriPort\\top.ps1%'").Count = 0 Then
    sh.Run "powershell.exe -NoProfile -NonInteractive -WindowStyle Hidden -ExecutionPolicy Bypass -File " & Chr(34) & WScript.Arguments(1) & Chr(34), 0, False
  End If
End If
