Add-Type -AssemblyName System.Drawing
$root = Split-Path -Parent $PSScriptRoot
$source = Join-Path $root 'Beach_tic-tac-toe_game_environment_eebc3cba.jpg'
$output = Join-Path $root 'publish/garrafa-na-praia-capa.png'
$image = [System.Drawing.Image]::FromFile($source)
$canvas = [System.Drawing.Bitmap]::new(1260, 1000)
$graphics = [System.Drawing.Graphics]::FromImage($canvas)
try {
    $graphics.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $graphics.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $graphics.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
    $cropWidth = [int]($image.Height * 1260 / 1000)
    $crop = [System.Drawing.Rectangle]::new([int](($image.Width - $cropWidth) / 2), 0, $cropWidth, $image.Height)
    $graphics.DrawImage($image, [System.Drawing.Rectangle]::new(0, 0, 1260, 1000), $crop, [System.Drawing.GraphicsUnit]::Pixel)
    $wash = [System.Drawing.Drawing2D.LinearGradientBrush]::new(
        [System.Drawing.Rectangle]::new(0, 0, 1260, 220),
        [System.Drawing.Color]::FromArgb(220, 5, 58, 65),
        [System.Drawing.Color]::FromArgb(0, 5, 58, 65),
        [System.Drawing.Drawing2D.LinearGradientMode]::Vertical)
    $graphics.FillRectangle($wash, 0, 0, 1260, 220)
    $wash.Dispose()
    $path = [System.Drawing.Drawing2D.GraphicsPath]::new()
    $path.AddString('GARRAFA NA PRAIA', [System.Drawing.FontFamily]::new('Arial Black'),
        [int][System.Drawing.FontStyle]::Regular, 130,
        [System.Drawing.PointF]::new(0, 0), [System.Drawing.StringFormat]::GenericTypographic)
    $bounds = $path.GetBounds()
    $scale = [Math]::Min(1120.0 / $bounds.Width, 108.0 / $bounds.Height)
    $matrix = [System.Drawing.Drawing2D.Matrix]::new()
    $matrix.Translate([single]((1260 - $bounds.Width * $scale) / 2), 17)
    $matrix.Scale([single]$scale, [single]$scale)
    $matrix.Translate(-$bounds.X, -$bounds.Y)
    $path.Transform($matrix)
    $matrix.Dispose()
    $shadow = $path.Clone()
    $shift = [System.Drawing.Drawing2D.Matrix]::new()
    $shift.Translate(0, 7)
    $shadow.Transform($shift)
    $shadow_brush = [System.Drawing.SolidBrush]::new([System.Drawing.Color]::FromArgb(210, 4, 42, 48))
    $graphics.FillPath($shadow_brush, $shadow)
    $shadow_brush.Dispose()
    $shift.Dispose()
    $shadow.Dispose()
    $outline = [System.Drawing.Pen]::new([System.Drawing.Color]::FromArgb(255, 6, 70, 74), 8)
    $outline.LineJoin = [System.Drawing.Drawing2D.LineJoin]::Round
    $graphics.DrawPath($outline, $path)
    $outline.Dispose()
    $fill = [System.Drawing.Drawing2D.LinearGradientBrush]::new(
        [System.Drawing.Rectangle]::new(0, 15, 1260, 110),
        [System.Drawing.Color]::FromArgb(255, 255, 249, 222),
        [System.Drawing.Color]::FromArgb(255, 255, 204, 105),
        [System.Drawing.Drawing2D.LinearGradientMode]::Vertical)
    $graphics.FillPath($fill, $path)
    $fill.Dispose()
    $path.Dispose()
    $badge = [System.Drawing.Drawing2D.GraphicsPath]::new()
    $rect = [System.Drawing.Rectangle]::new(455, 130, 350, 44)
    $badge.AddArc($rect.X, $rect.Y, 44, 44, 90, 180)
    $badge.AddArc($rect.Right - 44, $rect.Y, 44, 44, 270, 180)
    $badge.CloseFigure()
    $badge_brush = [System.Drawing.SolidBrush]::new([System.Drawing.Color]::FromArgb(235, 8, 83, 86))
    $graphics.FillPath($badge_brush, $badge)
    $badge_brush.Dispose()
    $badge.Dispose()
    $font = [System.Drawing.Font]::new('Arial', 22, [System.Drawing.FontStyle]::Bold, [System.Drawing.GraphicsUnit]::Pixel)
    $text_brush = [System.Drawing.SolidBrush]::new([System.Drawing.Color]::FromArgb(255, 255, 240, 195))
    $format = [System.Drawing.StringFormat]::new()
    $format.Alignment = [System.Drawing.StringAlignment]::Center
    $format.LineAlignment = [System.Drawing.StringAlignment]::Center
    $graphics.DrawString('JOGO DA VELHA 3D', $font, $text_brush, [System.Drawing.RectangleF]::new(455, 130, 350, 44), $format)
    $format.Dispose()
    $text_brush.Dispose()
    $font.Dispose()
    $canvas.Save($output, [System.Drawing.Imaging.ImageFormat]::Png)
    $small = [System.Drawing.Bitmap]::new(630, 500)
    $smallGraphics = [System.Drawing.Graphics]::FromImage($small)
    try {
        $smallGraphics.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
        $smallGraphics.DrawImage($canvas, 0, 0, 630, 500)
        $small.Save((Join-Path $root 'publish/garrafa-na-praia-capa-630x500.png'), [System.Drawing.Imaging.ImageFormat]::Png)
    } finally {
        $smallGraphics.Dispose()
        $small.Dispose()
    }
} finally {
    $graphics.Dispose()
    $canvas.Dispose()
    $image.Dispose()
}
Write-Output $output
