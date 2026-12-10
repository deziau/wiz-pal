# Wiz Pal helper. Reads the player's own Wizard101 install (read-only) and writes a cache for Wiz Pal.
#   WizPalHelper.ps1 build -Game <install root> -Out <cache dir> [-Lang en-US] [-Stamp <wad lines>]
#     -Stamp: Wiz Pal's own stamp of the two wads, written to stamp.txt as given so both agree on file times across
#     daylight-saving changes. Without it (manual runs) the helper stamps the wads itself.
#   WizPalHelper.ps1 ocr -Png <file> -Regions "name:x,y,w,h[:mode];..." -Out <file> [-Icons <cache icons dir>]
#     Windows OCR of each region at 2x, 3x and 4x zoom; writes one "name<TAB>scale<TAB>text" line per region per scale.
#     mode dark: dark pixels (luminance < 90) black, the rest white, before the OCR.
#     mode ink: no OCR; one "name<TAB>ink<TAB>width count width count" line: columns spanned and pixel count of the
#       dark pixels, then of the yellow ones (red > 150, green > 130, blue < 110).
#     mode badge: no OCR; one "name<TAB>badge<TAB>n best second" line: the Wow badge icon n (1-10) closest to the
#       region (mean colour difference, lower is closer), its score and the runner-up's. Empty without the icons.
# Exit 0 = success; 1 = failed (build: Out\error.txt says why; ocr: stderr); 2 = unknown command.
# Dot-source it (". WizPalHelper.ps1") to load the [WizData] class without running anything.
param([Parameter(Position=0)][string]$Command, [string]$Game, [string]$Out, [string]$Lang = 'en-US', [string]$Png, [string]$Regions, [string]$Icons, [string]$Stamp)

$src = @'
using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Imaging;
using System.Globalization;
using System.IO;
using System.IO.Compression;
using System.Runtime.InteropServices;
using System.Text;

public class WadEntry { public string Name; public long Offset; public int Size; public int CSize; public bool Compressed; }

// A property value kept as raw bits; decoded by type when read (Int, Float, Str, StrList).
public class Bits { public byte[] D; public long Pos; public long Len; }

public class BuildError : Exception { public BuildError(string m) : base(m) {} }

public static class WizData {
    // Property hash = StringId(type) + Djb2(name). Pairs checked against the game files.
    const uint H_DISPLAYNAME   = 0x91D8BC92; // std::string m_displayName
    const uint H_SCHOOL        = 0x915990A3; // std::string m_school
    const uint H_TEMPLATEID    = 0x4CB232F6; // unsigned int m_templateID
    const uint H_WOW           = 0x497CA589; // unsigned int m_wowFactor
    const uint H_EXCLUSIVE     = 0x4F3628D4; // bool m_exclusivePet
    const uint H_EGGNAME       = 0x673EB3AF; // std::string m_eggName
    const uint H_HATCHRATE     = 0x6F7AB122; // std::string m_sHatchRate
    const uint H_TALENTS       = 0x5C509EB6; // std::string m_talents (list)
    const uint H_DERBYTALENTS  = 0x8C9EE72C; // std::string m_derbyTalents (list)
    const uint H_LEVEL         = 0x55C3A3C8; // unsigned char m_level
    const uint H_REQUIREDXP    = 0x70B37EB6; // unsigned int m_requiredXP
    const uint H_TALENTNAME    = 0x92569444; // std::string m_talentName
    const uint H_EFFECTNAME    = 0x78F28C29; // std::string m_effectName
    const uint H_BUFFALL       = 0x47D3858F; // bool m_buffAll
    const uint H_PRIMARY1      = 0x901CD30C; // std::string m_primaryStat1
    const uint H_PRIMARY2      = 0x901CD30D; // std::string m_primaryStat2
    const uint H_SECONDARY     = 0xD478C69F; // std::string m_secondaryStat
    const uint H_SECONDARYMOD  = 0x7D3CFA4E; // float m_secondaryModifier
    const uint H_NEXTSTAGEID   = 0x38D2B069; // unsigned int m_nextStageTemplateID
    const uint H_NEXTSTAGERATE = 0xAC572A3A; // std::string m_nextStageRate

    // Per-point effect fields (all float): hash, kind, scale. Scale 100 = a fraction, shown as % per point;
    // 1 = flat points per point; 0 = unit unknown, so no formula is written.
    static readonly object[][] BonusFields = {
        new object[] { 0x2525BE8Eu, "damage", 100 },      // m_damageBonusPercent
        new object[] { 0x204A3FDFu, "resist", 100 },      // m_damageReducePercent
        new object[] { 0x5D92F741u, "pierce", 100 },      // m_armorPiercingBonusPercent
        new object[] { 0x758F779Au, "accuracy", 100 },    // m_accuracyBonusPercent
        new object[] { 0x21843969u, "heal", 100 },        // m_healBonusPercent
        new object[] { 0x8216D9A3u, "incheal", 100 },     // m_healIncBonusPercent
        new object[] { 0x6F5D41A3u, "stunresist", 100 },  // m_stunResistancePercent
        new object[] { 0x63A03F45u, "pip", 100 },         // m_powerPipBonusPercent
        new object[] { 0x51430F06u, "fishing", 100 },     // m_fishingLuckBonusPercent
        new object[] { 0x55072BBEu, "shadowpip", 100 },   // m_shadowPipBonusPercent
        new object[] { 0x7DEB1A6Bu, "accreduce", 100 },   // m_accuracyReducePercent
        new object[] { 0x14C3017Du, "manareduce", 100 },  // m_manaReducePercent
        new object[] { 0x446ACFB5u, "xp", 100 },          // m_expPercent
        new object[] { 0x414F5FAEu, "gold", 100 },        // m_goldPercent
        new object[] { 0x51D1DEFBu, "mana", 1 },          // m_manaBonus
        new object[] { 0x347D916Du, "health", 1 },        // m_hitPointBonus
        new object[] { 0x75F06BECu, "crit", 1 },          // m_criticalHitRating
        new object[] { 0x7C7BC767u, "block", 1 },         // m_blockRating
        new object[] { 0x0EB6B80Bu, "pipconv", 1 },       // m_pipConversionRating
        new object[] { 0x83D909C4u, "damageflat", 1 },    // m_damageBonusFlat
        new object[] { 0x28C7A4B5u, "resistflat", 1 },    // m_damageReduceFlat
        new object[] { 0x09DDB847u, "accuracyrating", 1 },// m_accuracyRating
        new object[] { 0x50C8DBB2u, "piprating", 1 },     // m_powerPipRating
        new object[] { 0x74E83FCCu, "resistrating", 1 },  // m_damageResistanceRating
        new object[] { 0x1E3A216Bu, "shadowpiprating", 1 },// m_shadowPipRating
        new object[] { 0x7DC12BC8u, "spellcharge", 1 },   // m_spellChargeBonus
        new object[] { 0x8482B6C8u, "energy", 1 },        // m_energyBonus
        new object[] { 0x4DBF5BF2u, "wisp", 0 },          // m_wispBonusPercent (1.0 per point: unit unclear)
        new object[] { 0x7509D8DAu, "archmastery", 0 },   // m_archmastery
        new object[] { 0x71C356D2u, "archmastery", 0 },   // m_archmasteryBonusPercent (unit unverified)
    };

    static readonly string[] Icons = {
        "Art_Pet_Strength", "Art_Pet_Intellect", "Art_Pet_Agility", "Art_Pet_Will", "Art_Pet_Power", "Art_Pet_Happiness",
        "Art_Energy", "Art_Inspect_EggHatch", "Icon_Timer_Med", "Icon_Gardening",
        "Button_Pet_Dance", "Button_Decal_Pets", "Background_Pet_Portrait",
        "Button_Pet_WOW_Frame_01", "Button_Pet_WOW_Frame_02", "Button_Pet_WOW_Frame_03", "Button_Pet_WOW_Frame_04", "Button_Pet_WOW_Frame_05",
        "Button_Pet_WOW_Frame_06", "Button_Pet_WOW_Frame_07", "Button_Pet_WOW_Frame_08", "Button_Pet_WOW_Frame_09", "Button_Pet_WOW_Frame_10" };
    static readonly string[] LevelNames = { "Baby", "Teen", "Adult", "Ancient", "Epic", "Mega", "Ultra" };
    static readonly string[] PlantStages = { "Seed", "Seedling", "Young", "Mature" }; // chain Seed > Seedling > Adolescent > (mature) > Angel
    static readonly Encoding Latin1 = Encoding.GetEncoding(28591);

    // ---------- hashing
    public static uint StringId(string s) {
        byte[] b = Encoding.UTF8.GetBytes(s);
        uint st = 0;
        for (int i = 0; i < b.Length; i++) {
            int v = b[i] - 32, sh = (i * 5) % 32;
            st ^= (uint)(v << sh);
            if (sh > 24) st ^= (uint)(v >> (32 - sh));
        }
        if ((st & 0x80000000u) != 0) st = 0u - st;
        return st;
    }
    public static uint Djb2(string s) {
        uint h = 5381;
        foreach (byte c in Encoding.UTF8.GetBytes(s)) h = h * 33 + c;
        return h & 0x7FFFFFFFu;
    }
    public static uint PropHash(string type, string name) { return StringId(type) + Djb2(name); }

    // ---------- KIWAD
    static FileStream Open(string path) { return new FileStream(path, FileMode.Open, FileAccess.Read, FileShare.ReadWrite | FileShare.Delete); }

    public static List<WadEntry> ReadWad(string path) { using (var fs = Open(path)) return ReadIndex(fs); }

    static List<WadEntry> ReadIndex(FileStream fs) {
        fs.Seek(0, SeekOrigin.Begin);
        var br = new BinaryReader(new BufferedStream(fs, 1 << 16)); // not disposed: that would close fs
        if (Encoding.ASCII.GetString(br.ReadBytes(5)) != "KIWAD") throw new BuildError("A game file isn't in the expected KIWAD format.");
        uint ver = br.ReadUInt32(); int n = br.ReadInt32();
        if (ver >= 2) br.ReadByte();
        var list = new List<WadEntry>(n);
        for (int i = 0; i < n; i++) {
            var e = new WadEntry();
            e.Offset = br.ReadUInt32(); e.Size = br.ReadInt32(); e.CSize = br.ReadInt32(); e.Compressed = br.ReadByte() != 0;
            br.ReadUInt32(); // crc
            int nl = br.ReadInt32();
            e.Name = Latin1.GetString(br.ReadBytes(nl)).TrimEnd('\0');
            list.Add(e);
        }
        return list;
    }

    public static byte[] Read(FileStream fs, WadEntry e) {
        fs.Seek(e.Offset, SeekOrigin.Begin);
        int len = e.Compressed ? e.CSize : e.Size;
        byte[] b = new byte[len];
        int got = 0;
        while (got < len) { int r = fs.Read(b, got, len - got); if (r <= 0) throw new EndOfStreamException(); got += r; }
        return e.Compressed ? Inflate(b, 0, e.Size) : b;
    }

    public static byte[] Entry(string path, string name) {
        using (var fs = Open(path))
            foreach (var e in ReadIndex(fs)) if (e.Name == name) return Read(fs, e);
        return null;
    }

    // zlib: skip the 2-byte header, then raw deflate (the adler32 trailer is ignored).
    static byte[] Inflate(byte[] b, int off, int sizeHint) {
        using (var ds = new DeflateStream(new MemoryStream(b, off + 2, b.Length - off - 2), CompressionMode.Decompress))
        using (var ms = new MemoryStream(Math.Max(sizeHint, 0))) { ds.CopyTo(ms); return ms.ToArray(); }
    }

    // ---------- BINd: a bit stream, LSB first. Each object/property header sits on a byte boundary,
    // but its bit size counts from where the previous item ended (so it includes the padding).
    public static Dictionary<uint, object> ParseBind(byte[] b) {
        if (b == null || b.Length < 8 || Encoding.ASCII.GetString(b, 0, 4) != "BINd") throw new BuildError("A game data file isn't in the expected BINd format.");
        uint flags = BitConverter.ToUInt32(b, 4);
        byte[] d = b; long start = 64;
        if ((flags & 8) != 0) { d = Inflate(b, 13, BitConverter.ToInt32(b, 9)); start = 0; } // u8 1, u32 size, zlib
        long next;
        var o = Obj(d, start, (long)d.Length * 8, out next);
        if (o == null) throw new BuildError("A game data file couldn't be decoded.");
        return o;
    }

    static ulong Rd(byte[] d, long p, int n) {
        if ((p & 7) == 0 && n == 32) return BitConverter.ToUInt32(d, (int)(p >> 3));
        ulong v = 0;
        for (int i = 0; i < n; i++) { long q = p + i; v |= (ulong)((d[q >> 3] >> (int)(q & 7)) & 1) << i; }
        return v;
    }

    static long Compact(byte[] d, long p, long end, out long q) {
        q = p;
        if (p + 8 > end) return -1;
        if (Rd(d, p, 1) == 0) { q = p + 8; return (long)Rd(d, p + 1, 7); }
        if (p + 32 > end) return -1;
        q = p + 32; return (long)Rd(d, p + 1, 31);
    }

    // Object: type hash, bit size (from the size field), properties. Key 0 holds the type hash.
    static Dictionary<uint, object> Obj(byte[] d, long p, long end, out long next) {
        next = 0;
        p = (p + 7) & ~7L;
        if (p + 64 > end) return null;
        uint th = (uint)Rd(d, p, 32);
        long s0 = p + 32, sz = (long)Rd(d, s0, 32);
        if (sz < 32 || s0 + sz > end) return null;
        var o = Props(d, s0 + 32, s0 + sz);
        if (o == null) return null;
        o[0] = th; next = s0 + sz;
        return o;
    }

    static Dictionary<uint, object> Props(byte[] d, long p, long end) {
        var o = new Dictionary<uint, object>();
        while (true) {
            long a = (p + 7) & ~7L;
            if (a + 64 > end) break;
            long sz = (long)Rd(d, a, 32);
            if (sz < a - p + 64 || p + sz > end) return null;
            o[(uint)Rd(d, a + 32, 32)] = Value(d, a + 64, p + sz);
            p += sz;
        }
        return p == end ? o : null;
    }

    // A value that parses exactly as an object or a list of objects becomes a dictionary / list; else raw bits.
    static object Value(byte[] d, long p, long end) {
        long vb = end - p, next, q;
        if (vb > 64) {
            var o = Obj(d, p, end, out next);
            if (o != null && next == end) return o;
            long n = Compact(d, p, end, out q);
            if (n > 0 && n <= vb / 64) {
                var items = new List<object>();
                for (long i = 0; i < n; i++) {
                    var e = Obj(d, q, end, out next);
                    if (e == null) { items = null; break; }
                    items.Add(e); q = next;
                }
                if (items != null && q == end) return items;
            }
        }
        var b = new Bits(); b.D = d; b.Pos = p; b.Len = vb;
        return b;
    }

    // ---------- reading values (null when the value isn't of that shape)
    public static long? Int(object v) {
        var b = v as Bits;
        if (b == null || b.Len < 1 || b.Len > 64) return null;
        return (long)Rd(b.D, b.Pos, (int)b.Len);
    }
    public static float? Float(object v) {
        var b = v as Bits;
        if (b == null || b.Len != 32) return null;
        return BitConverter.ToSingle(BitConverter.GetBytes((uint)Rd(b.D, b.Pos, 32)), 0);
    }
    static string Chars(byte[] d, long p, long n) {
        var c = new byte[n];
        for (long i = 0; i < n; i++) c[i] = (byte)Rd(d, p + i * 8, 8);
        return Latin1.GetString(c);
    }
    public static string Str(object v) {
        var b = v as Bits;
        if (b == null) return null;
        long end = b.Pos + b.Len, q;
        long n = Compact(b.D, b.Pos, end, out q);
        if (n < 0 || q + n * 8 != end) return null;
        return Chars(b.D, q, n);
    }
    public static List<string> StrList(object v) {
        var b = v as Bits;
        if (b == null) return null;
        long end = b.Pos + b.Len, q, q2;
        long n = Compact(b.D, b.Pos, end, out q);
        if (n < 0) return null;
        var r = new List<string>();
        for (long i = 0; i < n; i++) {
            long m = Compact(b.D, q, end, out q2);
            if (m < 0 || q2 + m * 8 > end) return null;
            r.Add(Chars(b.D, q2, m)); q = q2 + m * 8;
        }
        return q == end ? r : null;
    }

    // First value with hash h: this object's own properties first, then depth-first into children.
    public static object Find(Dictionary<uint, object> o, uint h) {
        object v;
        if (h != 0 && o.TryGetValue(h, out v)) return v;
        foreach (var kv in o) { var r = FindIn(kv.Value, h); if (r != null) return r; }
        return null;
    }
    static object FindIn(object v, uint h) {
        var d = v as Dictionary<uint, object>;
        if (d != null) return Find(d, h);
        var l = v as List<object>;
        if (l != null) foreach (var e in l) { var r = FindIn(e, h); if (r != null) return r; }
        return null;
    }
    // Every object (at any depth) that has property h.
    static void Having(object v, uint h, List<Dictionary<uint, object>> acc) {
        var d = v as Dictionary<uint, object>;
        if (d != null) { if (d.ContainsKey(h)) acc.Add(d); foreach (var kv in d) Having(kv.Value, h, acc); return; }
        var l = v as List<object>;
        if (l != null) foreach (var e in l) Having(e, h, acc);
    }

    // "16d0h0m", "1260m", "5s" -> seconds; -1 if not that grammar. Same rules as _TMR_ParseDuration.
    public static long ParseDuration(string s) {
        if (s == null) return -1;
        s = s.Replace(" ", "").ToLowerInvariant();
        var m = System.Text.RegularExpressions.Regex.Match(s, @"^(?:(\d+)d)?(?:(\d+)h)?(?:(\d+)m)?(?:(\d+)s)?$");
        if (s == "" || !m.Success) return -1;
        long[] mul = { 86400, 3600, 60, 1 };
        long t = 0;
        for (int i = 0; i < 4; i++) if (m.Groups[i + 1].Success) t += long.Parse(m.Groups[i + 1].Value) * mul[i];
        return t;
    }

    // ---------- DDS -> Bitmap (DXT1, DXT3, DXT5, 32-bit uncompressed). null for other formats.
    public static Bitmap Dds(byte[] b) {
        if (b == null || b.Length < 128 || Encoding.ASCII.GetString(b, 0, 4) != "DDS ") return null;
        int h = BitConverter.ToInt32(b, 12), w = BitConverter.ToInt32(b, 16);
        int pf = BitConverter.ToInt32(b, 80), bpp = BitConverter.ToInt32(b, 88);
        string four = Encoding.ASCII.GetString(b, 84, 4);
        if (w <= 0 || h <= 0 || w > 8192 || h > 8192) return null;
        var px = new int[w * h];
        if ((pf & 4) != 0 && (four == "DXT1" || four == "DXT3" || four == "DXT5")) {
            int bs = four == "DXT1" ? 8 : 16, p = 128;
            for (int by = 0; by < h; by += 4)
                for (int bx = 0; bx < w; bx += 4, p += bs) {
                    if (p + bs > b.Length) return null;
                    int[] alpha = new int[16];
                    for (int i = 0; i < 16; i++) alpha[i] = 255;
                    int cp = p;
                    if (four == "DXT3") {
                        for (int i = 0; i < 16; i++) alpha[i] = ((b[p + i / 2] >> (4 * (i % 2))) & 15) * 17;
                        cp = p + 8;
                    } else if (four == "DXT5") {
                        int a0 = b[p], a1 = b[p + 1];
                        int[] a = new int[8]; a[0] = a0; a[1] = a1;
                        if (a0 > a1) for (int i = 1; i < 7; i++) a[i + 1] = ((7 - i) * a0 + i * a1) / 7;
                        else { for (int i = 1; i < 5; i++) a[i + 1] = ((5 - i) * a0 + i * a1) / 5; a[6] = 0; a[7] = 255; }
                        ulong bits = 0;
                        for (int i = 0; i < 6; i++) bits |= (ulong)b[p + 2 + i] << (8 * i);
                        for (int i = 0; i < 16; i++) alpha[i] = a[(int)((bits >> (3 * i)) & 7)];
                        cp = p + 8;
                    }
                    int c0 = BitConverter.ToUInt16(b, cp), c1 = BitConverter.ToUInt16(b, cp + 2);
                    uint idx = BitConverter.ToUInt32(b, cp + 4);
                    int[] r = new int[4], g = new int[4], bl = new int[4], ca = { 255, 255, 255, 255 };
                    Rgb565(c0, out r[0], out g[0], out bl[0]); Rgb565(c1, out r[1], out g[1], out bl[1]);
                    if (four != "DXT1" || c0 > c1) {
                        r[2] = (2 * r[0] + r[1]) / 3; g[2] = (2 * g[0] + g[1]) / 3; bl[2] = (2 * bl[0] + bl[1]) / 3;
                        r[3] = (r[0] + 2 * r[1]) / 3; g[3] = (g[0] + 2 * g[1]) / 3; bl[3] = (bl[0] + 2 * bl[1]) / 3;
                    } else {
                        r[2] = (r[0] + r[1]) / 2; g[2] = (g[0] + g[1]) / 2; bl[2] = (bl[0] + bl[1]) / 2;
                        ca[3] = 0;
                    }
                    for (int i = 0; i < 16; i++) {
                        int x = bx + i % 4, y = by + i / 4;
                        if (x >= w || y >= h) continue;
                        int k = (int)((idx >> (2 * i)) & 3);
                        int al = Math.Min(alpha[i], ca[k]);
                        px[y * w + x] = (al << 24) | (r[k] << 16) | (g[k] << 8) | bl[k];
                    }
                }
        } else if ((pf & 0x40) != 0 && bpp == 32) {
            uint rm = BitConverter.ToUInt32(b, 92), gm = BitConverter.ToUInt32(b, 96), bm = BitConverter.ToUInt32(b, 100), am = BitConverter.ToUInt32(b, 104);
            if ((pf & 1) == 0) am = 0;
            if (128 + w * h * 4 > b.Length) return null;
            for (int i = 0; i < w * h; i++) {
                uint v = BitConverter.ToUInt32(b, 128 + i * 4);
                px[i] = (int)(((am == 0 ? 255u : Chan(v, am)) << 24) | (Chan(v, rm) << 16) | (Chan(v, gm) << 8) | Chan(v, bm));
            }
        } else return null;
        var bmp = new Bitmap(w, h, PixelFormat.Format32bppArgb);
        var bd = bmp.LockBits(new Rectangle(0, 0, w, h), ImageLockMode.WriteOnly, PixelFormat.Format32bppArgb);
        for (int y = 0; y < h; y++) Marshal.Copy(px, y * w, bd.Scan0 + y * bd.Stride, w);
        bmp.UnlockBits(bd);
        return bmp;
    }
    static void Rgb565(int c, out int r, out int g, out int b) {
        r = (c >> 11) & 31; g = (c >> 5) & 63; b = c & 31;
        r = (r << 3) | (r >> 2); g = (g << 2) | (g >> 4); b = (b << 3) | (b >> 2);
    }
    static uint Chan(uint v, uint mask) {
        if (mask == 0) return 0;
        int sh = 0; while (((mask >> sh) & 1) == 0) sh++;
        uint max = mask >> sh;
        return (uint)(((v & mask) >> sh) * 255 / max);
    }

    // ---------- .lang lookups: "WizardPets_00000187" -> Locale/<lang>/WizardPets.lang, key 00000187.
    // Files are UTF-16: a header line, then triplets of key, comment, value. Missing file -> en-US.
    class Lang {
        FileStream fs; Dictionary<string, WadEntry> wad; string lang;
        Dictionary<string, Dictionary<string, string>> files = new Dictionary<string, Dictionary<string, string>>(StringComparer.OrdinalIgnoreCase);
        public Lang(FileStream fs, Dictionary<string, WadEntry> wad, string lang) { this.fs = fs; this.wad = wad; this.lang = lang; }
        public string Get(string key) {
            if (string.IsNullOrEmpty(key)) return null;
            int u = key.IndexOf('_');
            if (u <= 0) return null;
            string file = key.Substring(0, u);
            Dictionary<string, string> t;
            if (!files.TryGetValue(file, out t)) { t = Load(file); files[file] = t; }
            string v;
            if (t == null || !t.TryGetValue(key.Substring(u + 1), out v)) return null;
            v = System.Text.RegularExpressions.Regex.Replace(v, "<[^>]*>", "").Trim(); // drop markup such as <scale;0.75>
            return v == "" ? null : v;
        }
        Dictionary<string, string> Load(string file) {
            WadEntry e;
            if (!wad.TryGetValue("Locale/" + lang + "/" + file + ".lang", out e) && !wad.TryGetValue("Locale/en-US/" + file + ".lang", out e)) return null;
            string[] l = Encoding.Unicode.GetString(Read(fs, e)).TrimStart((char)0xFEFF).Replace("\r", "").Split('\n');
            var t = new Dictionary<string, string>();
            for (int i = 1; i + 2 < l.Length; i += 3) t[l[i]] = l[i + 2];
            return t;
        }
    }

    // ---------- output
    static string Unique(string name, HashSet<string> used) {
        string n = name;
        for (int k = 2; used.Contains(n); k++) n = name + " (" + k + ")";
        used.Add(n);
        return n;
    }
    static string Clean(string s) { return s == null ? "" : s.Replace('\t', ' ').Replace('\r', ' ').Replace('\n', ' ').Trim(); }
    static string Num(decimal d) { return d.ToString("0.##########", CultureInfo.InvariantCulture); }
    static string Stem(string path) { return Path.GetFileNameWithoutExtension(path); }
    static string Squash(string s) { return System.Text.RegularExpressions.Regex.Replace(s, "[^A-Za-z0-9]", "").ToLowerInvariant(); }

    // Pets sharing a display name: rows equal in every column but the template merge (first kept); of the rest,
    // the template whose file name contains the name keeps it (else the first), the others become "Name (2)"... in wad order.
    static List<string[]> NamePets(List<string[]> rows, TextWriter log) {
        var groups = new Dictionary<string, List<string[]>>(StringComparer.OrdinalIgnoreCase);
        var kept = new List<string[]>();
        int merged = 0;
        foreach (var r in rows) {
            List<string[]> g;
            if (!groups.TryGetValue(r[0], out g)) { g = new List<string[]>(); groups[r[0]] = g; }
            bool same = false;
            foreach (var x in g) if (string.Join("\t", x, 2, x.Length - 2) == string.Join("\t", r, 2, r.Length - 2)) same = true;
            if (same) { merged++; continue; }
            g.Add(r); kept.Add(r);
        }
        var used = new HashSet<string>(groups.Keys, StringComparer.OrdinalIgnoreCase);
        foreach (var g in groups.Values) {
            if (g.Count < 2) continue;
            string[] holder = g[0];
            foreach (var r in g) if (Squash(r[1]).Contains(Squash(r[0]))) { holder = r; break; }
            foreach (var r in g) if (r != holder) r[0] = Unique(r[0], used);
        }
        log.WriteLine("pets: " + merged + " exact duplicates merged");
        return kept;
    }

    static void Replace(string tmp, string dest) {
        if (File.Exists(dest)) File.Replace(tmp, dest, null); else File.Move(tmp, dest);
    }
    static void WriteAtomic(string path, string text, Encoding enc) {
        File.WriteAllText(path + ".tmp", text, enc);
        Replace(path + ".tmp", path);
    }
    static int WriteTsv(string dir, string file, string header, List<string[]> rows) {
        var sb = new StringBuilder(header.Replace(",", "\t") + "\r\n");
        foreach (var r in rows) {
            for (int i = 0; i < r.Length; i++) { if (i > 0) sb.Append('\t'); sb.Append(Clean(r[i])); }
            sb.Append("\r\n");
        }
        WriteAtomic(Path.Combine(dir, file), sb.ToString(), new UTF8Encoding(true));
        return rows.Count;
    }
    static string StampLine(string path) {
        var f = new FileInfo(path);
        if (!f.Exists) return f.Name + "|missing|";
        return f.Name + "|" + f.Length + "|" + f.LastWriteTime.ToString("yyyyMMddHHmmss", CultureInfo.InvariantCulture);
    }
    // stamp.txt: the given wad lines as they are (Wiz Pal's clock), else the helper's own, then helper|2 (2: digits.tsv).
    public static string StampText(string given, string rootWad, string sharedWad) {
        string wads = string.IsNullOrEmpty(given) ? StampLine(rootWad) + "\r\n" + StampLine(sharedWad) : given;
        return wads + "\r\nhelper|2\r\n";
    }

    // The digits 0-9 (glyph IDs 48-57) of WizardFancy, the font of the HUD's health, mana and energy numbers: alpha > 128
    // as 0/1 rows trimmed to the ink, joined with "|", unscaled (Wiz Pal scales them). Pages are DDS_A8: a 128-byte
    // header, then Width*Height alpha bytes. null, with a log line, when the font isn't there as expected.
    public static List<string[]> FontDigits(FileStream fs, Dictionary<string, WadEntry> wad, TextWriter log) {
        try {
            WadEntry e;
            if (!wad.TryGetValue("Fonts/WizardFancy.xml", out e)) throw new BuildError("Fonts/WizardFancy.xml not found");
            string xml = Encoding.UTF8.GetString(Read(fs, e));
            var pages = System.Text.RegularExpressions.Regex.Matches(xml, @"<Page\b[^>]*>");
            var px = new Dictionary<int, byte[]>();
            var rows = new string[10];
            foreach (System.Text.RegularExpressions.Match m in System.Text.RegularExpressions.Regex.Matches(xml, @"<Glyph\b[^>]*>")) {
                int d = AttrInt(m.Value, "ID") - 48, page = AttrInt(m.Value, "Page");
                if (d < 0 || d > 9 || rows[d] != null) continue;
                if (page < 0 || page >= pages.Count) throw new BuildError("digit " + d + " is on a page that isn't listed");
                string pt = pages[page].Value;
                int w = AttrInt(pt, "Width"), h = AttrInt(pt, "Height");
                byte[] b;
                if (!px.TryGetValue(page, out b)) {
                    WadEntry pe;
                    if (!wad.TryGetValue("Fonts/" + Attr(pt, "FileName"), out pe)) throw new BuildError("font page " + Attr(pt, "FileName") + " not found");
                    b = Read(fs, pe);
                    if (w <= 0 || h <= 0 || b.Length < 128 + w * h || BitConverter.ToInt32(b, 12) != h || BitConverter.ToInt32(b, 16) != w || BitConverter.ToInt32(b, 88) != 8)
                        throw new BuildError("font page " + page + " isn't an 8-bit " + w + "x" + h + " DDS");
                    px[page] = b;
                }
                int l = Math.Max(0, AttrInt(m.Value, "Left")), r = Math.Min(w - 1, AttrInt(m.Value, "Right"));
                int t = Math.Max(0, AttrInt(m.Value, "Top")), bo = Math.Min(h - 1, AttrInt(m.Value, "Bottom"));
                int x0 = int.MaxValue, x1 = -1, y0 = int.MaxValue, y1 = -1;
                for (int y = t; y <= bo; y++)
                    for (int x = l; x <= r; x++)
                        if (b[128 + y * w + x] > 128) { x0 = Math.Min(x0, x); x1 = Math.Max(x1, x); y0 = Math.Min(y0, y); y1 = Math.Max(y1, y); }
                if (x1 < 0) throw new BuildError("digit " + d + " has no ink");
                var sb = new StringBuilder();
                for (int y = y0; y <= y1; y++) {
                    if (y > y0) sb.Append('|');
                    for (int x = x0; x <= x1; x++) sb.Append(b[128 + y * w + x] > 128 ? '1' : '0');
                }
                rows[d] = sb.ToString();
            }
            var list = new List<string[]>();
            for (int i = 0; i < 10; i++) {
                if (rows[i] == null) throw new BuildError("digit " + i + " isn't in the font");
                list.Add(new[] { i.ToString(), rows[i] });
            }
            return list;
        } catch (Exception ex) {
            log.WriteLine("digits: " + ex.Message + "; no digits.tsv, so the energy is typed");
            return null;
        }
    }
    static string Attr(string tag, string name) {
        var m = System.Text.RegularExpressions.Regex.Match(tag, @"\b" + name + "=\"([^\"]*)\"");
        return m.Success ? m.Groups[1].Value : null;
    }
    static int AttrInt(string tag, string name) { int v; return int.TryParse(Attr(tag, name), out v) ? v : -1; }

    // ---------- build
    public static void Build(string game, string outDir, string lang, TextWriter log, string stampGiven = null) {
        var t0 = DateTime.Now;
        string gd = Path.Combine(game, "Data", "GameData");
        string rootWad = Path.Combine(gd, "Root.wad"), sharedWad = Path.Combine(gd, "_Shared-WorldData.wad");
        if (!File.Exists(rootWad)) throw new BuildError("Couldn't find the game's Root.wad in " + game + ".");
        Directory.CreateDirectory(outDir);
        foreach (var f in new[] { "stamp.txt", "error.txt" }) File.Delete(Path.Combine(outDir, f));
        if (string.IsNullOrEmpty(lang)) lang = "en-US";
        // Taken before reading, so a patch that lands mid-build leaves the cache stale rather than wrongly fresh.
        string stamp = StampText(stampGiven, rootWad, sharedWad);

        using (var fs = Open(rootWad)) {
            var entries = ReadIndex(fs);
            var wad = new Dictionary<string, WadEntry>(StringComparer.OrdinalIgnoreCase);
            foreach (var e in entries) if (!wad.ContainsKey(e.Name)) wad[e.Name] = e;
            var L = new Lang(fs, wad, lang);
            int bad = 0;

            // Talent effects: effect name -> object with the formula fields.
            WadEntry fx;
            if (!wad.TryGetValue("GameEffectData/PetTalentEffects.xml", out fx)) throw new BuildError("Couldn't find the pet talent effects in the game files.");
            var effects = new Dictionary<string, Dictionary<uint, object>>();
            var effObjs = new List<Dictionary<uint, object>>();
            Having(ParseBind(Read(fs, fx)), H_EFFECTNAME, effObjs);
            foreach (var o in effObjs) { string n = Str(o[H_EFFECTNAME]); if (n != null && !effects.ContainsKey(n)) effects[n] = o; }

            // Talents: one row per display name (the first template in wad order). Templates that share a name
            // ("-Locked" copies) have matched so far; if their formulas ever differ, the formula is dropped.
            var talRows = new List<string[]>();
            var talName = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase); // template name -> display name
            var talAt = new Dictionary<string, int>(StringComparer.OrdinalIgnoreCase);       // display name -> row
            foreach (var e in entries) {
                if (!e.Name.StartsWith("TalentData/", StringComparison.OrdinalIgnoreCase) || !e.Name.EndsWith(".xml", StringComparison.OrdinalIgnoreCase)) continue;
                Dictionary<uint, object> o;
                try { o = ParseBind(Read(fs, e)); } catch (BuildError) { bad++; continue; }
                string tn = Str(Find(o, H_TALENTNAME)), dn = L.Get(Str(Find(o, H_DISPLAYNAME)));
                if (tn == null || dn == null || talName.ContainsKey(tn)) continue;
                string name = Clean(dn).Replace(",", ""); // pets.tsv joins talent names with commas
                talName[tn] = name;
                string eff = Str(Find(o, H_EFFECTNAME)) ?? "";
                string s1 = "", s2 = "", s3 = "", mod = "", kind = "", school = "", per = "", unit = "";
                Dictionary<uint, object> ef;
                if (effects.TryGetValue(eff, out ef) && !string.IsNullOrEmpty(Str(Find(ef, H_PRIMARY1)))) {
                    s1 = Str(Find(ef, H_PRIMARY1)); s2 = Str(Find(ef, H_PRIMARY2)) ?? ""; s3 = Str(Find(ef, H_SECONDARY)) ?? "";
                    float? m = Float(Find(ef, H_SECONDARYMOD));
                    mod = m.HasValue ? Num((decimal)m.Value) : "";
                    string sc = Str(Find(ef, H_SCHOOL));
                    school = (Int(Find(ef, H_BUFFALL)) == 1 || string.IsNullOrEmpty(sc)) ? "All" : sc;
                    int hits = 0;
                    foreach (var bf in BonusFields) {
                        float? v = Float(Find(ef, (uint)bf[0]));
                        if (!v.HasValue || v.Value == 0) continue;
                        hits++; kind = (string)bf[1];
                        int scale = (int)bf[2];
                        per = scale == 0 ? "" : Num((decimal)v.Value * scale); // (decimal)float keeps 7 significant digits
                        unit = scale == 0 ? "" : scale == 100 ? "pct" : "flat";
                    }
                    if (hits != 1 || mod == "") { kind = "other"; per = ""; unit = ""; } // none or several bonuses: don't guess
                } else {
                    kind = (tn.IndexOf("MayCast", StringComparison.OrdinalIgnoreCase) >= 0 || eff == "ProvideCombatTrigger") ? "maycast" : "other";
                }
                var row = new[] { name, tn, eff, s1, s2, s3, mod, kind, school, per, unit };
                int at;
                if (!talAt.TryGetValue(name, out at)) { talAt[name] = talRows.Count; talRows.Add(row); continue; }
                var old = talRows[at];
                if ((old[9] != "" || per != "") && string.Join("|", old, 3, 8) != string.Join("|", row, 3, 8)) {
                    log.WriteLine("talent '" + name + "': " + old[1] + " and " + tn + " have different formulas; no formula written");
                    for (int i = 3; i < 11; i++) old[i] = "";
                    old[7] = "other";
                }
            }

            // Pets
            var petRows = new List<string[]>();
            var levelTables = new Dictionary<string, int>(); // "125,250,...": how many pets use it
            int noPet = 0, badWow = 0, noHatch = 0, noName = 0, lostTalents = 0;
            foreach (var e in entries) {
                if (!e.Name.StartsWith("ObjectData/Pets/", StringComparison.OrdinalIgnoreCase) || !e.Name.EndsWith(".xml", StringComparison.OrdinalIgnoreCase)) continue;
                Dictionary<uint, object> o;
                try { o = ParseBind(Read(fs, e)); } catch (BuildError) { bad++; continue; }
                long? wow = Int(Find(o, H_WOW)), excl = Int(Find(o, H_EXCLUSIVE));
                if (!wow.HasValue || !excl.HasValue) { noPet++; continue; }
                if (wow.Value > 10) { badWow++; log.WriteLine("skipped " + Stem(e.Name) + ": Wow Factor " + wow.Value + " is outside 0-10"); continue; }
                string hatch = Str(Find(o, H_HATCHRATE));
                if (ParseDuration(hatch) <= 0) { noHatch++; continue; }
                string dn = L.Get(Str(Find(o, H_DISPLAYNAME)));
                if (dn == null) { noName++; continue; }
                var lists = new List<string>[] { StrList(Find(o, H_TALENTS)), StrList(Find(o, H_DERBYTALENTS)) };
                var shown = new string[2];
                for (int i = 0; i < 2; i++) {
                    var names = new List<string>();
                    if (lists[i] != null) foreach (var t in lists[i]) { string n; if (talName.TryGetValue(t, out n)) names.Add(n); else lostTalents++; }
                    shown[i] = string.Join(",", names);
                }
                var lv = new List<Dictionary<uint, object>>();
                Having(o, H_REQUIREDXP, lv);
                var xp = new string[7];
                foreach (var l in lv) { long? i = Int(Find(l, H_LEVEL)), x = Int(l[H_REQUIREDXP]); if (i >= 1 && i <= 7 && x.HasValue) xp[i.Value - 1] = x.Value.ToString(); }
                if (Array.IndexOf(xp, null) < 0) { string k = string.Join(",", xp); int c; levelTables.TryGetValue(k, out c); levelTables[k] = c + 1; }
                petRows.Add(new[] { Clean(dn), Stem(e.Name), wow.Value.ToString(), excl.Value != 0 ? "1" : "0",
                    Str(Find(o, H_SCHOOL)) ?? "", L.Get(Str(Find(o, H_EGGNAME))) ?? "", hatch, shown[0], shown[1] });
            }
            petRows = NamePets(petRows, log);
            log.WriteLine("pets skipped: " + noPet + " not a pet, " + badWow + " bad Wow Factor, " + noHatch + " no hatch time, " + noName + " no name; " + lostTalents + " talent names not found");

            // Plants: follow each *_Seed template's next-stage chain.
            var plants = new Dictionary<long, string[]>(); // template id -> stem, display key, next id, rate
            var seeds = new List<long>();
            foreach (var e in entries) {
                if (!e.Name.StartsWith("ObjectData/Housing/Gardening/Plants/", StringComparison.OrdinalIgnoreCase) || !e.Name.EndsWith(".xml", StringComparison.OrdinalIgnoreCase)) continue;
                Dictionary<uint, object> o;
                try { o = ParseBind(Read(fs, e)); } catch (BuildError) { bad++; continue; }
                long? id = Int(Find(o, H_TEMPLATEID)), nx = Int(Find(o, H_NEXTSTAGEID));
                if (!id.HasValue || !nx.HasValue || plants.ContainsKey(id.Value)) continue;
                plants[id.Value] = new[] { Stem(e.Name), Str(Find(o, H_DISPLAYNAME)), nx.Value.ToString(), Str(Find(o, H_NEXTSTAGERATE)) };
                if (Stem(e.Name).EndsWith("_Seed", StringComparison.OrdinalIgnoreCase)) seeds.Add(id.Value);
            }
            var plantRows = new List<string[]>();
            var usedPlant = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
            foreach (long seed in seeds) {
                string pn = L.Get(plants[seed][1]);
                if (pn == null) continue;
                var chain = new List<string[]>();
                var seen = new HashSet<long>();
                for (long cur = seed; plants.ContainsKey(cur) && seen.Add(cur); cur = long.Parse(plants[cur][2])) chain.Add(plants[cur]);
                pn = Unique(Clean(pn), usedPlant);
                for (int i = 0; i < chain.Count; i++) {
                    if (chain[i][2] == "0") break; // last stage (Elder): nothing follows
                    long secs = ParseDuration(chain[i][3]);
                    if (secs <= 0) { log.WriteLine("skipped plant stage " + chain[i][0] + ": time '" + chain[i][3] + "'"); continue; }
                    string stage = chain.Count == 5 && i < PlantStages.Length ? PlantStages[i] : "Stage " + (i + 1);
                    plantRows.Add(new[] { pn, stage, secs.ToString() });
                }
            }

            // Levels: the XP table most pets use. xp = XP needed at that level to reach the next (0 at Ultra).
            var levelRows = new List<string[]>();
            string common = null;
            foreach (var kv in levelTables) if (common == null || kv.Value > levelTables[common]) common = kv.Key;
            if (common != null) {
                string[] xs = common.Split(',');
                for (int i = 1; i <= 7; i++) levelRows.Add(new[] { i.ToString(), L.Get("PetGames_PetLevel" + i) ?? LevelNames[i - 1], xs[i - 1] });
            }

            if (petRows.Count == 0 || talRows.Count == 0 || plantRows.Count == 0 || levelRows.Count != 7)
                throw new BuildError("Couldn't read the pet data from the game files; the format may have changed.");
            if (bad > 0) log.WriteLine(bad + " data files couldn't be decoded and were skipped");
            log.WriteLine("pets.tsv: " + WriteTsv(outDir, "pets.tsv", "name,template,wow,exclusive,school,egg,hatch,talents,derby", petRows) + " rows");
            log.WriteLine("talents.tsv: " + WriteTsv(outDir, "talents.tsv", "name,template,effect,stat1,stat2,stat3,mod,kind,school,perpoint,unit", talRows) + " rows");
            log.WriteLine("plants.tsv: " + WriteTsv(outDir, "plants.tsv", "plant,stage,seconds", plantRows) + " rows");
            log.WriteLine("levels.tsv: " + WriteTsv(outDir, "levels.tsv", "index,name,xp", levelRows) + " rows");
            // Not fatal: without the font Wiz Pal asks for the energy instead of reading the globe.
            var digits = FontDigits(fs, wad, log);
            if (digits == null) File.Delete(Path.Combine(outDir, "digits.tsv"));
            else log.WriteLine("digits.tsv: " + WriteTsv(outDir, "digits.tsv", "digit,rows", digits) + " rows");
        }

        // Icons: search _Shared-WorldData.wad, then Root.wad; when a name is in several places take the largest.
        string iconDir = Path.Combine(outDir, "icons");
        Directory.CreateDirectory(iconDir);
        var best = new Dictionary<string, KeyValuePair<string, WadEntry>>(StringComparer.OrdinalIgnoreCase);
        var want = new HashSet<string>(Icons, StringComparer.OrdinalIgnoreCase);
        foreach (string w in new[] { sharedWad, rootWad }) {
            if (!File.Exists(w)) continue;
            foreach (var e in ReadWad(w)) {
                if (!e.Name.EndsWith(".dds", StringComparison.OrdinalIgnoreCase)) continue;
                string stem = Stem(e.Name);
                if (!want.Contains(stem) && !stem.StartsWith("Art_School_", StringComparison.OrdinalIgnoreCase)) continue;
                KeyValuePair<string, WadEntry> cur;
                if (!best.TryGetValue(stem, out cur) || e.Size > cur.Value.Size) best[stem] = new KeyValuePair<string, WadEntry>(w, e);
            }
        }
        foreach (string n in Icons) if (!best.ContainsKey(n)) log.WriteLine("icon not found: " + n);
        int icons = 0;
        foreach (var kv in best) {
            Bitmap bmp;
            using (var fs = Open(kv.Value.Key)) bmp = Dds(Read(fs, kv.Value.Value));
            if (bmp == null) { log.WriteLine("icon skipped (unsupported DDS format): " + kv.Value.Value.Name); continue; }
            string dest = Path.Combine(iconDir, Stem(kv.Value.Value.Name) + ".png");
            using (bmp) bmp.Save(dest + ".tmp", ImageFormat.Png);
            Replace(dest + ".tmp", dest);
            icons++;
        }
        log.WriteLine("icons: " + icons + " written");

        WriteAtomic(Path.Combine(outDir, "stamp.txt"), stamp, new UTF8Encoding(false));
        log.WriteLine("done in " + (int)(DateTime.Now - t0).TotalSeconds + " s");
    }
}
'@

# ocr runs before the C# below is compiled: it doesn't need it, and the compile costs a second.
# Each region is cropped, scaled (HighQualityBicubic), padded on a white canvas three times its size and read by
# Windows.Media.Ocr; all regions and scales in this one process.
if ($Command -eq 'ocr') {
    $img = $null; $full = $null
    $tmp = Join-Path ([IO.Path]::GetTempPath()) "wizpal_ocr_$PID.png"
    try {
        if (-not $Png -or -not $Regions -or -not $Out) { throw 'ocr needs -Png, -Regions and -Out.' }
        $list = @(foreach ($r in $Regions -split ';') {
            if ($r -notmatch '^\s*([^:\t]+):(\d+),(\d+),(\d+),(\d+)(?::(dark|ink|badge))?\s*$') { throw "Bad region '$r'." }
            , @($Matches[1], [int]$Matches[2], [int]$Matches[3], [int]$Matches[4], [int]$Matches[5], "$($Matches[6])")
        })
        # BGRA bytes and row stride of a bitmap
        function Bytes($b) {
            $d = $b.LockBits((New-Object Drawing.Rectangle 0, 0, $b.Width, $b.Height), 'ReadOnly', 'Format32bppArgb')
            $a = New-Object byte[] ($d.Stride * $b.Height)
            [Runtime.InteropServices.Marshal]::Copy($d.Scan0, $a, 0, $a.Length); $b.UnlockBits($d)
            @{ B = $a; S = $d.Stride }
        }
        # The star of Wow badge icon $file (columns 21-43: the part drawn on the pet portrait) shrunk to w x h by
        # area averaging with alpha-weighted colour: [r, g, b, alpha] per pixel, row by row.
        function Star($file, $w, $h) {
            $b = New-Object Drawing.Bitmap $file; $p = Bytes $b; $b.Dispose()
            $sw = 23; $sh = 32; $fx = $sw / $w; $fy = $sh / $h
            $o = New-Object double[] ($w * $h * 4)
            for ($dy = 0; $dy -lt $h; $dy++) {
                $ya = $dy * $fy; $yb = [Math]::Min($sh, ($dy + 1) * $fy)
                for ($dx = 0; $dx -lt $w; $dx++) {
                    $xa = $dx * $fx; $xb = [Math]::Min($sw, ($dx + 1) * $fx); $cr = 0; $cg = 0; $cb = 0; $ca = 0
                    for ($sy = [Math]::Floor($ya); $sy -lt $yb; $sy++) {
                        $wy = [Math]::Min($yb, $sy + 1) - [Math]::Max($ya, $sy)
                        for ($sx = [Math]::Floor($xa); $sx -lt $xb; $sx++) {
                            $i = $sy * $p.S + (21 + $sx) * 4
                            $al = $p.B[$i + 3] * $wy * ([Math]::Min($xb, $sx + 1) - [Math]::Max($xa, $sx))
                            $cr += $p.B[$i + 2] * $al; $cg += $p.B[$i + 1] * $al; $cb += $p.B[$i] * $al; $ca += $al
                        }
                    }
                    $j = ($dy * $w + $dx) * 4
                    if ($ca -gt 0) { $o[$j] = $cr / $ca; $o[$j + 1] = $cg / $ca; $o[$j + 2] = $cb / $ca }
                    $o[$j + 3] = $ca / ($fx * $fy)
                }
            }
            , $o
        }
        $inv = [Globalization.CultureInfo]::InvariantCulture
        Add-Type -AssemblyName System.Drawing, System.Runtime.WindowsRuntime
        $null = [Windows.Media.Ocr.OcrEngine, Windows.Foundation, ContentType = WindowsRuntime]
        $null = [Windows.Graphics.Imaging.BitmapDecoder, Windows.Foundation, ContentType = WindowsRuntime]
        $null = [Windows.Storage.StorageFile, Windows.Storage, ContentType = WindowsRuntime]
        $asTask = [System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object { $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 -and $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1' } | Select-Object -First 1
        function Await($op, $t) { $task = $asTask.MakeGenericMethod($t).Invoke($null, @($op)); $task.Wait(); $task.Result }
        $eng = [Windows.Media.Ocr.OcrEngine]::TryCreateFromUserProfileLanguages()
        if (-not $eng) { throw 'Windows OCR is not available for your language.' }
        $img = [Drawing.Image]::FromFile([IO.Path]::GetFullPath($Png))
        $full = New-Object Drawing.Bitmap $img
        $px = Bytes $full
        $lines = New-Object Collections.Generic.List[string]
        foreach ($r in $list) {
            if ($r[1] + $r[3] -gt $full.Width -or $r[2] + $r[4] -gt $full.Height) { throw "Region '$($r[0])' is outside the picture." }
            if ($r[5] -eq 'ink') { # [dark, yellow]: pixel count, first and last column
                $n = @(0, 0); $x0 = @(-1, -1); $x1 = @(-1, -1)
                for ($x = 0; $x -lt $r[3]; $x++) {
                    for ($y = 0; $y -lt $r[4]; $y++) {
                        $i = ($r[2] + $y) * $px.S + ($r[1] + $x) * 4
                        $k = if (299 * $px.B[$i + 2] + 587 * $px.B[$i + 1] + 114 * $px.B[$i] -lt 90000) { 0 } elseif ($px.B[$i + 2] -gt 150 -and $px.B[$i + 1] -gt 130 -and $px.B[$i] -lt 110) { 1 } else { continue }
                        $n[$k]++; if ($x0[$k] -lt 0) { $x0[$k] = $x }; $x1[$k] = $x
                    }
                }
                $lines.Add($r[0] + "`tink`t" + (@(0, 1 | ForEach-Object { "$(if ($n[$_]) { $x1[$_] - $x0[$_] + 1 } else { 0 }) $($n[$_])" }) -join ' '))
                continue
            }
            if ($r[5] -eq 'badge') {
                $files = @(1..10 | ForEach-Object { if ($Icons) { Join-Path $Icons ('Button_Pet_WOW_Frame_{0:D2}.png' -f $_) } })
                if ($files.Count -lt 10 -or @($files | Where-Object { -not (Test-Path -LiteralPath $_) }).Count) { $lines.Add($r[0] + "`tbadge`t"); continue }
                $sc = foreach ($k in 0..9) {
                    $t = Star $files[$k] $r[3] $r[4]; $sum = 0; $cnt = 0
                    for ($y = 0; $y -lt $r[4]; $y++) {
                        for ($x = 0; $x -lt $r[3]; $x++) {
                            $j = ($y * $r[3] + $x) * 4
                            if ($t[$j + 3] -le 220) { continue }
                            $i = ($r[2] + $y) * $px.S + ($r[1] + $x) * 4
                            $sum += ([Math]::Abs($px.B[$i + 2] - $t[$j]) + [Math]::Abs($px.B[$i + 1] - $t[$j + 1]) + [Math]::Abs($px.B[$i] - $t[$j + 2])) / 3; $cnt++
                        }
                    }
                    [pscustomobject]@{ N = $k + 1; S = $(if ($cnt) { $sum / $cnt } else { 999 }) }
                }
                $sc = @($sc | Sort-Object S)
                $lines.Add($r[0] + "`tbadge`t" + $sc[0].N + ' ' + $sc[0].S.ToString('F1', $inv) + ' ' + $sc[1].S.ToString('F1', $inv))
                continue
            }
            $from = $img; $at = New-Object Drawing.Rectangle $r[1], $r[2], $r[3], $r[4]
            if ($r[5] -eq 'dark') { # thresholded copy with a 2-pixel margin, so scaling still sees the neighbours
                $mx = [Math]::Max(0, $r[1] - 2); $my = [Math]::Max(0, $r[2] - 2)
                $mw = [Math]::Min($full.Width, $r[1] + $r[3] + 2) - $mx; $mh = [Math]::Min($full.Height, $r[2] + $r[4] + 2) - $my
                $from = New-Object Drawing.Bitmap $mw, $mh, ([Drawing.Imaging.PixelFormat]::Format32bppArgb)
                $d = $from.LockBits((New-Object Drawing.Rectangle 0, 0, $mw, $mh), 'WriteOnly', 'Format32bppArgb')
                $a = New-Object byte[] ($d.Stride * $mh)
                for ($y = 0; $y -lt $mh; $y++) {
                    for ($x = 0; $x -lt $mw; $x++) {
                        $i = ($my + $y) * $px.S + ($mx + $x) * 4; $j = $y * $d.Stride + $x * 4
                        $v = if (299 * $px.B[$i + 2] + 587 * $px.B[$i + 1] + 114 * $px.B[$i] -lt 90000) { 0 } else { 255 }
                        $a[$j] = $v; $a[$j + 1] = $v; $a[$j + 2] = $v; $a[$j + 3] = 255
                    }
                }
                [Runtime.InteropServices.Marshal]::Copy($a, 0, $d.Scan0, $a.Length); $from.UnlockBits($d)
                $at = New-Object Drawing.Rectangle ($r[1] - $mx), ($r[2] - $my), $r[3], $r[4]
            }
            foreach ($s in 2, 3, 4) {
                $w = $r[3] * $s; $h = $r[4] * $s
                $crop = New-Object Drawing.Bitmap $w, $h
                $g = [Drawing.Graphics]::FromImage($crop); $g.InterpolationMode = 'HighQualityBicubic'
                $g.DrawImage($from, (New-Object Drawing.Rectangle 0, 0, $w, $h), $at, 'Pixel'); $g.Dispose()
                $pad = New-Object Drawing.Bitmap ($w * 3), ($h * 3)
                $g = [Drawing.Graphics]::FromImage($pad); $g.Clear([Drawing.Color]::White); $g.DrawImage($crop, $w, $h); $g.Dispose()
                $pad.Save($tmp, [Drawing.Imaging.ImageFormat]::Png); $pad.Dispose(); $crop.Dispose()
                $file = Await ([Windows.Storage.StorageFile]::GetFileFromPathAsync($tmp)) ([Windows.Storage.StorageFile])
                $stream = Await ($file.OpenAsync([Windows.Storage.FileAccessMode]::Read)) ([Windows.Storage.Streams.IRandomAccessStream])
                try {
                    $dec = Await ([Windows.Graphics.Imaging.BitmapDecoder]::CreateAsync($stream)) ([Windows.Graphics.Imaging.BitmapDecoder])
                    $bmp = Await ($dec.GetSoftwareBitmapAsync()) ([Windows.Graphics.Imaging.SoftwareBitmap])
                    $res = Await ($eng.RecognizeAsync($bmp)) ([Windows.Media.Ocr.OcrResult])
                } finally { $stream.Dispose() }
                $lines.Add($r[0] + "`t" + $s + "`t" + ($res.Text -replace '[\t\r\n]', ' '))
            }
            if ($from -ne $img) { $from.Dispose() }
        }
        [IO.File]::WriteAllLines($Out, $lines, (New-Object Text.UTF8Encoding $true))
        exit 0
    } catch {
        $e = $_.Exception
        while ($e.InnerException) { $e = $e.InnerException }
        [Console]::Error.WriteLine("ocr failed: " + $e.Message)
        exit 1
    } finally {
        if ($full) { $full.Dispose() }
        if ($img) { $img.Dispose() }
        Remove-Item $tmp -ErrorAction SilentlyContinue
    }
}

if (-not ('WizData' -as [type])) { Add-Type -TypeDefinition $src -ReferencedAssemblies System.Drawing }
if ($MyInvocation.InvocationName -eq '.') { return }

if ($Command -eq 'build') {
    if (-not $Out) { [Console]::Error.WriteLine('build needs -Out <cache dir>.'); exit 1 }
    try {
        if (-not $Game) { throw (New-Object BuildError 'No game folder was given.') }
        [WizData]::Build($Game, $Out, $Lang, [Console]::Out, $Stamp)
        exit 0
    } catch {
        $e = $_.Exception
        while ($e.InnerException) { $e = $e.InnerException }
        $msg = if ($e -is [BuildError]) { $e.Message } else { "Couldn't read the game files ($($e.Message.Trim().TrimEnd('.')))." }
        try { New-Item -ItemType Directory -Force $Out | Out-Null; [IO.File]::WriteAllText((Join-Path $Out 'error.txt'), $msg) } catch { }
        [Console]::Error.WriteLine($msg)
        exit 1
    }
}
[Console]::Error.WriteLine("Unknown command '$Command'. Use: WizPalHelper.ps1 build -Game <install root> -Out <cache dir> [-Lang en-US], or ocr -Png <file> -Regions <list> -Out <file>")
exit 2
