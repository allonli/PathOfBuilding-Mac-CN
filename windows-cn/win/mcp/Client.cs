using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.IO.Pipes;
using System.Security.Principal;
using System.Text;
using System.Web.Script.Serialization;

// stdin 与 stdout 均使用逐行 UTF-8。任意时刻只有一条请求占用本机管道。
internal static class Client
{
    const int Limit = 65536;
    static readonly UTF8Encoding Utf8 = new UTF8Encoding(false, true);
    static readonly JavaScriptSerializer Json = new JavaScriptSerializer();

    static string Exchange(byte[] data, int length)
    {
        var user = WindowsIdentity.GetCurrent().User;
        using (var pipe = new NamedPipeClientStream(".", "PoB2-Bilingual-" + user.Value,
            PipeDirection.InOut, PipeOptions.Asynchronous, TokenImpersonationLevel.Identification))
        {
            pipe.Connect(1200);
            // 发送任何构筑和交易参数前检查服务端所有者。拒绝其他用户抢占的管道。
            if (!user.Equals(pipe.GetAccessControl().GetOwner(typeof(SecurityIdentifier))))
                throw new UnauthorizedAccessException();
            data[length] = 10;
            var write = pipe.BeginWrite(data, 0, length + 1, null, null);
            if (!write.AsyncWaitHandle.WaitOne(3000)) throw new TimeoutException();
            pipe.EndWrite(write);

            var bytes = new byte[65536];
            var deadline = Stopwatch.StartNew();
            using (var reply = new MemoryStream())
            {
                while (reply.Length < 32 * 1024 * 1024)
                {
                    var read = pipe.BeginRead(bytes, 0, bytes.Length, null, null);
                    int left = 45000 - (int)deadline.ElapsedMilliseconds;
                    if (left <= 0 || !read.AsyncWaitHandle.WaitOne(left)) throw new TimeoutException();
                    int count = pipe.EndRead(read);
                    if (count <= 0) throw new EndOfStreamException();
                    reply.Write(bytes, 0, count);
                    if (bytes[count-1] == 10)
                        return Utf8.GetString(reply.GetBuffer(), 0, (int)reply.Length - 1);
                }
                throw new InvalidDataException();
            }
        }
    }

    static string Error(byte[] data, int length)
    {
        object id = null;
        if (length <= Limit)
        {
            try
            {
                var req = Json.DeserializeObject(Utf8.GetString(data, 0, length)) as Dictionary<string, object>;
                if (req != null && !req.TryGetValue("id", out id) && req.ContainsKey("method")) return "";
                if (!(id is string || id is int || id is long || id is double || id is decimal)) id = null;
            }
            catch (Exception) { id = null; }
        }
        string message = length > Limit ? "Request exceeds 64 KiB" :
            "Open PoB2 Bilingual, enable MCP in Options and save. If enabled, check for a timeout.";
        return Json.Serialize(new { jsonrpc = "2.0", id = id, error = new { code = -32002, message = message } });
    }

    public static void Main()
    {
        var data = new byte[Limit + 1];
        using (var input = new BufferedStream(Console.OpenStandardInput()))
        using (var output = new StreamWriter(Console.OpenStandardOutput(), Utf8) { AutoFlush = true, NewLine = "\n" })
        {
            int ch = 0;
            while (ch != -1)
            {
                int length = 0;
                bool overflow = false;
                while ((ch = input.ReadByte()) >= 0 && ch != 10)
                {
                    if (length < data.Length) data[length++] = (byte)ch;
                    else overflow = true;
                }
                if (length == 0 && ch == -1) break;
                if (!overflow && length > 0 && data[length-1] == 13) length--;
                string result;
                try { result = length <= Limit ? Exchange(data, length) : Error(data, length); }
                catch (Exception) { result = Error(data, length); }
                if (result.Length != 0) output.WriteLine(result);
            }
        }
    }
}
