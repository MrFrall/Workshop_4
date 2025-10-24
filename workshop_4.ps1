# Sätt $now till basdatum för filstrukturen (2024-10-14)
# Detta behövs eftersom filernas timestamps är satta relativt detta datum

$now = Get-Date "2024-10-14"

# Använd sedan $now istället för (Get-Date) i dina beräkningar
# Exempel för "senaste 7 dagarna":

$weekAgo = $now.AddDays(-7)

################################################################

#Rapport start

$report = ""
$report += "Configuration Audit & Log Analysis`n"
# 1: Lista alla konfigurationsfiler: Använd Get-ChildItem för att hitta alla .conf, .rules och .log filer. Visa filnamn, storlek och senast ändrad.

$report += "------------------------------------------------------------`n"
$report += "Alla konfigurationsfiler: `n"

$report += (Get-ChildItem "network_configs" -Recurse -Include *.conf, *.rules, *.log | Select-Object Name, Length, LastWriteTime | Out-String)

# 2: Hitta nyligen ändrade filer: Lista alla filer som ändrats de senaste 7 dagarna (använd $weekAgo från ovan), sorterade efter ändringstid.

$report += "------------------------------------------------------------`n"
$report += "Ändrade filer de senaste 7 dagarna:`n"

$report += (Get-ChildItem "network_configs" -Recurse -Include *.conf, *.rules, *.log, *.bak | Where-Object { $_.LastWriteTime -gt $weekAgo } | Sort-Object LastWriteTime -Descending | Select-Object Name, LastWriteTime | Out-String)

# 3: Gruppera filer efter typ: Räkna antal filer per filextension och visa total storlek för varje typ.

$report += "------------------------------------------------------------`n"
$report += "Fil statistik: `n`n"

$filTyp = Get-ChildItem -Path "network_configs" -Recurse -File |
Group-Object -Property Extension

$totalFiler = ($filTyp | Measure-Object Count -Sum).Sum
$konfigFiler = ($filTyp | Where-Object Name -in ".conf", ".rules" | Measure-Object Count -Sum).Sum
$loggFiler = ($filTyp | Where-Object Name -eq ".log" | Measure-Object Count -Sum).Sum
$backupFiler = (Get-ChildItem "network_configs\backups" -Recurse -File).Count

$report += "Total mängd Filer: $totalFiler`n"
$report += "Konfig Filer: $konfigFiler`n"
$report += "Logg Filer: $loggFiler`n"
$report += "Backup Filer: $backupFiler`n"

# 4: Identifiera stora loggfiler: Hitta de 5 största loggfilerna och visa deras storlek i MB.
# När vi kikade så såg vi att det inte var någon fil som var stor nog för MB, så vi ändrade outputen till KB. Om man vill ändra detta byter man bara till { $_.Length / 1MB } }

$report += "`n------------------------------------------------------------`n"
$report += "5 största loggfilerna:`n`n"

$loggFiler = Get-ChildItem -Path "network_configs" -Recurse -File -Filter "*.log"
$loggFiler = $loggFiler | Sort-Object Length -Descending
$topp5 = $loggFiler | Select-Object -First 5

foreach ($fil in $topp5) {
    $storlekKB = [math]::Round($fil.Length / 1KB, 2)
    $report += "$($fil.Name) - $storlekKB KB`n"
}

# 5: Sök efter IP-adresser: Använd Select-String för att hitta alla IP-adresser i .conf-filerna. Skapa en lista med unika IP-adresser.

$report += "`n------------------------------------------------------------`n"
$report += "Unika IP-adresser:`n`n"

$files = Get-ChildItem "network_configs" -Recurse -Filter *.conf
$allIPs = @()

foreach ($file in $files) {
    $ipList = Select-String -Path $file.FullName -Pattern "\d{1,3}(\.\d{1,3}){3}"
    foreach ($ip in $ipList) {
        $allIPs += $ip.Matches.Value
    }
}

$unikaIPs = $allIPs | Sort-Object -Unique
foreach ($ip in $unikaIPs) {
    $report += $ip + "`n"
}

# 6: Hitta säkerhetsproblem i loggar: Sök efter “ERROR”, “FAILED” och “DENIED” i alla loggfiler. Räkna antal förekomster per fil.

$report += "`n"
$report += "------------------------------------------------------------`n"
$report += "Säkerhetsproblem i loggar:`n`n"


$logFiles = Get-ChildItem "network_configs" -Recurse -File -Filter *.log

$report += "ERROR:`n"
foreach ($file in $logFiles) {
    $count = (Select-String -Path $file.FullName -Pattern "ERROR").Count
    if ($count -gt 0) { $report += "- $($file.Name): $count`n" }
}

$report += "`nFAILED:`n"
foreach ($file in $logFiles) {
    $count = (Select-String -Path $file.FullName -Pattern "FAILED").Count
    if ($count -gt 0) { $report += "- $($file.Name): $count`n" }
}

$report += "`nDENIED:`n"
foreach ($file in $logFiles) {
    $count = (Select-String -Path $file.FullName -Pattern "DENIED").Count
    if ($count -gt 0) { $report += "- $($file.Name): $count`n" }
}

# 7: Exportera fil-inventering: Skapa CSV-fil config_inventory.csv med alla konfigurationsfiler (namn, fullständig sökväg inuti network_configs-mappen, storlek, senast ändrad).
# Här visste jag inte om det bara var .conf filer du önskade eller .conf, .rules och .log filer så jag tog med alla. Vill man inte ha det så tar man bara bort *.rules, *.log i variabeln nedanför

$inventory = Get-ChildItem "network_configs" -Recurse -Include *.conf, *.rules, *.log | 
Select-Object Name, FullName, @{Name = "StorlekKB"; Expression = { [math]::Round($_.Length / 1KB, 2) } }, LastWriteTime

$inventory | Export-Csv -Path "config_inventory.csv" -Encoding UTF8

# Rapport
$report | Out-File -FilePath "workshop_4.txt"