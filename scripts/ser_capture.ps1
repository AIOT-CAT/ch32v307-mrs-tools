# Serial capture + command injection helper (Windows PowerShell).
# - Everything received on the port is appended to ser.log
# - New bytes appended to cmd.txt are forwarded to the port
#   (incremental offset tracking: ALWAYS append with >>, never overwrite;
#    restart the script together with deleting cmd.txt to reset)
$portName = 'COM4'
$baud     = 115200
$log = "$PSScriptRoot\ser.log"
$cmd = "$PSScriptRoot\cmd.txt"

$port = New-Object System.IO.Ports.SerialPort($portName, $baud, 'None', 8, 'One')
$port.NewLine = "`r"
if (Test-Path $log) { Remove-Item $log }
if (Test-Path $cmd) { Remove-Item $cmd }
$port.Open()
$sw = [System.IO.StreamWriter]::new($log, $true)
$sw.AutoFlush = $true
$lastCmdLen = 0
while ($true) {
    try {
        $data = $port.ReadExisting()
        if ($data.Length -gt 0) { $sw.Write($data) }
        if (Test-Path $cmd) {
            $len = (Get-Item $cmd).Length
            if ($len -gt $lastCmdLen) {
                $fs = [System.IO.File]::Open($cmd, 'Open', 'Read', 'ReadWrite')
                $fs.Seek($lastCmdLen, 'Begin') | Out-Null
                $sr = New-Object System.IO.StreamReader($fs)
                $out = $sr.ReadToEnd()
                $sr.Close(); $fs.Close()
                if ($out.Length -gt 0) { $port.Write($out) }
                $lastCmdLen = $len
            }
        }
        Start-Sleep -Milliseconds 50
    } catch {
        Start-Sleep -Milliseconds 200
    }
}
