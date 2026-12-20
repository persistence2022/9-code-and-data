param([string]$FigureDirectory, [string]$OutputDirectory)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
New-Item -ItemType Directory -Path $OutputDirectory -Force | Out-Null
foreach ($source in Get-ChildItem -LiteralPath $FigureDirectory -Filter '*.emf') {
 $stream=[System.IO.File]::OpenRead($source.FullName)
 $image=[System.Drawing.Imaging.Metafile]::new($stream)
 try {
  $width=1440
  $height=[int][Math]::Round($width*$image.Height/$image.Width)
  $bitmap=[System.Drawing.Bitmap]::new($width,$height)
  $graphics=[System.Drawing.Graphics]::FromImage($bitmap)
  try {
   $graphics.Clear([System.Drawing.Color]::White)
   $graphics.SmoothingMode=[System.Drawing.Drawing2D.SmoothingMode]::HighQuality
   $graphics.TextRenderingHint=[System.Drawing.Text.TextRenderingHint]::AntiAliasGridFit
   $graphics.DrawImage($image,[System.Drawing.Rectangle]::new(0,0,$width,$height))
   $bitmap.Save((Join-Path $OutputDirectory ($source.BaseName+'.png')),[System.Drawing.Imaging.ImageFormat]::Png)
  } finally {$graphics.Dispose();$bitmap.Dispose()}
 } finally {$image.Dispose();$stream.Dispose()}
 Write-Output ('Rendered '+$source.BaseName)
}
