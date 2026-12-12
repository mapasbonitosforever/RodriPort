' Opens RodriPort: starts Rainmeter if needed, then makes sure the RodriPort skin is loaded.
'   Argument 0: full path to Rainmeter.exe
If WScript.Arguments.Count < 1 Then WScript.Quit 1
rm = WScript.Arguments(0)
Set sh = CreateObject("WScript.Shell")
Set wmi = GetObject("winmgmts:\\.\root\cimv2")
If wmi.ExecQuery("SELECT ProcessId FROM Win32_Process WHERE Name = 'Rainmeter.exe'").Count = 0 Then
  sh.Run Chr(34) & rm & Chr(34), 1, False
  WScript.Sleep 5000
End If
sh.Run Chr(34) & rm & Chr(34) & " !ActivateConfig ""RodriPort"" ""RodriPort.ini""", 1, False
