using System;
using System.IO;

// Each packet starts with a little-endian count in pixels. High bit set
// means a backward copy followed by a 16-bit distance in pixels.
// Otherwise the count is followed by that many straight RGBA pixels.
public static class SpritePackets
{
    public static byte[] Encode(byte[] bgra)
    {
        if (bgra.Length % 4 != 0) throw new ArgumentException("Incomplete pixel");
        if (bgra.Length < 32) return null;
        int count = bgra.Length / 4;
        int[] words = new int[count];
        Buffer.BlockCopy(bgra, 0, words, 0, bgra.Length);
        int[] last = new int[Math.Min(count, 65536)];
        using (var data = new MemoryStream())
        using (var output = new BinaryWriter(data))
        {
            int start = 0, i = 0;
            while (i < count)
            {
                // A single candidate keeps packing linear. Collisions only
                // affect compression since every pixel is compared below.
                int bucket = (int)(unchecked((uint)words[i] * 2654435761u) % (uint)last.Length);
                int prev = last[bucket] - 1;
                last[bucket] = i + 1;
                int length = 0;
                if (prev >= 0 && i - prev <= 65535)
                {
                    int limit = Math.Min(count - i, 32767);
                    while (length < limit && words[i + length] == words[prev + length]) length++;
                }
                if (length >= 2)
                {
                    Literal(output, bgra, start, i);
                    output.Write((ushort)(0x8000 | length));
                    output.Write((ushort)(i - prev));
                    i += length;
                    start = i;
                }
                else if (++i - start == 32767)
                {
                    Literal(output, bgra, start, i);
                    start = i;
                }
                if (data.Length + 4 >= bgra.Length) return null;
            }
            Literal(output, bgra, start, i);
            return data.Length + 4 < bgra.Length ? data.ToArray() : null;
        }
    }

    static void Literal(BinaryWriter output, byte[] bytes, int start, int end)
    {
        if (start == end) return;
        output.Write((ushort)(end - start));
        for (int i = start * 4; i < end * 4; i += 4)
        {
            output.Write(bytes[i + 2]);
            output.Write(bytes[i + 1]);
            output.Write(bytes[i]);
            output.Write(bytes[i + 3]);
        }
    }
}
