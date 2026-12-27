using System;
using System.Linq;
using System.Threading.Tasks;

namespace Pskokoro
{
    /// <summary>Tron-style effects for Kokoro's audio: 24 kHz, 16-bit, mono. In C#, as PowerShell is too slow per sample.</summary>
    public static class KokoroEffect
    {
        const double Rate = 24000;
        const double TailSeconds = 0.9;
        const double Silence = 0.003;

        /// <summary>Returns the audio with the effect applied, about as loud as it was, with room at the end for its echoes.</summary>
        public static byte[] Apply(byte[] audio, string effect)
        {
            var dry = new double[audio.Length / 2 + (int)(Rate * TailSeconds)];
            for (int i = 0; i < audio.Length / 2; i++) { dry[i] = BitConverter.ToInt16(audio, i * 2) / 32768.0; }
            double loudness = Loudness(dry);
            if (loudness == 0) { return audio; } // The pauses between sentences come through here too

            double[] wet;
            switch (effect)
            {
                case "Program": wet = Echo(Crush(Sweep(Comb(dry, 7, 0.45), 1.2, 0.4), 2, 9), 0.35); break;
                case "Ring": wet = Echo(Mix(dry, 0.45, Match(Ring(Comb(dry, 5, 0.4), 65), dry), 0.8), 0.35); break;
                case "Grid": wet = Echo(Sweep(Mix(dry, 0.4, Match(Vocode(dry, new[] { 110.0, 165, 220 }, 26), dry), 0.85), 1.0, 0.3), 0.45); break;
                case "Mcp": wet = Echo(Mix(dry, 0.12, Match(Vocode(dry, new[] { 55.0, 82.5, 110 }, 28), dry), 1), 0.6); break;
                default: throw new ArgumentException("There's no effect called " + effect);
            }
            return ToAudio(wet, loudness / Loudness(wet));
        }

        // The average level of the parts that aren't silent
        static double Loudness(double[] x)
        {
            var loud = x.Where(v => Math.Abs(v) > Silence).ToArray();
            return loud.Length == 0 ? 0 : Math.Sqrt(loud.Sum(v => v * v) / loud.Length);
        }

        static byte[] ToAudio(double[] x, double gain)
        {
            int length = x.Length;
            while (length > 0 && Math.Abs(x[length - 1] * gain) < Silence) { length--; }
            var audio = new byte[length * 2];
            for (int i = 0; i < length; i++)
            {
                short sample = (short)(Math.Tanh(x[i] * gain) * 32000); // Tanh rounds off peaks rather than clipping them
                audio[i * 2] = (byte)sample;
                audio[i * 2 + 1] = (byte)(sample >> 8);
            }
            return audio;
        }

        static double[] Mix(double[] a, double levelA, double[] b, double levelB)
        {
            return a.Select((v, i) => v * levelA + b[i] * levelB).ToArray();
        }

        static double[] Match(double[] x, double[] like)
        {
            double gain = Math.Sqrt(like.Sum(v => v * v) / Math.Max(1e-12, x.Sum(v => v * v)));
            return x.Select(v => v * gain).ToArray();
        }

        static double[] Ring(double[] x, double hertz)
        {
            return x.Select((v, i) => v * Math.Sin(2 * Math.PI * hertz * i / Rate)).ToArray();
        }

        // Short repeats close enough together to sound metallic
        static double[] Comb(double[] x, double milliseconds, double feedback)
        {
            int delay = (int)(milliseconds * Rate / 1000);
            var y = new double[x.Length];
            for (int i = 0; i < x.Length; i++) { y[i] = x[i] + (i >= delay ? feedback * y[i - delay] : 0); }
            return y;
        }

        // A flanger: the sound mixed with a copy whose delay slowly changes
        static double[] Sweep(double[] x, double depth, double hertz)
        {
            var y = new double[x.Length];
            for (int i = 0; i < x.Length; i++)
            {
                double at = i - (1.5 + depth * (1 + Math.Sin(2 * Math.PI * hertz * i / Rate))) * Rate / 1000;
                int before = (int)Math.Floor(at);
                double part = at - before;
                y[i] = x[i] + (before >= 0 ? 0.8 * (x[before] * (1 - part) + x[before + 1] * part) : 0);
            }
            return y;
        }

        // Fewer samples and fewer levels, for digital edges
        static double[] Crush(double[] x, int hold, int bits)
        {
            double levels = Math.Pow(2, bits - 1);
            return x.Select((v, i) => Math.Round(x[i - i % hold] * levels) / levels).ToArray();
        }

        static double[] Echo(double[] x, double level)
        {
            var y = (double[])x.Clone();
            foreach (double milliseconds in new[] { 29.7, 37.1, 41.1, 43.7 })
            {
                var repeats = Comb(x, milliseconds, 0.72);
                for (int i = 0; i < x.Length; i++) { y[i] += level * (repeats[i] - x[i]) / 4; }
            }
            return y;
        }

        // A vocoder: a synthesiser chord, shaped by how loud the voice is in each band of frequencies
        static double[] Vocode(double[] x, double[] notes, int bands)
        {
            var random = new Random(1);
            var chord = new double[x.Length];
            for (int i = 0; i < x.Length; i++)
            {
                double sum = 0;
                foreach (double note in notes)
                {
                    foreach (double detune in new[] { 0.996, 1.004 })
                    {
                        double phase = note * detune * i / Rate;
                        sum += 2 * (phase - Math.Floor(phase)) - 1;
                    }
                }
                chord[i] = sum / notes.Length + 0.35 * (random.NextDouble() * 2 - 1); // The noise is for s, f and t
            }

            double step = Math.Pow(9000 / 110.0, 1.0 / (bands - 1));
            double q = 1 / (Math.Sqrt(step) - 1 / Math.Sqrt(step));
            double smooth = Math.Exp(-1 / (0.006 * Rate));
            var shaped = new double[bands][];
            Parallel.For(0, bands, band =>
            {
                double hertz = 110 * Math.Pow(step, band);
                Filter voice1 = new Filter(hertz, q), voice2 = new Filter(hertz, q), chord1 = new Filter(hertz, q), chord2 = new Filter(hertz, q);
                double level = 0, power = 0;
                var y = new double[x.Length];
                for (int i = 0; i < x.Length; i++)
                {
                    level = smooth * level + (1 - smooth) * Math.Abs(voice2.Next(voice1.Next(x[i])));
                    double c = chord2.Next(chord1.Next(chord[i]));
                    power += c * c;
                    y[i] = c * level;
                }
                double gain = 1 / Math.Sqrt(power / x.Length + 1e-12);
                for (int i = 0; i < x.Length; i++) { y[i] *= gain; }
                shaped[band] = y;
            });
            var result = new double[x.Length];
            foreach (var y in shaped) { for (int i = 0; i < x.Length; i++) { result[i] += y[i]; } }
            return result;
        }

        // A band-pass filter
        class Filter
        {
            readonly double b, a1, a2;
            double x1, x2, y1, y2;

            public Filter(double hertz, double q)
            {
                double w = 2 * Math.PI * hertz / Rate, alpha = Math.Sin(w) / (2 * q), a0 = 1 + alpha;
                b = alpha / a0; a1 = -2 * Math.Cos(w) / a0; a2 = (1 - alpha) / a0;
            }

            public double Next(double x)
            {
                double y = b * (x - x2) - a1 * y1 - a2 * y2;
                x2 = x1; x1 = x; y2 = y1; y1 = y;
                return y;
            }
        }
    }
}
