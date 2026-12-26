$ErrorActionPreference = 'Stop'
$utf8 = [Text.UTF8Encoding]::new($false)
$projectRoot = (Get-Location).Path
function Write-TextFile([string]$Path, [string]$Text) {
    $parent = Split-Path -Parent $Path
    New-Item -ItemType Directory -Force $parent | Out-Null
    [IO.File]::WriteAllText((Join-Path (Get-Location) $Path), $Text, $utf8)
}

# Generate an original instrumental and interface sounds for the standalone build.
Add-Type -TypeDefinition @'
using System;
using System.IO;
public static class DemoAudio {
    const int Rate = 22050;
    static void Write(string path, int count, Func<int, double> sample) {
        Directory.CreateDirectory(Path.GetDirectoryName(Path.GetFullPath(path)));
        using (var w = new BinaryWriter(File.Create(path))) {
            w.Write(System.Text.Encoding.ASCII.GetBytes("RIFF")); w.Write(36 + count * 2);
            w.Write(System.Text.Encoding.ASCII.GetBytes("WAVEfmt ")); w.Write(16);
            w.Write((short)1); w.Write((short)1); w.Write(Rate); w.Write(Rate * 2);
            w.Write((short)2); w.Write((short)16);
            w.Write(System.Text.Encoding.ASCII.GetBytes("data")); w.Write(count * 2);
            for (int i = 0; i < count; i++) {
                double x = Math.Max(-0.95, Math.Min(0.95, sample(i)));
                w.Write((short)(x * 32767));
            }
        }
    }
    static double Hz(int midi) { return 440 * Math.Pow(2, (midi - 69) / 12.0); }
    public static void Song(string path, bool menu) {
        int[] melody = { 64,67,71,69, 67,64,62,67, 66,69,73,71, 69,66,64,62,
                         64,71,67,74, 71,67,64,69, 66,73,69,71, 67,66,64,62 };
        int[] bass = { 40, 43, 42, 38, 40, 43, 42, 38 };
        double beat = menu ? 0.6 : 0.5;
        int beats = menu ? 16 : 32;
        uint noise = 1234567;
        Write(path, (int)(beats * beat * Rate), i => {
            double t = (double)i / Rate;
            int b = Math.Min(beats - 1, (int)(t / beat));
            double p = t - b * beat;
            double env = Math.Min(1, p * 100) * Math.Exp(-p * 6) * Math.Min(1, (beat - p) * 55);
            double f = Hz(melody[b]);
            double lead = (Math.Sin(2*Math.PI*f*p) + .27*Math.Sin(4*Math.PI*f*p)) * env * .22;
            double low = Hz(bass[(b / 4) % bass.Length]);
            double bp = t % (beat / 2);
            double bassTone = Math.Sin(2*Math.PI*low*bp) * Math.Min(1,bp*70) * Math.Exp(-bp*8) * .17;
            noise ^= noise << 13; noise ^= noise >> 17; noise ^= noise << 5;
            double hiss = ((noise & 65535) / 32768.0 - 1) * Math.Exp(-bp*55) * .045;
            double kick = Math.Sin(2*Math.PI*(55*p + 32*(1-Math.Exp(-p*35))/35)) * Math.Exp(-p*18) * .18;
            return lead + bassTone + hiss + kick;
        });
    }
    public static void Blip(string path, double frequency, double duration) {
        Write(path, (int)(Rate * duration), i => {
            double t = (double)i / Rate, p = t / duration;
            return Math.Sin(2*Math.PI*(frequency*t + frequency*.18*t*p)) * Math.Sin(Math.PI*p) * .18;
        });
    }
}
'@

$paths = 'source/backend/Paths.hx'
$source = [IO.File]::ReadAllText((Resolve-Path $paths))
$pattern = 'inline public static var SOUND_EXT\s*=\s*#if web "mp3" #else "ogg" #end;'
if (-not [regex]::IsMatch($source, $pattern)) { throw 'Sound extension setting not found' }
$source = [regex]::Replace($source, $pattern, 'inline public static var SOUND_EXT = #if web "mp3" #else "wav" #end;')
[IO.File]::WriteAllText((Resolve-Path $paths), $source, $utf8)

$sounds = @('ANGRY','ANGRY_TEXT_BOX','GF_1','GF_2','GF_3','GF_4','Metronome_Tick','badnoise1','badnoise2','badnoise3','cancelMenu','clickText','confirmMenu','dialogue','dialogueClose','fnf_loss_sfx','hitsound','intro1-pixel','intro1','intro2-pixel','intro2','intro3-pixel','intro3','introGo-pixel','introGo','missnote1','missnote2','missnote3','scrollMenu','soundTest')
for ($i = 0; $i -lt $sounds.Count; $i++) {
    [DemoAudio]::Blip((Join-Path $projectRoot "assets/shared/sounds/$($sounds[$i]).wav"), 280 + ($i % 8) * 55, 0.13)
}
[DemoAudio]::Song((Join-Path $projectRoot 'assets/shared/music/freakyMenu.wav'), $true)
foreach ($name in @('breakfast','gameOver','gameOverEnd','offsetSong','tea-time')) {
    [DemoAudio]::Blip((Join-Path $projectRoot "assets/shared/music/$name.wav"), 180, 0.7)
}
[DemoAudio]::Song((Join-Path $projectRoot 'assets/songs/neon-drift/Inst.wav'), $false)
Write-TextFile 'assets/shared/data/introText.txt' "Neon Drift--Freeplay`nTrack Library--Ready"
Write-TextFile 'assets/shared/data/characterList.txt' "bf`ndad`ngf"
Write-TextFile 'assets/shared/data/stageList.txt' 'stage'
Write-TextFile 'assets/shared/weeks/weekList.txt' 'neon-drift'
$week = @{
    songs = @(,@('Neon Drift','dad',@(104,230,212)))
    weekCharacters = @('dad','bf','gf'); weekBackground = 'stage'; weekBefore = ''
    storyName = 'Freeplay'; weekName = 'Neon Drift'; freeplayColor = @(104,230,212)
    startUnlocked = $true; hiddenUntilUnlocked = $false; hideStoryMode = $true
    hideFreeplay = $false; difficulties = 'Easy,Normal,Hard'
}
Write-TextFile 'assets/shared/weeks/neon-drift.json' ($week | ConvertTo-Json -Depth 20)
$lanes = @(0,1,3,2, 1,0,2,3, 0,2,1,3, 2,1,0,3, 0,3,1,2, 3,1,0,2, 1,3,2,0, 2,0,3,1)
foreach ($difficulty in @('easy','normal','hard')) {
    $sections = @()
    for ($section = 0; $section -lt 8; $section++) {
        $notes = @()
        for ($beat = 0; $beat -lt 4; $beat++) {
            $index = $section * 4 + $beat
            if ($difficulty -eq 'easy' -and $beat -ne 0) { continue }
            $lane = $lanes[$index]
            if ($difficulty -eq 'normal' -and ($beat % 2 -eq 1)) { $lane += 4 }
            $notes += ,@(($index * 500), $lane, 0, '')
        }
        $sections += @{
            sectionNotes = $notes; sectionBeats = 4; mustHitSection = $true
            gfSection = $false; bpm = 120; changeBPM = $false; altAnim = $false
        }
    }
    $song = @{ song = 'Neon Drift'; notes = $sections; events = @(); bpm = 120
        needsVoices = $false; speed = 1.5; player1 = 'bf'; player2 = 'dad'
        gfVersion = 'gf'; stage = 'stage'; mania = 3 }
    $suffix = if ($difficulty -eq 'normal') { '' } else { "-$difficulty" }
    Write-TextFile "assets/shared/data/neon-drift/neon-drift$suffix.json" (@{song = $song} | ConvertTo-Json -Depth 30)
}
