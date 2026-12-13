# Estende la palette attuale senza modificare i primi 32 colori o le immagini del gioco.
param([string]$ProjectRoot = (Resolve-Path "$PSScriptRoot\..\..\..").Path)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$destination = Join-Path $ProjectRoot 'godot\assets\palette'
$base = Get-Content (Join-Path $destination '1899-32.json') -Raw | ConvertFrom-Json
$baseColors = @(Get-Content (Join-Path $destination '1899-32.hex') | Where-Object { $_.Trim() } | ForEach-Object { $_.Trim().ToUpperInvariant() })
if ($baseColors.Count -ne 32 -or ($base.colors -join ',') -cne ($baseColors -join ',')) { throw 'I formati della palette base non concordano sui 32 colori.' }

# Le tinte distintive sono campionate dagli asset; le altre completano le rampe di materiali e luci.
$additionalGroups = [ordered]@{
    'Neutri e metalli' = @('#444444','#6C6D68','#929292','#BEBEBE')
    'Legno e terre' = @('#39241F','#594335','#865C3D','#BB9068')
    'Incarnati e luci calde' = @('#C5965E','#D5C39F','#EEE1C3','#F28281')
    'Rossi e rame' = @('#C82C2D','#AB523C','#DE7849','#FAAA78')
    'Oro e giallo' = @('#66500A','#A7890A','#D0AA0D','#FFD110')
    'Verdi intermedi' = @('#305142','#3D4930','#708A62','#8D9B6A')
    'Turchesi medi' = @('#37676C','#407176','#5E898F','#71AEA6')
    'Blu, ombre e luci fredde' = @('#24494D','#475556','#6F8792','#B8D1CA')
}
$additional = @($additionalGroups.Values | ForEach-Object { $_ })
$colors = @($baseColors) + @($additional)
if ($colors.Count -ne 64 -or @($colors | Select-Object -Unique).Count -ne 64) { throw 'La palette deve contenere esattamente 64 colori distinti.' }
for ($i=0; $i -lt 32; $i++) { if ($colors[$i] -cne $baseColors[$i]) { throw "Colore base alterato all'indice $i." } }

# Mantiene i gruppi precedenti nei metadati e distingue le aggiunte.
$groups = [ordered]@{}
foreach ($property in $base.groups.PSObject.Properties) { $groups[$property.Name] = @($property.Value) }
foreach ($entry in $additionalGroups.GetEnumerator()) { $groups['Nuovi - '+$entry.Key] = $entry.Value }
$metadata = [ordered]@{
    name = '1899 - 64 colori'
    base_palette = '1899-32'
    preserved_prefix_length = 32
    colors = $colors
    groups = $groups
    added_colors = $additional
    sampled_accents = [ordered]@{
        'ep01_cabin/oblo.png' = @('#37676C','#407176','#5E898F','#71AEA6')
        'ui/cursors/cursor_magnifier_x2.png' = @('#A7890A','#FFD110')
        'ui/coin.png' = @('#AB523C','#DE7849','#FAAA78')
    }
}
# Conferma che gli accenti dichiarati come campionati esistano davvero nelle immagini correnti.
foreach($entry in $metadata.sampled_accents.GetEnumerator()) {
    $asset=[Drawing.Bitmap]::new((Join-Path $ProjectRoot ('godot/assets/graphics/'+$entry.Key)))
    $visibleColors=@{}
    for($y=0;$y -lt $asset.Height;$y++) { for($x=0;$x -lt $asset.Width;$x++) {
        $c=$asset.GetPixel($x,$y)
        if($c.A -gt 0) { $visibleColors[('#{0:X2}{1:X2}{2:X2}' -f $c.R,$c.G,$c.B)]=$true }
    } }
    $asset.Dispose()
    foreach($hex in $entry.Value) {
        if(-not $visibleColors.ContainsKey($hex) -or $colors -cnotcontains $hex) { throw "Campione non verificato: $hex in $($entry.Key)." }
    }
}
$metadata | ConvertTo-Json -Depth 6 | Set-Content (Join-Path $destination '1899-64.json') -Encoding utf8
$colors | Set-Content (Join-Path $destination '1899-64.hex') -Encoding ascii
$gpl = @('GIMP Palette','Name: 1899 - 64 colori','Columns: 8','# Primi 32 colori invariati; 32 nuove sfumature')
foreach ($hex in $colors) {
    $c=[Drawing.ColorTranslator]::FromHtml($hex)
    $gpl += ('{0,3} {1,3} {2,3} {3}' -f $c.R,$c.G,$c.B,$hex)
}
$gpl | Set-Content (Join-Path $destination '1899-64.gpl') -Encoding ascii

# Il PNG importabile contiene solo campioni pieni: 8 colonne, prime 4 righe originali.
$bitmap = [Drawing.Bitmap]::new(512,512)
$graphics = [Drawing.Graphics]::FromImage($bitmap)
for ($i=0; $i -lt $colors.Count; $i++) {
    $brush=[Drawing.SolidBrush]::new([Drawing.ColorTranslator]::FromHtml($colors[$i]))
    $graphics.FillRectangle($brush, ($i%8)*64, [Math]::Floor($i/8)*64, 64, 64)
    $brush.Dispose()
}
$bitmap.Save((Join-Path $destination '1899-64.png'),[Drawing.Imaging.ImageFormat]::Png)
$graphics.Dispose(); $bitmap.Dispose()

# Anteprima con codici: base nella parte superiore, aggiunte raggruppate sotto.
$preview=[Drawing.Bitmap]::new(960,1160)
$pg=[Drawing.Graphics]::FromImage($preview)
$pg.Clear([Drawing.ColorTranslator]::FromHtml('#202020'))
$font=[Drawing.Font]::new('Consolas',11)
$titleFont=[Drawing.Font]::new('Segoe UI',18,[Drawing.FontStyle]::Bold)
$pg.DrawString('1899 / 64 colori', $titleFont, [Drawing.Brushes]::White, 24, 14)
$pg.DrawString('32 originali invariati', $font, [Drawing.Brushes]::White, 24, 52)
$row=0
foreach ($property in $base.groups.PSObject.Properties) {
    $top=82+$row*120
    $pg.DrawString($property.Name,$font,[Drawing.Brushes]::White,24,$top)
    for($column=0;$column -lt 8;$column++) {
        $hex=$property.Value[$column]
        $brush=[Drawing.SolidBrush]::new([Drawing.ColorTranslator]::FromHtml($hex))
        $pg.FillRectangle($brush,24+$column*114,$top+25,106,58)
        $pg.DrawString($hex,$font,[Drawing.Brushes]::White,24+$column*114,$top+87)
        $brush.Dispose()
    }
    $row++
}
$pg.DrawString('32 nuove sfumature', $titleFont, [Drawing.Brushes]::White, 24, 570)
$index=0
foreach($entry in $additionalGroups.GetEnumerator()) {
    $left=24+($index%2)*456
    $top=618+[Math]::Floor($index/2)*130
    $pg.DrawString($entry.Key,$font,[Drawing.Brushes]::White,$left,$top)
    for($column=0;$column -lt 4;$column++) {
        $hex=$entry.Value[$column]
        $brush=[Drawing.SolidBrush]::new([Drawing.ColorTranslator]::FromHtml($hex))
        $pg.FillRectangle($brush,$left+$column*114,$top+25,106,58)
        $pg.DrawString($hex,$font,[Drawing.Brushes]::White,$left+$column*114,$top+87)
        $brush.Dispose()
    }
    $index++
}
$preview.Save((Join-Path $destination '1899-64-preview.png'),[Drawing.Imaging.ImageFormat]::Png)
$pg.Dispose(); $preview.Dispose(); $font.Dispose(); $titleFont.Dispose()

# Rilegge i file esportati per accertare unicita, integrita della base e accordo tra formati.
$checkHex=@(Get-Content (Join-Path $destination '1899-64.hex'))
$checkJson=Get-Content (Join-Path $destination '1899-64.json') -Raw | ConvertFrom-Json
if(($checkHex -join ',') -cne ($checkJson.colors -join ',')) { throw 'HEX e JSON non concordano.' }
$checkGpl=@(Get-Content (Join-Path $destination '1899-64.gpl') | Where-Object { $_ -match '^\s*\d+\s+\d+\s+\d+' } | ForEach-Object {
    $parts=$_.Trim() -split '\s+'
    '#{0:X2}{1:X2}{2:X2}' -f [int]$parts[0],[int]$parts[1],[int]$parts[2]
})
if(($checkHex -join ',') -cne ($checkGpl -join ',')) { throw 'GPL e HEX non concordano.' }
$checkImage=[Drawing.Bitmap]::new((Join-Path $destination '1899-64.png'))
$pngColors=@{}
for($y=0;$y -lt $checkImage.Height;$y++) { for($x=0;$x -lt $checkImage.Width;$x++) {
    $c=$checkImage.GetPixel($x,$y)
    $pngColors[('#{0:X2}{1:X2}{2:X2}' -f $c.R,$c.G,$c.B)]=$true
} }
for($i=0;$i -lt 64;$i++) {
    $c=$checkImage.GetPixel(($i%8)*64+32,([int][Math]::Floor($i/8))*64+32)
    if(('#{0:X2}{1:X2}{2:X2}' -f $c.R,$c.G,$c.B) -cne $colors[$i]) { throw "Campione PNG errato all'indice $i." }
}
$checkImage.Dispose()
if($pngColors.Count -ne 64) { throw 'Numero di colori PNG errato.' }
Write-Output 'Verificati: 64 colori distinti; primi 32 invariati e nello stesso ordine; HEX, GPL, JSON e PNG concordano.'
