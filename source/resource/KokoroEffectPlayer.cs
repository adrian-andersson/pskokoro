using KokoroSharp.Core;
using KokoroSharp.Utilities;
using NAudio.Wave;
using System;
using System.Threading;

namespace Pskokoro
{
    /// <summary>Plays through KokoroSharp's own player for this platform, applying an effect to each piece of speech first.</summary>
    public class KokoroEffectPlayer : KokoroWaveOutEvent
    {
        readonly KokoroWaveOutEvent player = CrossPlatformHelper.GetAudioPlayer();

        /// <summary>The effect to apply, or None.</summary>
        public string Effect { get; set; } = "None";

        /// <summary>When the audio device will be awake. Speech made before then is held until it is.</summary>
        public DateTime ReadyAt { get; set; }

        public override PlaybackState PlaybackState { get { return player.PlaybackState; } }

        public override void Play()
        {
            var toPlay = stream;
            if (Effect != "None")
            {
                // Reading it to the end also marks it as played, which is how KokoroSharp knows a piece has finished
                var audio = new byte[stream.Length];
                int read = 0, count;
                while ((count = stream.Read(audio, read, audio.Length - read)) > 0) { read += count; }
                var changed = KokoroEffect.Apply(audio, Effect);
                toPlay = new RawSourceWaveStream(changed, 0, changed.Length, stream.WaveFormat);
            }
            while (DateTime.Now < ReadyAt) { Thread.Sleep(5); }
            player.Init(toPlay);
            player.Play();
        }

        public override void Stop() { player.Stop(); }
        public override void SetVolume(float volume) { Volume = volume; player.SetVolume(volume); }
        public override void Dispose() { player.Dispose(); }
    }
}
