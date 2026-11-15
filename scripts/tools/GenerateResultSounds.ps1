param(
    [string]$OutputDirectory = "assets/sound/sfx/standard"
)

$ErrorActionPreference = "Stop"
$sampleRate = 44100

function Write-ToneCue {
    param(
        [string]$Path,
        [double]$Length,
        [object[]]$Notes,
        [double]$Gain = 0.5
    )

    $samples = [int][Math]::Ceiling($Length * $sampleRate)
    $stream = [System.IO.File]::Create($Path)
    $writer = [System.IO.BinaryWriter]::new($stream)
    try {
        $writer.Write([System.Text.Encoding]::ASCII.GetBytes("RIFF"))
        $writer.Write([int](36 + $samples * 2))
        $writer.Write([System.Text.Encoding]::ASCII.GetBytes("WAVEfmt "))
        $writer.Write([int]16)
        $writer.Write([int16]1)
        $writer.Write([int16]1)
        $writer.Write([int]$sampleRate)
        $writer.Write([int]($sampleRate * 2))
        $writer.Write([int16]2)
        $writer.Write([int16]16)
        $writer.Write([System.Text.Encoding]::ASCII.GetBytes("data"))
        $writer.Write([int]($samples * 2))

        for ($i = 0; $i -lt $samples; $i++) {
            $time = $i / $sampleRate
            $signal = 0.0
            foreach ($note in $Notes) {
                $age = $time - $note.Start
                if ($age -lt 0 -or $age -ge $note.Duration) { continue }
                $attack = [Math]::Min(1.0, $age / 0.008)
                $release = [Math]::Min(1.0, ($note.Duration - $age) / 0.08)
                $envelope = $attack * $release * [Math]::Exp(-2.1 * $age / $note.Duration)
                $endFrequency = if ($note.ContainsKey('EndFrequency')) { $note.EndFrequency } else { $note.Frequency }
                $phase = 2.0 * [Math]::PI * ($note.Frequency * $age + 0.5 * ($endFrequency - $note.Frequency) * $age * $age / $note.Duration)
                $tone = [Math]::Sin($phase) + 0.25 * [Math]::Sin(2 * $phase) + 0.08 * [Math]::Sin(3 * $phase)
                $signal += $note.Volume * $envelope * $tone
            }
            $signal = [Math]::Max(-0.92, [Math]::Min(0.92, $signal * $Gain))
            $writer.Write([int16][Math]::Round($signal * 32767))
        }
    }
    finally {
        $writer.Dispose()
        $stream.Dispose()
    }
}

$output = [System.IO.Path]::GetFullPath($OutputDirectory)
[System.IO.Directory]::CreateDirectory($output) | Out-Null

$winNotes = @(
    @{ Frequency = 523.25; Start = 0.00; Duration = 0.45; Volume = 0.50 },
    @{ Frequency = 659.25; Start = 0.15; Duration = 0.45; Volume = 0.50 },
    @{ Frequency = 783.99; Start = 0.30; Duration = 0.55; Volume = 0.52 },
    @{ Frequency = 1046.50; Start = 0.47; Duration = 0.63; Volume = 0.52 }
)
$lossNotes = @(
    @{ Frequency = 392.00; Start = 0.00; Duration = 0.38; Volume = 0.46 },
    @{ Frequency = 311.13; Start = 0.20; Duration = 0.40; Volume = 0.44 },
    @{ Frequency = 261.63; Start = 0.40; Duration = 0.55; Volume = 0.42 }
)
$invalidNotes = @(
    @{ Frequency = 220.00; Start = 0.00; Duration = 0.20; Volume = 0.35 },
    @{ Frequency = 207.65; Start = 0.10; Duration = 0.20; Volume = 0.35 }
)

Write-ToneCue -Path (Join-Path $output "level_win.wav") -Length 1.12 -Notes $winNotes -Gain 0.90
Write-ToneCue -Path (Join-Path $output "level_loss.wav") -Length 0.98 -Notes $lossNotes -Gain 1.10
Write-ToneCue -Path (Join-Path $output "invalid_move.wav") -Length 0.31 -Notes $invalidNotes -Gain 1.20

$tapNotes = @(
    @{ Frequency = 620.0; EndFrequency = 380.0; Start = 0.00; Duration = 0.13; Volume = 0.90 }
)
$flyNotes = @(
    @{ Frequency = 500.0; EndFrequency = 1150.0; Start = 0.00; Duration = 0.39; Volume = 0.65 },
    @{ Frequency = 1000.0; EndFrequency = 1750.0; Start = 0.03; Duration = 0.28; Volume = 0.24 }
)
$matchNotes = @(
    @{ Frequency = 659.25; Start = 0.00; Duration = 0.34; Volume = 0.56 },
    @{ Frequency = 830.61; Start = 0.10; Duration = 0.34; Volume = 0.56 },
    @{ Frequency = 1046.50; Start = 0.20; Duration = 0.38; Volume = 0.58 }
)
$coinNotes = @(
    @{ Frequency = 1046.50; EndFrequency = 1500.0; Start = 0.00; Duration = 0.14; Volume = 0.72 },
    @{ Frequency = 2093.00; Start = 0.04; Duration = 0.10; Volume = 0.22 }
)
Write-ToneCue -Path (Join-Path $output "ball_tap.wav") -Length 0.15 -Notes $tapNotes -Gain 0.88
Write-ToneCue -Path (Join-Path $output "ball_fly.wav") -Length 0.42 -Notes $flyNotes -Gain 0.90
Write-ToneCue -Path (Join-Path $output "ball_color_match.wav") -Length 0.60 -Notes $matchNotes -Gain 0.85
Write-ToneCue -Path (Join-Path $output "coin_collect.wav") -Length 0.17 -Notes $coinNotes -Gain 0.88
