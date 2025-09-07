# TODO: 
#		- Mirar la excepción que salta con la prueba que estamos haciendo con la universidad
#       - Añadir solo stats 
# 		- Comprobar que existen los dos directorios
#       - Revisar funcionamiento
# 		- Mirar lo de usar otra forma para caluclar el hash que comentaba el Vietnamita
# 		- Separar utilidades del script, para mejor comprensión
#       - Revisar un poco la legibilidad del código
# 		- TODO Crear una carpeta con el proyecto
[CmdletBinding()]
param(
	[Parameter(Mandatory)]
    [string]$OriginPath,
	[Parameter(Mandatory)]
    [string]$ClonePath
)

process {
	$SectionColor = 'Yellow'
	$RegPath = "HKLM:\SYSTEM\CurrentControlSet\Control\FileSystem"
	$LongPathsRegisterValue = (Get-ItemProperty $RegPath).LongPathsEnabled
	$NumberOfDiscrepancies = 0
	$InformationPreference = 'Continue'
	
	function Write-RemainderSection {
    param(
        $Directory
    )
        Write-Host "`nREMAINDER SECTION" -ForegroundColor $SectionColor
        Write-Host "Remainder files from $($Directory) directory" -ForegroundColor $SectionColor -BackgroundColor Black
	}


	function Write-DirContents {
		param(
			$OriginalCount,
			$CloneCount
		)
		Write-Host "`nDIRECTORY CONTENTS SECTION" -ForegroundColor $SectionColor
		Write-Host "  Origin directory number of files: $OriginalCount" -ForegroundColor Green
		Write-Host "  Clon directory number of files:   $CloneCount" -ForegroundColor Green
		if (($OriginalCount - $CloneCount) -eq 0) {
			Write-Host "The two directories have the same number of files." -ForegroundColor Green
		} else {
			Write-Host "The two directories don't have the same number of files." -ForegroundColor Red
		}
	}


	function Write-File {
		param(
			$File,
			$Hash
		)
		Write-Verbose "|                               Hash                               | File route "
		Write-Verbose "| $($Hash.Hash) | $($File.FullName)`n"
	}


	function Write-Comparison {
		param (
			$OriginFile,
			$OriginFileHash,
			$CloneFile,
			$CloneFileHash

		)
		Write-Verbose "|                               Hash                               | File route "
		Write-Verbose "| $($OriginFileHash.Hash) | $($OriginFile.FullName) (ORIGIN directory file)"
		Write-Verbose "| $($CloneFileHash.Hash) | $($CloneFile.FullName) (CLON directory file)"
	}


	function Write-Percentage {
		param(
			$CurrentIndex,
			$MaxIndex
		)
		Write-Host "Processed $([math]::Truncate($(($CurrentIndex+1)*100/$MaxIndex)))% of files" -ForegroundColor Green
	}
	
	
	if ($LongPathsRegisterValue -ne 1) {
		Write-Error -Message "The utily needs the LongPathsEnabled register value to be at 1, allowing the filesystem to manage longer routes" -Category NotEnabled
		exit 1
	}

	# We need to use force to secure that we are getting all files.
	# Otherwise some files will not be listed and this can lead to some mislead
	$OriginalItems = Get-ChildItem -Path $OriginPath -Recurse -File -Force |  Sort-Object { $_.FullName.Replace($OriginPath, '') }
	$CloneItems = Get-ChildItem -Path $ClonePath -Recurse -File -Force | Sort-Object { $_.FullName.Replace($ClonePath, '') }
	$OriginalCount = $OriginalItems.Count
	$CloneCount = $CloneItems.Count
	Write-DirContents $OriginalCount $CloneCount
	$LessNumberOfElements = [Math]::Min($OriginalCount, $CloneCount)
	$MaxNumberOfElements = [Math]::Max($OriginalCount, $CloneCount)
	$PreviousPercentage = 0
	$i = 0
	Write-Host "`nCOMPARISON SECTION" -ForegroundColor $SectionColor
	Write-Host "Processing sorted files for each directory..." -ForegroundColor $SectionColor -BackgroundColor Black
	for ($i; $i -lt $LessNumberOfElements; $i++) {
		$originalItemHash = Get-FileHash $OriginalItems[$i].FullName
		$cloneItemHash = Get-FileHash $CloneItems[$i].FullName
		if ($originalItemHash.Hash -ne $cloneItemHash.Hash) {
			$NumberOfDiscrepancies++
			Write-Verbose "Discrepancy $($NumberOfDiscrepancies)" # TODO Make a function
			Write-Comparison $OriginalItems[$i] $originalItemHash $CloneItems[$i] $cloneItemHash
		}
		$Percentage = [math]::Truncate((($i + 1) * 100) / $MaxNumberOfElements)
		if ((($Percentage % 2) -eq 0) -and ($Percentage -ne $PreviousPercentage) ) {
			$PreviousPercentage = $Percentage
			Write-Percentage $i $MaxNumberOfElements
		}
	}

	if ($NumberOfDiscrepancies -eq 0) {
		Write-Host "No discrepancies were found" -ForegroundColor Green
	}

	if ($OriginalCount -gt $CloneCount) {
		Write-RemainderSection "Origin"
		for ($i; $i -lt $OriginalCount; $i++) {
			$NumberOfDiscrepancies++
			Write-Verbose "Discrepancy $($NumberOfDiscrepancies)"
			$originalItemHash = Get-FileHash $OriginalItems[$i].FullName
			Write-File $OriginalItems[$i] $originalItemHash
			$Percentage = [math]::Truncate((($i + 1) * 100) / $MaxNumberOfElements)
			if ((($Percentage % 2) -eq 0) -and ($Percentage -ne $PreviousPercentage) ) {
				$PreviousPercentage = $Percentage
				Write-Percentage $i $MaxNumberOfElements
			}  
		}
	} 

	if ($CloneCount -gt $OriginalCount) {
		Write-RemainderSection "Clon"
		for ($i; $i -lt $CloneCount; $i++) {
			$NumberOfDiscrepancies++
			Write-Verbose "Discrepancy $($NumberOfDiscrepancies)"
			$cloneItemHash = Get-FileHash $CloneItems[$i].FullName
			Write-File $CloneItems[$i] $cloneItemHash
			if ((($Percentage % 2) -eq 0) -and ($Percentage -ne $PreviousPercentage) ) {
				$PreviousPercentage = $Percentage
				Write-Percentage $i $MaxNumberOfElements
			}
		}
	}
	
	Write-Host "`nDIAGNOSIS SECTION" -ForegroundColor $SectionColor
	if ($NumberOfDiscrepancies -eq 0) {
		Write-Host "BOTH DIRECTORIES ARE IDENTICAL." -ForegroundColor Green
	} else {
		Write-Host ("THE DIRECTORIES ARE NOT EQUAL. THERE ARE $NumberOfDiscrepancies DISCREPANCIES.`nCHECK THE CONTENTS SECTION " + 
					"TO SEE IF THERE WERE DIFFERENT AMOUNT OF FILES OR LOOK FOR ANY HASH OR " +
					"NAME DISCREPANCY IN THE FILE COMPARISON SECTION") -ForegroundColor Red
	}
	exit 0
}
