// Offline decoding only. No compiler instrumentation, flags or shader mutation.
// APIs authenticated against microsoft/perfview tag v3.1.21; see PROFILE.md.
using Microsoft.Diagnostics.Symbols;
using Microsoft.Diagnostics.Tracing;
using Microsoft.Diagnostics.Tracing.Etlx;
using Microsoft.Diagnostics.Tracing.Parsers.Kernel;
using System.Security.Cryptography;
using System.Text.Json;

static class Program
{
    static readonly JsonSerializerOptions JsonOptions = new() { WriteIndented = true };
    const string CompilerHash = "e37a92636c21318c95894fa24d779db124f8923f4e77b2f35714275cf81a32f7";
    sealed record Frame(string Module, string Path, string Address, string Rva, string Symbol);
    static void Require(bool condition, string message)
    {
        if (!condition) throw new InvalidDataException(message);
    }
    static string Hash(string path)
    {
        using var input = File.OpenRead(path);
        return Convert.ToHexString(SHA256.HashData(input)).ToLowerInvariant();
    }
    static string Key(Frame frame) => frame.Module + "!" + (frame.Symbol.Length == 0 ? "+" + frame.Rva : frame.Symbol);
    static void Count(Dictionary<string, long> counts, string key)
    {
        counts[key] = counts.GetValueOrDefault(key) + 1;
    }
    static object[] Ranked(Dictionary<string, long> counts) => counts.OrderByDescending(x => x.Value)
        .ThenBy(x => x.Key, StringComparer.Ordinal).Select(x => (object)new { name = x.Key, samples = x.Value }).ToArray();

    static int Main(string[] args)
    {
        // Exact owned PID, executable filename, and actual compiler are passed by
        // the source-pinned Python owner. A reused PID is rejected, not guessed.
        if (args.Length != 7)
            throw new ArgumentException("Arguments: trace.etl owned-pid helper-name compiler.dll output-directory symbol-cache raw|symbols");
        string etl = Path.GetFullPath(args[0]), output = Path.GetFullPath(args[4]), symbols = Path.GetFullPath(args[5]);
        int pid = int.Parse(args[1]);
        bool resolve = args[6] == "symbols";
        Require(resolve || args[6] == "raw", "Unknown profile reader mode");
        Require(Hash(args[3]) == CompilerHash, "Pinned compiler bytes changed before profile decoding");
        Directory.CreateDirectory(output);
        Directory.CreateDirectory(symbols);
        using var log = TraceLog.OpenOrConvert(etl);
        var selected = log.Processes.Where(p => p.ProcessID == pid).ToArray();
        Require(selected.Length == 1, "Owned PID absent or reused in ETL");
        var process = selected[0];
        Require(string.Equals(process.Name, Path.GetFileNameWithoutExtension(args[2]), StringComparison.OrdinalIgnoreCase),
            "ETL process name differs from owned helper");
        Require(process.StartTimeRelativeMsec >= 0 && process.EndTimeRelativeMsec > process.StartTimeRelativeMsec
                && process.ExitStatus.HasValue && process.ExitStatus.Value == 0,
            "Owned process lifetime is not complete in ETL");
        var modules = process.LoadedModules.ToArray();
        var compiler = modules.Where(m => string.Equals(m.Name, "d3dcompiler_47", StringComparison.OrdinalIgnoreCase)).ToArray();
        Require(compiler.Length == 1, "Expected exactly one compiler module in owned process");
        if (resolve)
            Require(compiler[0].ModuleFile.PdbSignature != Guid.Empty,
                "Trace lacks compiler PDB identity; do not resolve by filename alone");
        var symbolFailures = new List<object>();
        if (resolve)
        {
            using var symbolLog = new StreamWriter(Path.Combine(output, "symbol-resolution.log"), false);
            // No environment symbol path, unsafe-path override, source-server
            // execution, or version-mismatched PDB fallback is enabled.
            using var reader = new SymbolReader(symbolLog, "srv*" + symbols + "*https://msdl.microsoft.com/download/symbols");
            reader.Options = SymbolReaderOptions.NoNGenSymbolCreation;
            foreach (var module in modules.Where(m => new[] { "d3dcompiler_47", "ntdll", "kernelbase" }
                         .Contains(m.Name, StringComparer.OrdinalIgnoreCase)))
            {
                try { log.CodeAddresses.LookupSymbolsForModule(reader, module.ModuleFile); }
                catch (Exception error) { symbolFailures.Add(new { module = module.Name, error = error.ToString() }); }
            }
        }
        long samples = 0, excludedUnattributed = 0, withStack = 0, withCompiler = 0, compilerLeaf = 0, compilerNamed = 0;
        var exclusive = new Dictionary<string, long>();
        var inclusive = new Dictionary<string, long>();
        var threads = new Dictionary<string, long>();
        var perSecond = new Dictionary<string, long>();
        var stackCounts = new Dictionary<string, long>();
        string mode = resolve ? "symbols" : "raw";
        using (var raw = new StreamWriter(Path.Combine(output, mode + "-samples.jsonl"), false))
        {
            foreach (var sample in process.EventsInProcess.ByEventType<SampledProfileTraceData>())
            {
                // TraceLog.EventsInProcess also includes ProcessID==-1 events.
                // They must never be silently attributed to this owned child.
                if (sample.ProcessID != pid) { excludedUnattributed++; continue; }
                Require(++samples <= 250000, "Owned CPU sample capacity exceeded");
                var frames = new List<Frame>();
                var stack = sample.CallStack();
                while (stack != null)
                {
                    Require(frames.Count < 256, "Owned call stack capacity exceeded");
                    var code = stack.CodeAddress;
                    var module = code.ModuleFile;
                    ulong address = code.Address;
                    frames.Add(new Frame(module?.Name ?? "?", module?.FilePath ?? "", "0x" + address.ToString("x"),
                        module == null ? "unknown" : "0x" + (address - module.ImageBase).ToString("x"), code.FullMethodName ?? ""));
                    stack = stack.Caller;
                }
                if (frames.Count > 0) withStack++;
                bool containsCompiler = frames.Any(f => string.Equals(f.Module, "d3dcompiler_47", StringComparison.OrdinalIgnoreCase));
                if (containsCompiler) withCompiler++;
                if (frames.Count > 0 && string.Equals(frames[0].Module, "d3dcompiler_47", StringComparison.OrdinalIgnoreCase))
                {
                    compilerLeaf++;
                    if (frames[0].Symbol.Length > 0) compilerNamed++;
                }
                Count(exclusive, frames.Count == 0 ? "NO_STACK" : Key(frames[0]));
                foreach (string name in frames.Select(Key).Distinct(StringComparer.Ordinal)) Count(inclusive, name);
                Count(threads, sample.ThreadID.ToString());
                Count(perSecond, ((int)(sample.TimeStampRelativeMSec / 1000)).ToString());
                Count(stackCounts, string.Join(";", frames.Select(Key)));
                raw.WriteLine(JsonSerializer.Serialize(new { timestamp_ms = sample.TimeStampRelativeMSec,
                    thread_id = sample.ThreadID, process_id = sample.ProcessID, compiler_in_stack = containsCompiler, frames }));
            }
        }
        Require(samples > 100 && withStack > 100 && withCompiler > 100, "Insufficient owned compiler stack observations");
        var summary = new
        {
            schema = "cybersand.shader-compiler-006a.cpu-sample-profile.v1",
            status = resolve ? "OBSERVED symbol lookup; coverage must be reviewed" : "OBSERVED owned process raw CPU stacks",
            sample_unit = "unweighted ETW CPU sample count; not exact elapsed duration or an optimizer-pass proof",
            performance_credit = false, application_admission = false, numerical_credit = false,
            events_lost = log.EventsLost, sample_interval_ms = log.SampleProfileInterval.TotalMilliseconds,
            process = new { pid, process.Name, process.ImageFileName, process.StartTimeRelativeMsec, process.EndTimeRelativeMsec, process.ExitStatus },
            thread_identity = process.Threads.Select(t => new { t.ThreadID, t.StartTimeRelativeMSec, t.EndTimeRelativeMSec, t.CPUMSec }).ToArray(),
            compiler_sha256 = CompilerHash,
            modules = modules.Select(m => new { m.Name, m.FilePath, image_base = "0x" + m.ImageBase.ToString("x"),
                pdb_name = m.ModuleFile.PdbName, pdb_guid = m.ModuleFile.PdbSignature, pdb_age = m.ModuleFile.PdbAge }).ToArray(),
            samples, excluded_unattributed_samples = excludedUnattributed, samples_with_stack = withStack, samples_with_compiler = withCompiler,
            compiler_leaf_samples = compilerLeaf, compiler_named_leaf_samples = compilerNamed,
            exclusive = Ranked(exclusive), inclusive = Ranked(inclusive), threads = Ranked(threads),
            sampled_seconds = Ranked(perSecond), stacks = Ranked(stackCounts), symbol_failures = symbolFailures,
            limitations = new[] { "Public symbols may omit internal optimizer names", "Missing stacks and lost events are retained",
                "Profile covers the original helper process; its separate raw API phases identify compile/creation boundaries",
                "Profiling overhead is uncalibrated and never counts as balanced compiler or application performance" }
        };
        File.WriteAllText(Path.Combine(output, mode + "-summary.json"), JsonSerializer.Serialize(summary, JsonOptions) + "\n");
        Console.WriteLine(JsonSerializer.Serialize(new { samples, withCompiler, compilerNamed, events_lost = log.EventsLost }));
        return 0;
    }
}
