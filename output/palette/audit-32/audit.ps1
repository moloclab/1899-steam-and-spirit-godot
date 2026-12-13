# Analisi in sola lettura delle texture raggiungibili dal progetto Godot.
$ErrorActionPreference = 'Stop'
$projectRoot = (Resolve-Path "$PSScriptRoot\..\..\..\godot").Path
Add-Type -AssemblyName System.Drawing
Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @'
using System;
using System.Drawing;
using System.Collections.Generic;
using System.Linq;

public class ColorSample {
    public string Hex, Nearest;
    public double Percent, Delta;
}
public class PaletteResult {
    public string Path;
    public int Width, Height, UniqueColors;
    public double VisibleWeight, ExactPercent, ClosePercent, Over15Percent, Over20Percent, Over25Percent, MeanDelta, MaxDelta;
    public ColorSample[] DistantColors;
}
public static class PaletteAudit {
    // Conversione sRGB D65 in CIELAB; confronto percettivo CIEDE2000.
    static double Linear(double v) { v/=255; return v<=.04045?v/12.92:Math.Pow((v+.055)/1.055,2.4); }
    static double F(double v) { return v>216.0/24389?Math.Pow(v,1.0/3):(24389.0/27*v+16)/116; }
    static double[] Lab(Color c) {
        double r=Linear(c.R),g=Linear(c.G),b=Linear(c.B);
        double x=F((.4124564*r+.3575761*g+.1804375*b)/.95047);
        double y=F(.2126729*r+.7151522*g+.0721750*b);
        double z=F((.0193339*r+.1191920*g+.9503041*b)/1.08883);
        return new[]{116*y-16,500*(x-y),200*(y-z)};
    }
    static double Pow2(double x) { return x*x; }
    static double Rad(double x) { return x*Math.PI/180; }
    static double Hue(double b,double a) { double h=Math.Atan2(b,a)*180/Math.PI; return h<0?h+360:h; }
    public static double DE(double[] p,double[] q) {
        double c1=Math.Sqrt(Pow2(p[1])+Pow2(p[2])),c2=Math.Sqrt(Pow2(q[1])+Pow2(q[2]));
        double cb=(c1+c2)/2, g=.5*(1-Math.Sqrt(Math.Pow(cb,7)/(Math.Pow(cb,7)+Math.Pow(25,7))));
        double a1=(1+g)*p[1],a2=(1+g)*q[1];
        c1=Math.Sqrt(a1*a1+p[2]*p[2]); c2=Math.Sqrt(a2*a2+q[2]*q[2]);
        double h1=Hue(p[2],a1),h2=Hue(q[2],a2);
        double dl=q[0]-p[0],dc=c2-c1,dh=h2-h1;
        if(c1*c2==0) dh=0; else if(dh>180) dh-=360; else if(dh< -180) dh+=360;
        double dH=2*Math.Sqrt(c1*c2)*Math.Sin(Rad(dh/2));
        double lb=(p[0]+q[0])/2; cb=(c1+c2)/2;
        double hb=h1+h2;
        if(c1*c2!=0) { if(Math.Abs(h1-h2)<=180) hb/=2; else if(hb<360) hb=(hb+360)/2; else hb=(hb-360)/2; }
        double t=1-.17*Math.Cos(Rad(hb-30))+.24*Math.Cos(Rad(2*hb))+.32*Math.Cos(Rad(3*hb+6))-.20*Math.Cos(Rad(4*hb-63));
        double sl=1+.015*Pow2(lb-50)/Math.Sqrt(20+Pow2(lb-50)),sc=1+.045*cb,sh=1+.015*cb*t;
        double rt=-2*Math.Sqrt(Math.Pow(cb,7)/(Math.Pow(cb,7)+Math.Pow(25,7)))*Math.Sin(Rad(60*Math.Exp(-Pow2((hb-275)/25))));
        double l=dl/sl,c=dc/sc,h=dH/sh;
        return Math.Sqrt(l*l+c*c+h*h+rt*c*h);
    }
    // Il test numerico usa una coppia di riferimento CIEDE2000, attesa 2.0425.
    public static double SelfCheck() { return DE(new[]{50.0,2.6772,-79.7751},new[]{50.0,0.0,-82.7485}); }
    public static PaletteResult Scan(string path,string relative,string[] palette) {
        var rgb = palette.Select(ColorTranslator.FromHtml).ToArray();
        var labs=rgb.Select(Lab).ToArray();
        var exact=new HashSet<int>(rgb.Select(c=>c.ToArgb()&0xffffff));
        var hist=new Dictionary<int,double>();
        var result=new PaletteResult {Path=relative};
        using(var bm=new Bitmap(path)) {
            result.Width=bm.Width; result.Height=bm.Height;
            // Trasparenti esclusi; i semitrasparenti contano in proporzione all'alpha.
            for(int y=0;y<bm.Height;y++) for(int x=0;x<bm.Width;x++) {
                Color c=bm.GetPixel(x,y); if(c.A==0) continue;
                int key=c.ToArgb()&0xffffff; double n;
                hist.TryGetValue(key,out n); hist[key]=n+c.A/255.0;
            }
        }
        result.UniqueColors=hist.Count;
        result.VisibleWeight=hist.Values.Sum();
        var distant=new List<ColorSample>();
        foreach(var kv in hist) {
            var lab=Lab(Color.FromArgb(unchecked((int)0xff000000)|kv.Key));
            double best=double.MaxValue; int nearest=0;
            for(int i=0;i<labs.Length;i++) { double d=DE(lab,labs[i]); if(d<best) { best=d; nearest=i; } }
            double pc=kv.Value/result.VisibleWeight*100;
            if(exact.Contains(kv.Key)) result.ExactPercent+=pc;
            if(best<=10) result.ClosePercent+=pc;
            if(best>15) result.Over15Percent+=pc;
            if(best>20) result.Over20Percent+=pc;
            if(best>25) result.Over25Percent+=pc;
            result.MeanDelta+=pc*best/100;
            result.MaxDelta=Math.Max(result.MaxDelta,best);
            if(best>15) distant.Add(new ColorSample {Hex="#"+kv.Key.ToString("X6"),Nearest=palette[nearest],Percent=pc,Delta=best});
        }
        result.DistantColors=distant.OrderByDescending(c=>c.Percent).Take(12).ToArray();
        return result;
    }
}
'@
if ([Math]::Abs([PaletteAudit]::SelfCheck()-2.0425) -gt .0001) { throw 'Confronto CIEDE2000 non valido.' }
$palette = Get-Content "$PSScriptRoot\..\1899-32-from-reference\1899-32.hex"

# Segue dipendenze letterali da project.godot, scene e script; espande il menu dinamico noto.
$pending = [Collections.Generic.Queue[string]]::new()
$pending.Enqueue('project.godot')
$visited = @{}
$references = @{}
while ($pending.Count -gt 0) {
    $relative = $pending.Dequeue()
    if ($visited.ContainsKey($relative)) { continue }
    $visited[$relative]=$true
    $path=Join-Path $projectRoot $relative
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { throw "Dipendenza mancante: $relative" }
    $text=Get-Content -LiteralPath $path -Raw
    $paths=@([regex]::Matches($text,'res://[^"\s]+') | ForEach-Object {$_.Value.Substring(6)})
    if ($relative -eq 'scripts/action_menu.gd') {
        $paths += @('hand','mouth','exit','combine') | ForEach-Object {"assets/graphics/ui/panel_$_.png"}
    }
    foreach ($target in $paths) {
        if ($target.Contains('%')) { continue }
        if ($target -match '^assets/graphics/.+\.(png|jpg|jpeg|webp)$') {
            if (-not $references.ContainsKey($target)) { $references[$target]=[Collections.Generic.List[string]]::new() }
            if (-not $references[$target].Contains($relative)) { $references[$target].Add($relative) }
        } elseif ($target -match '\.(gd|tscn|tres|godot)$') { $pending.Enqueue($target) }
    }
}
$results=@(foreach($relative in ($references.Keys | Sort-Object)) {
    [PaletteAudit]::Scan((Join-Path $projectRoot $relative),$relative,$palette)
})
$excluded=@(Get-ChildItem "$projectRoot\assets\graphics" -Recurse -File | Where-Object {$_.Extension -in '.png','.jpg','.jpeg','.webp'} | ForEach-Object {
    $_.FullName.Substring($projectRoot.Length+1).Replace('\','/')
} | Where-Object {-not $references.ContainsKey($_)})

# Salva misure e tracciabilita senza modificare alcuna risorsa del gioco.
$results | ConvertTo-Json -Depth 6 | Set-Content "$PSScriptRoot\metrics.json" -Encoding utf8
$references | ConvertTo-Json -Depth 4 | Set-Content "$PSScriptRoot\references.json" -Encoding utf8
$excluded | Set-Content "$PSScriptRoot\excluded.txt" -Encoding utf8
$results | Select-Object Path,Width,Height,UniqueColors,ExactPercent,ClosePercent,Over15Percent,Over20Percent,Over25Percent,MeanDelta,MaxDelta | Export-Csv "$PSScriptRoot\metrics.csv" -NoTypeInformation -Encoding utf8

# Tavole di controllo: sfondo neutro, miniature intere e campioni piu distanti con presenza significativa.
$font=[Drawing.Font]::new('Consolas',9)
for($page=0; $page -lt [Math]::Ceiling($results.Count/16.0); $page++) {
    $batch=@($results | Select-Object -Skip ($page*16) -First 16)
    $sheet=[Drawing.Bitmap]::new(1200,([int][Math]::Ceiling($batch.Count/4.0))*250)
    $g=[Drawing.Graphics]::FromImage($sheet)
    $g.Clear([Drawing.ColorTranslator]::FromHtml('#555555'))
    $g.InterpolationMode=[Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
    for($i=0;$i -lt $batch.Count;$i++) {
        $r=$batch[$i]; $left=($i%4)*300; $top=[Math]::Floor($i/4)*250
        $label=$r.Path.Replace('assets/graphics/','')
        $g.DrawString($label,$font,[Drawing.Brushes]::White,[Drawing.RectangleF]::new($left+5,$top+4,290,36))
        $im=[Drawing.Bitmap]::new((Join-Path $projectRoot $r.Path))
        $scale=[Math]::Min(288.0/$im.Width,145.0/$im.Height)
        $scale=[Math]::Min($scale,3)
        $g.DrawImage($im,[Drawing.Rectangle]::new($left+6,$top+40,[int]($im.Width*$scale),[int]($im.Height*$scale)))
        $im.Dispose()
        $g.DrawString(('DeltaE>20: {0:N1}%  >15: {1:N1}%' -f $r.Over20Percent,$r.Over15Percent),$font,[Drawing.Brushes]::White,$left+5,$top+190)
        $swatch=0
        foreach($sample in @($r.DistantColors | Where-Object {$_.Percent -ge .1} | Select-Object -First 7)) {
            $brush=[Drawing.SolidBrush]::new([Drawing.ColorTranslator]::FromHtml($sample.Hex))
            $g.FillRectangle($brush,$left+6+$swatch*40,$top+216,36,26)
            $brush.Dispose(); $swatch++
        }
    }
    $sheet.Save((Join-Path $PSScriptRoot "contact-$($page+1).png"),[Drawing.Imaging.ImageFormat]::Png)
    $g.Dispose(); $sheet.Dispose()
}
$font.Dispose()
Write-Output "Texture analizzate: $($results.Count); escluse senza riferimenti: $($excluded.Count); dipendenze lette: $($visited.Count)."
$results | Sort-Object Over20Percent -Descending | Format-Table @{L='Asset';E={$_.Path.Replace('assets/graphics/','')}},@{L='>15%';E={[Math]::Round($_.Over15Percent,2)}},@{L='>20%';E={[Math]::Round($_.Over20Percent,2)}},@{L='>25%';E={[Math]::Round($_.Over25Percent,2)}},@{L='Media';E={[Math]::Round($_.MeanDelta,2)}} -AutoSize
