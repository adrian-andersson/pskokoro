<#
    .SYNOPSIS
        Set up a stand-in for KokoroSharp, so unit tests need no download, model or audio device.

    .DESCRIPTION
        Defines types with the names and members pskokoro uses, and makes a kokoro folder of empty files, which
        PSKOKORO_PATH then points to. Restore PSKOKORO_PATH in AfterAll. Never use it in a session that has loaded
        the real KokoroSharp.
#>
param(
    #The folder to make the kokoro folder in, such as $TestDrive
    [Parameter(Mandatory)]
    [string]$Path
)

if(!('KokoroSharp.KokoroTTS' -as [type]))
{
    Add-Type -TypeDefinition @"
using System.Collections.Generic;
using System.IO;
namespace KokoroSharp.Core {
    public class KokoroVoice {
        public string Name { get; set; }
        public static KokoroVoice FromPath(string path) { return new KokoroVoice { Name = Path.GetFileNameWithoutExtension(path) }; }
    }
}
namespace KokoroSharp.Processing {
    public class DefaultSegmentationConfig { public int MaxFirstSegmentLength { get; set; } }
    public class KokoroTTSPipelineConfig {
        public DefaultSegmentationConfig Segments;
        public float Speed { get; set; }
        public KokoroTTSPipelineConfig() { }
        public KokoroTTSPipelineConfig(DefaultSegmentationConfig segments) { Segments = segments; }
    }
}
namespace KokoroSharp {
    public class Call { public string Text; public string Voice; public float Speed; }
    public class FakeEngine {
        public string Model;
        public int Stops;
        public List<Call> Calls = new List<Call>();
        public void Add(string text, Core.KokoroVoice voice, Processing.KokoroTTSPipelineConfig config) { Calls.Add(new Call { Text = text, Voice = voice.Name, Speed = config.Speed }); }
    }
    public class KokoroPlayback {
        public static List<int> Queued = new List<int>();
        public void Enqueue(float[] samples) { Queued.Add(samples.Length); }
    }
    public class KokoroTTS : FakeEngine {
        public static KokoroTTS LoadModel(string path) { return new KokoroTTS { Model = path }; }
        public object SpeakFast(string text, Core.KokoroVoice voice, Processing.KokoroTTSPipelineConfig config) { Add(text, voice, config); return text; }
        public void StopPlayback() { Stops++; }
    }
    public class KokoroWavSynthesizer : FakeEngine {
        public static KokoroWavSynthesizer LoadModel(string path) { return new KokoroWavSynthesizer { Model = path }; }
        public byte[] Synthesize(string text, Core.KokoroVoice voice, Processing.KokoroTTSPipelineConfig config) { Add(text, voice, config); return new byte[] { 1, 2, 3 }; }
        public static void SaveAudioToFile(byte[] audio, string path) { File.WriteAllBytes(path, audio); }
    }
}
namespace NAudio.Wave {
    public static class WaveInterop { public static int Devices = 1; public static int waveOutGetNumDevs() { return Devices; } }
}
"@
}

$kokoro = Join-Path -Path $Path -ChildPath 'kokoro'
foreach($file in 'lib/KokoroSharp.dll', 'lib/NumSharp.dll', 'lib/onnxruntime.dll', 'lib/soft_oal.dll', 'models/kokoro.onnx', 'voices/af_aoede.npy', 'voices/am_adam.npy', 'voices/bf_emma.npy', 'voices/bm_george.npy', 'voices/jf_alpha.npy')
{
    $null = New-Item -ItemType File -Path (Join-Path -Path $kokoro -ChildPath $file) -Force
}
$env:PSKOKORO_PATH = $kokoro
