using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;

namespace LimpezaPC {
    [StructLayout(LayoutKind.Sequential)]
    public struct PROPERTYKEY { public Guid fmtid; public uint pid; public PROPERTYKEY(Guid g, uint p) { fmtid = g; pid = p; } }

    [ComImport, Guid("a1567595-4c2f-4574-a6fa-ecef917b9a40"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IPortableDeviceManager {
        void GetDevices([In, Out, MarshalAs(UnmanagedType.LPArray)] IntPtr[] ids, ref uint count);
        void RefreshDeviceList();
        void GetDeviceFriendlyName([MarshalAs(UnmanagedType.LPWStr)] string id, [Out, MarshalAs(UnmanagedType.LPArray)] char[] name, ref uint len);
    }

    [ComImport, Guid("6848f6f2-3155-4f86-b6f5-263eeeab3143"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IPortableDeviceValues {
        void GetCount(ref uint c);
        void GetAt(uint i, IntPtr key, IntPtr value);
        void SetValue(ref PROPERTYKEY key, IntPtr value);
        void GetValue(ref PROPERTYKEY key, IntPtr value);
        void SetStringValue(ref PROPERTYKEY key, [MarshalAs(UnmanagedType.LPWStr)] string v);
        void GetStringValue(ref PROPERTYKEY key, out IntPtr v);
        void SetUnsignedIntegerValue(ref PROPERTYKEY key, uint v);
        void GetUnsignedIntegerValue(ref PROPERTYKEY key, out uint v);
        void SetSignedIntegerValue(ref PROPERTYKEY key, int v);
        void GetSignedIntegerValue(ref PROPERTYKEY key, out int v);
        void SetUnsignedLargeIntegerValue(ref PROPERTYKEY key, ulong v);
        void GetUnsignedLargeIntegerValue(ref PROPERTYKEY key, out ulong v);
        void SetSignedLargeIntegerValue(ref PROPERTYKEY key, long v);
        void GetSignedLargeIntegerValue(ref PROPERTYKEY key, out long v);
        void SetFloatValue(ref PROPERTYKEY key, float v);
        void GetFloatValue(ref PROPERTYKEY key, out float v);
        void SetErrorValue(ref PROPERTYKEY key, int v);
        void GetErrorValue(ref PROPERTYKEY key, out int v);
        void SetKeyValue(ref PROPERTYKEY key, ref PROPERTYKEY v);
        void GetKeyValue(ref PROPERTYKEY key, out PROPERTYKEY v);
        void SetBoolValue(ref PROPERTYKEY key, int v);
        void GetBoolValue(ref PROPERTYKEY key, out int v);
        void SetIUnknownValue(ref PROPERTYKEY key, [MarshalAs(UnmanagedType.IUnknown)] object v);
        void GetIUnknownValue(ref PROPERTYKEY key, [MarshalAs(UnmanagedType.IUnknown)] out object v);
        void SetGuidValue(ref PROPERTYKEY key, ref Guid v);
        void GetGuidValue(ref PROPERTYKEY key, out Guid v);
    }

    [ComImport, Guid("dada2357-e0ad-492e-98db-dd61c53ba353"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IPortableDeviceKeyCollection {
        void GetCount(ref uint c);
        void GetAt(uint i, ref PROPERTYKEY key);
        void Add(ref PROPERTYKEY key);
    }

    [ComImport, Guid("10ece955-cf41-4728-bfa0-41eedf1bbf19"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IEnumPortableDeviceObjectIDs {
        [PreserveSig] int Next(uint c, [Out, MarshalAs(UnmanagedType.LPArray, SizeParamIndex = 0)] IntPtr[] ids, out uint fetched);
    }

    [ComImport, Guid("7f6d695c-03df-4439-a809-59266beee3a6"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IPortableDeviceProperties {
        void GetSupportedProperties([MarshalAs(UnmanagedType.LPWStr)] string id, out IPortableDeviceKeyCollection keys);
        void GetPropertyAttributes([MarshalAs(UnmanagedType.LPWStr)] string id, ref PROPERTYKEY key, out IPortableDeviceValues attrs);
        void GetValues([MarshalAs(UnmanagedType.LPWStr)] string id, IPortableDeviceKeyCollection keys, out IPortableDeviceValues values);
    }

    [ComImport, Guid("89b2e422-4f1b-4316-bcef-a44afea83eb3"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IPortableDevicePropVariantCollection {
        void GetCount(ref uint c);
        void GetAt(uint i, IntPtr pv);
        void Add(IntPtr pv);
    }

    [ComImport, Guid("6a96ed84-7c73-4480-9938-bf5af477d426"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IPortableDeviceContent {
        void EnumObjects(uint flags, [MarshalAs(UnmanagedType.LPWStr)] string parent, IPortableDeviceValues filter, out IEnumPortableDeviceObjectIDs e);
        void Properties(out IPortableDeviceProperties p);
        void Cancel();
        void CreateObjectWithPropertiesOnly(IntPtr values, IntPtr id);
        void CreateObjectWithPropertiesAndData(IntPtr values, IntPtr stream, IntPtr size, IntPtr cookie);
        void Delete(uint options, IPortableDevicePropVariantCollection ids, IntPtr results);
    }

    [ComImport, Guid("625e2df8-6392-4cf0-9ad1-3cfa5f17775c"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IPortableDevice {
        void Open([MarshalAs(UnmanagedType.LPWStr)] string id, IPortableDeviceValues clientInfo);
        void SendCommand(uint flags, IPortableDeviceValues p, out IPortableDeviceValues r);
        void Content(out IPortableDeviceContent c);
        void Capabilities(out IntPtr caps);
        void Cancel();
        void Close();
    }

    [ComImport, Guid("6e3f2d79-4e07-48c4-8208-d8c2e5af4a99"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IPortableDeviceValuesCollection {
        void GetCount(ref uint c);
        void GetAt(uint i, out IPortableDeviceValues v);
        void Add(IPortableDeviceValues v);
        void Clear();
        void RemoveAt(uint i);
    }

    [ComImport, Guid("9deacb80-11e8-40e3-a9f3-f557986a7845"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    public interface IPortableDevicePropertiesBulkCallback {
        [PreserveSig] int OnStart(ref Guid ctx);
        [PreserveSig] int OnProgress(ref Guid ctx, [MarshalAs(UnmanagedType.Interface)] object results);
        [PreserveSig] int OnEnd(ref Guid ctx, int hr);
    }

    [ComImport, Guid("482b05c0-4056-44ed-9e0f-5e23b009da93"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IPortableDevicePropertiesBulk {
        void QueueGetValuesByObjectList(IntPtr ids, IPortableDeviceKeyCollection keys, IPortableDevicePropertiesBulkCallback cb, out Guid ctx);
        void QueueGetValuesByObjectFormat(ref Guid format, [MarshalAs(UnmanagedType.LPWStr)] string parent, uint depth, IPortableDeviceKeyCollection keys, IPortableDevicePropertiesBulkCallback cb, out Guid ctx);
        void QueueSetValuesByObjectList(IntPtr values, IPortableDevicePropertiesBulkCallback cb, out Guid ctx);
        void Start(ref Guid ctx);
        void Cancel(ref Guid ctx);
    }

    // recebe as respostas do pedido em lote
    [ComVisible(true), ClassInterface(ClassInterfaceType.None)]
    public class BulkSink : IPortableDevicePropertiesBulkCallback {
        public readonly List<object> Batches = new List<object>();
        public readonly System.Threading.ManualResetEvent Done = new System.Threading.ManualResetEvent(false);
        public int Result;
        public int OnStart(ref Guid ctx) { return 0; }
        public int OnProgress(ref Guid ctx, object results) { lock (Batches) Batches.Add(results); return 0; }
        public int OnEnd(ref Guid ctx, int hr) { Result = hr; Done.Set(); return 0; }
    }

    // Lê os tamanhos de todas as pastas do celular direto pela API de dispositivos portáteis (WPD)
    public class WpdReader : IDisposable {
        static readonly Guid OBJ = new Guid("EF6B490D-5CD8-437A-AFFC-DA8B60EE4A3C");
        static PROPERTYKEY K_NAME = new PROPERTYKEY(OBJ, 4);
        static PROPERTYKEY K_TYPE = new PROPERTYKEY(OBJ, 7);
        static PROPERTYKEY K_SIZE = new PROPERTYKEY(OBJ, 11);
        static PROPERTYKEY K_ORIG = new PROPERTYKEY(OBJ, 12);
        static PROPERTYKEY K_DMOD = new PROPERTYKEY(OBJ, 19);   // data de alteração
        DateTime infoDate;                                      // data lida pelo último Info()
        // data da última alteração de cada pasta/arquivo (para pastas: a mais recente de tudo dentro)
        public Dictionary<string, DateTime> Dates = new Dictionary<string, DateTime>(StringComparer.OrdinalIgnoreCase);
        static readonly Guid FOLDER = new Guid("27E2E392-A111-48E0-AB0C-E17705A05F85");
        static readonly Guid FUNC = new Guid("99ED0160-17FF-4C44-9D98-1D7A6F941921");

        IPortableDevice dev; IPortableDeviceContent content; IPortableDeviceProperties props; IPortableDeviceKeyCollection keys;
        public volatile string Current = "";
        public long Objects;

        static T Create<T>(string clsid) { return (T)Activator.CreateInstance(Type.GetTypeFromCLSID(new Guid(clsid))); }

        public static string FindDevice(string friendlyName) {
            IPortableDeviceManager m = Create<IPortableDeviceManager>("0af10cec-2ecd-4b92-9581-34f6ae0637f3");
            m.RefreshDeviceList();
            uint n = 0; m.GetDevices(null, ref n);
            if (n == 0) return null;
            IntPtr[] ids = new IntPtr[n]; m.GetDevices(ids, ref n);
            string found = null;
            for (int i = 0; i < n; i++) {
                string id = Marshal.PtrToStringUni(ids[i]); Marshal.FreeCoTaskMem(ids[i]);
                uint len = 0; m.GetDeviceFriendlyName(id, null, ref len);
                char[] b = new char[len]; m.GetDeviceFriendlyName(id, b, ref len);
                if (found == null && new string(b).TrimEnd('\0') == friendlyName) found = id;
            }
            return found;
        }

        public WpdReader(string deviceId) {
            dev = Create<IPortableDevice>("728a21c5-3d9e-48d7-9810-864848f0f404");
            IPortableDeviceValues ci = Create<IPortableDeviceValues>("0c15d503-d017-47ce-9016-7b3f978721cc");
            dev.Open(deviceId, ci);
            dev.Content(out content);
            content.Properties(out props);
            keys = Create<IPortableDeviceKeyCollection>("de2d022d-2480-43be-97f0-d1fa2cf98f4f");
            keys.Add(ref K_NAME); keys.Add(ref K_TYPE); keys.Add(ref K_SIZE); keys.Add(ref K_ORIG); keys.Add(ref K_DMOD);
        }

        List<string> Children(string parent) {
            List<string> r = new List<string>();
            IEnumPortableDeviceObjectIDs e; content.EnumObjects(0, parent, null, out e);
            IntPtr[] buf = new IntPtr[256];
            while (true) {
                uint got; int hr = e.Next((uint)buf.Length, buf, out got);
                for (int i = 0; i < got; i++) { r.Add(Marshal.PtrToStringUni(buf[i])); Marshal.FreeCoTaskMem(buf[i]); }
                if (hr != 0 || got == 0) break;
            }
            Marshal.ReleaseComObject(e);
            return r;
        }

        void Info(string id, out string name, out bool folder, out long size) {
            IPortableDeviceValues v; props.GetValues(id, keys, out v);
            name = ""; folder = false; size = 0;
            IntPtr s;
            try { v.GetStringValue(ref K_ORIG, out s); name = Marshal.PtrToStringUni(s); Marshal.FreeCoTaskMem(s); } catch { }
            if (string.IsNullOrEmpty(name)) { try { v.GetStringValue(ref K_NAME, out s); name = Marshal.PtrToStringUni(s); Marshal.FreeCoTaskMem(s); } catch { } }
            try { Guid g; v.GetGuidValue(ref K_TYPE, out g); folder = g == FOLDER || g == FUNC; } catch { }
            try { ulong z; v.GetUnsignedLargeIntegerValue(ref K_SIZE, out z); size = (long)z; } catch { }
            infoDate = DateTime.MinValue;
            IntPtr pv = Marshal.AllocCoTaskMem(24);
            try {
                for (int i = 0; i < 24; i++) Marshal.WriteByte(pv, i, 0);
                v.GetValue(ref K_DMOD, pv);
                short vt = Marshal.ReadInt16(pv, 0);
                if (vt == 7) infoDate = DateTime.FromOADate(BitConverter.Int64BitsToDouble(Marshal.ReadInt64(pv, 8)));      // VT_DATE
                else if (vt == 64) infoDate = DateTime.FromFileTime(Marshal.ReadInt64(pv, 8));                               // VT_FILETIME
            } catch { } finally { Marshal.FreeCoTaskMem(pv); }
            Marshal.ReleaseComObject(v);
        }

        // Soma tudo. Resultado: caminho da pasta ("Armazenamento interno › DCIM › Camera") -> tamanho total,
        // só até maxDepth níveis (o resto entra na soma da pasta de cima).
        // roda a leitura numa linha própria (MTA, que o pedido em lote exige); quem chamou só recebe o progresso
        public static Dictionary<string, long> FolderSizesOnMta(string deviceId, int maxDepth, Action<string> report, out Dictionary<string, DateTime> dates) {
            Dictionary<string, long> result = null; Exception err = null; WpdReader rd = null;
            System.Threading.Thread t = new System.Threading.Thread(() => {
                try { rd = new WpdReader(deviceId); result = rd.FolderSizes(maxDepth, null); }
                catch (Exception ex) { err = ex; }
                finally { if (rd != null) rd.Dispose(); }
            });
            t.IsBackground = true;
            t.SetApartmentState(System.Threading.ApartmentState.MTA);
            t.Start();
            while (!t.Join(250)) { if (report != null && rd != null) { try { report(rd.Current); } catch { } } }
            if (err != null) throw err;
            dates = rd != null ? rd.Dates : new Dictionary<string, DateTime>();
            return result;
        }

        public Dictionary<string, long> FolderSizes(int maxDepth, Action<string> report) {
            this.report = report;
            Dictionary<string, long> sizes = new Dictionary<string, long>(StringComparer.OrdinalIgnoreCase);
            foreach (string storage in Children("DEVICE")) {
                string sn; bool f; long z; Info(storage, out sn, out f, out z);
                Walk(storage, sn, 0, maxDepth, sizes);
            }
            return sizes;
        }

        Action<string> report; DateTime lastReport = DateTime.MinValue;
        // filhos de uma pasta {id, nome, pasta?, tamanho}: em lote (1 pedido), e se o celular engasgar, um por um
        // lote desligado: nos testes ele ignora a memória do Windows e fica mais lento que o um-por-um
        public bool UseBulk = false;
        List<object[]> Kids(string id) {
            List<object[]> r = new List<object[]>();
            List<string[]> rows = null;
            if (UseBulk) {
                rows = BulkChildren(id, 1, BulkWait);
                if (rows == null && LastBulkError == "tempo") { Retries++; rows = BulkChildren(id, 1, BulkWait); }
                if (rows == null && LastBulkError != "tempo") UseBulk = false; // celular não aceita lote: nem tenta mais
            }
            if (rows != null) {
                Dictionary<string, object[]> m = new Dictionary<string, object[]>();
                List<string> order = new List<string>();
                HashSet<string> mine = new HashSet<string>();
                foreach (string[] k in rows) {
                    if (k[0] == "" || k[0] == id) continue;
                    object[] e;
                    if (!m.TryGetValue(k[0], out e)) { e = new object[] { k[0], "", false, 0L, "" }; m[k[0]] = e; order.Add(k[0]); }
                    if (k[1] == id) mine.Add(k[0]);
                    if (k[2] == "1") e[2] = true;
                    long z = long.Parse(k[3]); if (z > (long)e[3]) e[3] = z;
                    if (k[5] != "") e[1] = k[5]; else if (k[4] != "" && (string)e[1] == "") e[1] = k[4];
                }
                foreach (string k in order) if (mine.Contains(k)) r.Add(m[k]);
                return r;
            }
            if (UseBulk) Fallbacks++;
            List<string> ids;
            try { ids = Children(id); } catch { return r; }
            foreach (string k in ids) {
                string n; bool f; long z;
                try { Info(k, out n, out f, out z); } catch { continue; }
                r.Add(new object[] { k, n, f, z, infoDate });
            }
            return r;
        }

        // WhatsApp: pastas que ainda são lentas demais pelo cabo (milhares de fotos/documentos) ficam de fora por enquanto
        static readonly HashSet<string> WaSkip = new HashSet<string>(StringComparer.OrdinalIgnoreCase) {
            "WhatsApp Images", "WhatsApp Documents", "WhatsApp Stickers", "WhatsApp Backup Excluded Stickers",
            ".Links", ".Shared", "WhatsApp Voice Notes" };

        long Walk(string id, string path, int depth, int maxDepth, Dictionary<string, long> sizes) { DateTime dummy; return Walk(id, path, depth, maxDepth, sizes, out dummy); }
        long Walk(string id, string path, int depth, int maxDepth, Dictionary<string, long> sizes, out DateTime newest) {
            newest = DateTime.MinValue;
            Current = path;
            if (report != null && (DateTime.Now - lastReport).TotalMilliseconds > 250) { lastReport = DateTime.Now; try { report(path); } catch { } }
            long total = 0;
            foreach (object[] kid in Kids(id)) {
                string k = (string)kid[0], n = (string)kid[1]; bool folder = (bool)kid[2]; long z = (long)kid[3];
                DateTime kd = kid.Length > 4 && kid[4] is DateTime ? (DateTime)kid[4] : DateTime.MinValue;
                Objects++;
                // Android/data e Android/obb: arquivos internos dos apps, que o Limpa PC não mostra; pular deixa a leitura bem mais rápida
                if (folder && depth == 1 && path.EndsWith(" › Android", StringComparison.OrdinalIgnoreCase) &&
                    (string.Equals(n, "data", StringComparison.OrdinalIgnoreCase) || string.Equals(n, "obb", StringComparison.OrdinalIgnoreCase))) continue;
                if (folder && WaSkip.Contains(n) && path.IndexOf(" › com.whatsapp", StringComparison.OrdinalIgnoreCase) >= 0) continue;
                if (folder) { DateTime sub; total += Walk(k, path + " › " + n, depth + 1, maxDepth, sizes, out sub); if (sub > kd) kd = sub; }
                else { total += z; if (kd > DateTime.MinValue) Dates[path + " › " + n] = kd; }
                if (kd > newest) newest = kd;
            }
            if (depth <= maxDepth) sizes[path] = total;
            if (newest > DateTime.MinValue) Dates[path] = newest;
            return total;
        }

        // tamanho de uma pasta achada pelos nomes (ex.: "Armazenamento interno", "DCIM", "Camera")
        public long SizeAt(string[] names) {
            string id = "DEVICE";
            foreach (string want in names) {
                string next = null;
                foreach (string k in Children(id)) { string n; bool f; long z; Info(k, out n, out f, out z); if (string.Equals(n, want, StringComparison.OrdinalIgnoreCase)) { next = k; break; } }
                if (next == null) return -1;
                id = next;
            }
            return Walk(id, string.Join(" › ", names), 0, -1, new Dictionary<string, long>());
        }

        // ---------- medição com tempo limite (para testar pastas pesadas uma a uma) ----------
        volatile bool stop; DateTime deadline = DateTime.MaxValue;

        // acha o id de uma pasta pelos nomes; null se não existir
        public string FindId(string[] names) {
            string id = "DEVICE";
            foreach (string want in names) {
                string next = null;
                foreach (string k in Children(id)) { string n; bool f; long z; Info(k, out n, out f, out z); if (string.Equals(n, want, StringComparison.OrdinalIgnoreCase)) { next = k; break; } }
                if (next == null) return null;
                id = next;
            }
            return id;
        }

        // filhos de uma pasta: {id, nome, "1" se pasta, tamanho}; com seconds > 0 para de ler no limite
        public List<string[]> List(string id) { return List(id, 0); }
        public List<string[]> List(string id, double seconds) {
            List<string[]> r = new List<string[]>();
            DateTime until = seconds > 0 ? DateTime.Now.AddSeconds(seconds) : DateTime.MaxValue;
            bool done = false;
            System.Threading.Timer guard = seconds > 0 ? new System.Threading.Timer(_ => { if (!done) { try { dev.Cancel(); } catch { } } },
                null, (int)((seconds + 15) * 1000), System.Threading.Timeout.Infinite) : null;
            List<string> kids;
            try { kids = Children(id); } catch { kids = new List<string>(); }
            finally { done = true; if (guard != null) guard.Dispose(); }
            foreach (string k in kids) {
                if (DateTime.Now > until) break;
                string n; bool f; long z;
                try { Info(k, out n, out f, out z); } catch { continue; }
                r.Add(new string[] { k, n, f ? "1" : "0", z.ToString() });
            }
            return r;
        }

        // soma tudo dentro da pasta, parando em 'seconds'. complete=false se estourou o tempo.
        public long Measure(string id, double seconds, out long objects, out bool complete) {
            stop = false; Objects = 0; deadline = DateTime.Now.AddSeconds(seconds);
            bool done = false;
            // se uma leitura ficar presa no celular, cancela o pedido 15 s depois do limite
            System.Threading.Timer guard = new System.Threading.Timer(_ => { if (!done) { stop = true; try { dev.Cancel(); } catch { } } },
                null, (int)((seconds + 15) * 1000), System.Threading.Timeout.Infinite);
            long total = 0;
            try { total = MWalk(id); } finally { done = true; guard.Dispose(); }
            objects = Objects;
            complete = !stop && DateTime.Now <= deadline;
            deadline = DateTime.MaxValue;
            return total;
        }

        long MWalk(string id) {
            if (stop || DateTime.Now > deadline) { stop = true; return 0; }
            long total = 0;
            List<string> kids;
            try { kids = Children(id); } catch { return 0; }
            foreach (string k in kids) {
                if (stop || DateTime.Now > deadline) { stop = true; break; }
                string n; bool folder; long z;
                try { Info(k, out n, out folder, out z); } catch { continue; }
                Objects++;
                if (folder) { Current = n; total += MWalk(k); } else total += z;
            }
            return total;
        }

        // ---------- leitura em lote: um pedido traz tamanho e tipo de todos os filhos de uma pasta ----------
        static PROPERTYKEY K_ID = new PROPERTYKEY(OBJ, 2);
        static PROPERTYKEY K_PARENT = new PROPERTYKEY(OBJ, 3);
        static Guid FORMAT_ALL = new Guid("C1F62EB2-4BB3-479C-9CFA-05B5F3A57B22");
        IPortableDeviceKeyCollection bulkKeys;
        public string LastBulkError = "";

        // propriedades de tudo abaixo de 'parent' até 'depth' níveis: {id, pai, "1" se pasta, tamanho}; null se o celular não aceitar
        public List<string[]> BulkChildren(string parent, uint depth, double seconds) {
            IPortableDevicePropertiesBulk bulk = props as IPortableDevicePropertiesBulk;
            if (bulk == null) { LastBulkError = "sem suporte a lote"; return null; }
            if (bulkKeys == null) {
                bulkKeys = Create<IPortableDeviceKeyCollection>("de2d022d-2480-43be-97f0-d1fa2cf98f4f");
                bulkKeys.Add(ref K_ID); bulkKeys.Add(ref K_PARENT); bulkKeys.Add(ref K_TYPE); bulkKeys.Add(ref K_SIZE); bulkKeys.Add(ref K_NAME); bulkKeys.Add(ref K_ORIG);
            }
            BulkSink sink = new BulkSink();
            Guid ctx; Guid fmt = FORMAT_ALL;
            try { bulk.QueueGetValuesByObjectFormat(ref fmt, parent, depth, bulkKeys, sink, out ctx); bulk.Start(ref ctx); }
            catch (Exception ex) { LastBulkError = ex.Message; return null; }
            if (!sink.Done.WaitOne(TimeSpan.FromSeconds(seconds))) { try { bulk.Cancel(ref ctx); } catch { } LastBulkError = "tempo"; return null; }
            if (sink.Result < 0) { LastBulkError = "hr 0x" + sink.Result.ToString("X8"); return null; }
            List<string[]> r = new List<string[]>();
            foreach (object o in sink.Batches) {
                IPortableDeviceValuesCollection col = (IPortableDeviceValuesCollection)o;
                uint n = 0; col.GetCount(ref n);
                for (uint i = 0; i < n; i++) {
                    IPortableDeviceValues v; col.GetAt(i, out v);
                    string id = "", par = "", nm = "", orig = ""; bool folder = false; long size = 0; IntPtr s;
                    try { v.GetStringValue(ref K_ID, out s); id = Marshal.PtrToStringUni(s); Marshal.FreeCoTaskMem(s); } catch { }
                    try { v.GetStringValue(ref K_PARENT, out s); par = Marshal.PtrToStringUni(s); Marshal.FreeCoTaskMem(s); } catch { }
                    try { Guid g; v.GetGuidValue(ref K_TYPE, out g); folder = g == FOLDER || g == FUNC; } catch { }
                    try { ulong z; v.GetUnsignedLargeIntegerValue(ref K_SIZE, out z); size = (long)z; } catch { }
                    try { v.GetStringValue(ref K_NAME, out s); nm = Marshal.PtrToStringUni(s); Marshal.FreeCoTaskMem(s); } catch { }
                    try { v.GetStringValue(ref K_ORIG, out s); orig = Marshal.PtrToStringUni(s); Marshal.FreeCoTaskMem(s); } catch { }
                    Marshal.ReleaseComObject(v);
                    r.Add(new string[] { id, par, folder ? "1" : "0", size.ToString(), nm ?? "", orig ?? "" });
                }
                Marshal.ReleaseComObject(col);
            }
            return r;
        }

        // soma uma pasta inteira pedindo em lote, pasta por pasta (1 pedido por pasta, não por arquivo)
        // Fallbacks = quantas pastas o celular não respondeu em lote e foram lidas arquivo por arquivo
        public int Fallbacks, Retries;
        public double BulkWait = 1.5;
        public long FastMeasure(string id, double seconds, out long objects, out bool complete) {
            DateTime until = DateTime.Now.AddSeconds(seconds);
            long total = 0; objects = 0; complete = true; Fallbacks = 0; Retries = 0;
            Queue<string> q = new Queue<string>(); q.Enqueue(id);
            while (q.Count > 0) {
                double left = (until - DateTime.Now).TotalSeconds;
                if (left <= 0) { complete = false; break; }
                string cur = q.Dequeue();
                Current = cur;
                List<string[]> kids = BulkChildren(cur, 1, Math.Min(left, BulkWait));
                if (kids == null && LastBulkError == "tempo") { Retries++; kids = BulkChildren(cur, 1, Math.Min((until - DateTime.Now).TotalSeconds, BulkWait)); }
                if (kids == null) {
                    // o celular engasgou nesse pedido: lê só essa pasta do jeito antigo
                    Fallbacks++;
                    stop = false; Objects = 0; deadline = until;
                    total += MWalk(cur); objects += Objects;
                    deadline = DateTime.MaxValue;
                    if (stop) { complete = false; break; }
                    continue;
                }
                // o celular manda cada item em várias linhas (uma com o tipo, outra com o tamanho...): junta tudo por item
                Dictionary<string, long> size = new Dictionary<string, long>();
                HashSet<string> isFolder = new HashSet<string>();
                HashSet<string> mine = new HashSet<string>();
                foreach (string[] k in kids) {
                    if (k[0] == "" || k[0] == cur) continue;
                    if (k[1] == cur) mine.Add(k[0]);
                    if (k[2] == "1") isFolder.Add(k[0]);
                    long z = long.Parse(k[3]), have;
                    if (!size.TryGetValue(k[0], out have) || z > have) size[k[0]] = z;
                }
                foreach (string k in mine) {
                    objects++;
                    if (isFolder.Contains(k)) q.Enqueue(k); else total += size[k];
                }
            }
            return total;
        }

        // ---------- apagar no celular (o Windows não aceita os endereços do celular na exclusão comum) ----------
        // acha pelo caminho de nomes ("Armazenamento interno › DCIM › .thumbnails"); aceita o nome com ou sem extensão
        public string FindByPath(string path) {
            string id = "DEVICE";
            foreach (string want0 in path.Split(new string[] { " › " }, StringSplitOptions.None)) {
                string want = want0.Trim(), next = null;
                foreach (string k in Children(id)) {
                    string n; bool f; long z;
                    try { Info(k, out n, out f, out z); } catch { continue; }
                    if (string.Equals(n.Trim(), want, StringComparison.OrdinalIgnoreCase) ||
                        string.Equals(System.IO.Path.GetFileNameWithoutExtension(n), want, StringComparison.OrdinalIgnoreCase)) { next = k; break; }
                }
                if (next == null) return null;
                id = next;
            }
            return id == "DEVICE" ? null : id;
        }

        // apaga de vez (com tudo dentro, se for pasta). Devolve "" se deu certo, ou o motivo.
        public string DeleteByPath(string path) {
            string id = FindByPath(path);
            if (id == null) return "não encontrado no celular";
            IPortableDevicePropVariantCollection ids = Create<IPortableDevicePropVariantCollection>("08a99e2f-6d6d-4b80-af5a-baf2bcbe4cb9");
            IntPtr pv = Marshal.AllocCoTaskMem(24), str = Marshal.StringToCoTaskMemUni(id);
            try {
                for (int i = 0; i < 24; i++) Marshal.WriteByte(pv, i, 0);
                Marshal.WriteInt16(pv, 0, 31);          // VT_LPWSTR
                Marshal.WriteIntPtr(pv, 8, str);
                ids.Add(pv);
                content.Delete(1, ids, IntPtr.Zero);    // 1 = com o que tiver dentro
                return "";
            } catch (Exception ex) { return ex.Message; }
            finally { Marshal.FreeCoTaskMem(str); Marshal.FreeCoTaskMem(pv); Marshal.ReleaseComObject(ids); }
        }

        // depois de apagar 'path', sobe apagando as pastas que ficaram vazias; as 'keepDepth' primeiras nunca são apagadas
        public int DeleteEmptyParents(string path, int keepDepth) {
            string[] seg = path.Split(new string[] { " › " }, StringSplitOptions.None);
            int removed = 0;
            for (int n = seg.Length - 1; n > keepDepth; n--) {
                string parent = string.Join(" › ", seg, 0, n);
                string id = FindByPath(parent);
                if (id == null) break;
                List<string> kids;
                try { kids = Children(id); } catch { break; }
                if (kids.Count > 0) break;
                if (DeleteByPath(parent) != "") break;
                removed++;
            }
            return removed;
        }

        public void Dispose() { try { dev.Close(); } catch { } }
    }
}

