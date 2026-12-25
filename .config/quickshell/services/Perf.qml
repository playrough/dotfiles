pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// System telemetry for the bar widgets and the dashboard.
//
// One persistent bash loop samples CPU, memory, swap, root storage, CPU/GPU
// temperatures, uptime and network throughput every 2 s. Builtins handle /proc,
// hwmon and sysfs; df and awk are the only external commands in the loop.
//
// GPU load comes from intel_gpu_top, which needs CAP_PERFMON:
//
//   sudo setcap cap_perfmon+ep /usr/bin/intel_gpu_top
//
// Without that capability the rest of the service still works; gpuAvailable
// stays false and gpuError explains why.
Singleton {
    id: root

    // ── CPU ──────────────────────────────────────────────────────────────
    property int cpuPercent: 0

    // ── memory / swap (MiB) ──────────────────────────────────────────────
    property int memTotalMiB: 0
    property int memUsedMiB: 0
    property int swapTotalMiB: 0
    property int swapUsedMiB: 0

    readonly property int memPercent: root.memTotalMiB > 0 ? Math.round(root.memUsedMiB * 100 / root.memTotalMiB) : 0
    readonly property real memUsedGiB: root.memUsedMiB / 1024
    readonly property real memTotalGiB: root.memTotalMiB / 1024
    readonly property int swapPercent: root.swapTotalMiB > 0 ? Math.round(root.swapUsedMiB * 100 / root.swapTotalMiB) : 0

    // ── root filesystem ─────────────────────────────────────────────────
    // Bytes stay internal so the percentage is exact; GiB is exposed for
    // labels and tooltips.
    property real diskTotalBytes: 0
    property real diskUsedBytes: 0
    property real diskFreeBytes: 0

    readonly property int diskTotalGiB: Math.round(root.diskTotalBytes / 1073741824)
    readonly property int diskUsedGiB: Math.round(root.diskUsedBytes / 1073741824)
    readonly property int diskFreeGiB: Math.round(root.diskFreeBytes / 1073741824)
    readonly property int storagePercent: root.diskTotalBytes > 0 ? Math.round(root.diskUsedBytes * 100 / root.diskTotalBytes) : 0

    // Device behind the root filesystem. Populated once at startup; a future
    // storage selector can extend this into a list of devices.
    property string diskDevice: ""
    property string diskModel: ""

    // ── network ─────────────────────────────────────────────────────────
    property string netInterface: ""
    property real netDownBps: 0
    property real netUpBps: 0

    readonly property real netTotalBps: root.netDownBps + root.netUpBps

    // ── system info ─────────────────────────────────────────────────────
    property string hostName: ""
    property string osName: ""
    property string kernelVersion: ""
    property string cpuModel: ""
    property int cpuThreads: 0
    property int uptimeSeconds: 0

    // ── thermals ────────────────────────────────────────────────────────
    property int tempC: 0

    // ── GPU ─────────────────────────────────────────────────────────────
    property bool gpuAvailable: false
    property bool gpuToolAvailable: false
    property bool monitorGpu: false
    property string gpuName: "Intel GPU"
    property int gpuPercent: 0
    property int gpuFreqMHz: 0
    property string gpuEngine: ""
    property string gpuError: ""

    // Integrated GPUs share system memory and may not expose a temperature
    // sensor. gpuTempAvailable stays false in that case.
    property int gpuTempC: 0
    property bool gpuTempAvailable: false
    property int gpuUsedMiB: 0
    property int gpuTotalMiB: 0

    function apply(line) {
        var eq = line.indexOf("=");
        if (eq < 1)
            return;
        var key = line.slice(0, eq);
        var value = line.slice(eq + 1);
        switch (key) {
        case "cpu_percent":
            root.cpuPercent = Math.max(0, Math.min(100, Math.round(Number(value) || 0)));
            break;
        case "mem_total":
            root.memTotalMiB = Math.round((Number(value) || 0) / 1024);
            break;
        case "mem_used":
            root.memUsedMiB = Math.round((Number(value) || 0) / 1024);
            break;
        case "swap_total":
            root.swapTotalMiB = Math.round((Number(value) || 0) / 1024);
            break;
        case "swap_used":
            root.swapUsedMiB = Math.round((Number(value) || 0) / 1024);
            break;
        case "disk_total":
            root.diskTotalBytes = Number(value) || 0;
            break;
        case "disk_used":
            root.diskUsedBytes = Number(value) || 0;
            break;
        case "disk_free":
            root.diskFreeBytes = Number(value) || 0;
            break;
        case "temp_c":
            root.tempC = Math.max(0, Math.round(Number(value) || 0));
            break;
        case "gpu_temp_c":
            root.gpuTempC = Math.max(0, Math.round(Number(value) || 0));
            root.gpuTempAvailable = root.gpuTempC > 0;
            break;
        case "net_iface":
            root.netInterface = String(value || "").trim();
            break;
        case "net_down_bps":
            root.netDownBps = Math.max(0, Number(value) || 0);
            break;
        case "net_up_bps":
            root.netUpBps = Math.max(0, Number(value) || 0);
            break;
        case "uptime_seconds":
            root.uptimeSeconds = Math.max(0, Math.round(Number(value) || 0));
            break;
        case "host_name":
            root.hostName = String(value || "").trim();
            break;
        case "os_name":
            root.osName = String(value || "").trim();
            break;
        case "kernel_version":
            root.kernelVersion = String(value || "").trim();
            break;
        case "cpu_model":
            root.cpuModel = String(value || "").trim();
            break;
        case "cpu_threads":
            root.cpuThreads = Math.max(0, Math.round(Number(value) || 0));
            break;
        case "disk_device":
            root.diskDevice = String(value || "").trim();
            break;
        case "disk_model":
            root.diskModel = String(value || "").trim();
            break;
        }
    }

    function applyGpu(text) {
        var samples;
        try {
            samples = JSON.parse(text);
        } catch (e) {
            root.gpuAvailable = false;
            root.gpuError = "GPU telemetry parse failed";
            return;
        }
        if (!Array.isArray(samples) || samples.length === 0)
            return;

        // -n 2 emits a warm-up sample and then a full second. Use the last.
        var sample = samples[samples.length - 1];
        var engines = sample.engines || ({});
        var best = 0;
        var busiest = "";
        for (const name in engines) {
            const busy = Number(engines[name].busy);
            if (isFinite(busy) && busy > best) {
                best = busy;
                busiest = name;
            }
        }

        root.gpuPercent = Math.max(0, Math.min(100, Math.round(best)));
        root.gpuEngine = busiest;
        root.gpuFreqMHz = Math.round(Number((sample.frequency || ({})).actual) || 0);
        root.gpuAvailable = true;
        root.gpuError = "";
    }

    readonly property string script: [
        "exec {tick}<> <(:)",
        "prev_total=0",
        "prev_idle=0",
        "prev_net_iface=''",
        "prev_net_t=0",
        "prev_net_rx=0",
        "prev_net_tx=0",
        "iter=0",
        "disk_total=0",
        "disk_used=0",
        "disk_free=0",
        "while :; do",
        "  read -r _ user nice system idle iowait irq softirq steal _ < /proc/stat",
        "  total=$((user + nice + system + idle + iowait + irq + softirq + steal))",
        "  idle_all=$((idle + iowait))",
        "  if [ \"$prev_total\" -gt 0 ] && [ \"$total\" -gt \"$prev_total\" ]; then",
        "    dt=$((total - prev_total))",
        "    di=$((idle_all - prev_idle))",
        "    [ \"$di\" -lt 0 ] && di=0",
        "    [ \"$di\" -gt \"$dt\" ] && di=$dt",
        "    cpu=$(( (dt - di) * 100 / dt ))",
        "  else",
        "    cpu=0",
        "  fi",
        "  prev_total=$total",
        "  prev_idle=$idle_all",
        "  echo \"cpu_percent=$cpu\"",
        "",
        "  mem_total=0",
        "  mem_avail=0",
        "  swap_total=0",
        "  swap_free=0",
        "  while read -r key value _; do",
        "    case \"$key\" in",
        "      MemTotal:) mem_total=$value ;;",
        "      MemAvailable:) mem_avail=$value ;;",
        "      SwapTotal:) swap_total=$value ;;",
        "      SwapFree:) swap_free=$value ;;",
        "    esac",
        "  done < /proc/meminfo",
        "  echo \"mem_total=$mem_total\"",
        "  echo \"mem_used=$((mem_total - mem_avail))\"",
        "  echo \"swap_total=$swap_total\"",
        "  echo \"swap_used=$((swap_total - swap_free))\"",
        "",
        "  if [ $((iter % 6)) -eq 0 ]; then",
        "    mapfile -t df_lines < <(df -B1 -P / 2>/dev/null)",
        "    read -r _ disk_total disk_used disk_free _ <<< \"${df_lines[1]:-0 0 0 0}\"",
        "  fi",
        "  echo \"disk_total=${disk_total:-0}\"",
        "  echo \"disk_used=${disk_used:-0}\"",
        "  echo \"disk_free=${disk_free:-0}\"",
        "",
        "  t=0",
        "  for d in /sys/class/hwmon/hwmon*; do",
        "    read -r name < \"$d/name\" 2>/dev/null || continue",
        "    case \"$name\" in",
        "      coretemp|k10temp|zenpower|cpu_thermal)",
        "        for f in \"$d\"/temp*_input; do",
        "          [ -r \"$f\" ] || continue",
        "          read -r v < \"$f\" 2>/dev/null || continue",
        "          [ \"${v:-0}\" -gt \"$t\" ] && t=$v",
        "        done",
        "        ;;",
        "    esac",
        "  done",
        "  if [ \"$t\" -eq 0 ]; then",
        "    for z in /sys/class/thermal/thermal_zone*; do",
        "      read -r ty < \"$z/type\" 2>/dev/null || continue",
        "      case \"$ty\" in",
        "        x86_pkg_temp|acpitz|cpu-thermal)",
        "          read -r v < \"$z/temp\" 2>/dev/null || continue",
        "          [ \"${v:-0}\" -gt \"$t\" ] && t=$v",
        "          ;;",
        "      esac",
        "    done",
        "  fi",
        "  echo \"temp_c=$((t / 1000))\"",
        "",
        "  gt=0",
        "  for d in /sys/class/hwmon/hwmon*; do",
        "    read -r name < \"$d/name\" 2>/dev/null || continue",
        "    case \"$name\" in",
        "      amdgpu|radeon|nouveau|i915|xe)",
        "        for f in \"$d\"/temp*_input; do",
        "          [ -r \"$f\" ] || continue",
        "          read -r v < \"$f\" 2>/dev/null || continue",
        "          [ \"${v:-0}\" -gt \"$gt\" ] && gt=$v",
        "        done",
        "        ;;",
        "    esac",
        "  done",
        "  echo \"gpu_temp_c=$((gt / 1000))\"",
        "",
        "  read -r up _ < /proc/uptime",
        "  up_sec=${up%.*}",
        "  up_cs=${up/./}",
        "  echo \"uptime_seconds=${up_sec:-0}\"",
        "",
        "  net_iface=''",
        "  while read -r iface dest _; do",
        "    [ \"$dest\" = \"00000000\" ] && { net_iface=$iface; break; }",
        "  done < /proc/net/route",
        "  if [ -z \"$net_iface\" ]; then",
        "    {",
        "      read -r _ || true",
        "      read -r _ || true",
        "      while IFS=: read -r iface _; do",
        "        iface=${iface// /}",
        "        if [ -n \"$iface\" ] && [ \"$iface\" != \"lo\" ]; then",
        "          net_iface=$iface",
        "          break",
        "        fi",
        "      done",
        "    } < /proc/net/dev",
        "  fi",
        "  if [ -n \"$net_iface\" ] && [ -r \"/sys/class/net/$net_iface/statistics/rx_bytes\" ]; then",
        "    read -r rx < \"/sys/class/net/$net_iface/statistics/rx_bytes\"",
        "    read -r tx < \"/sys/class/net/$net_iface/statistics/tx_bytes\"",
        "    now=${up_cs:-0}",
        "    if [ \"$prev_net_t\" -gt 0 ] && [ \"$prev_net_iface\" = \"$net_iface\" ] && [ \"$now\" -gt \"$prev_net_t\" ]; then",
        "      ndt=$((now - prev_net_t))",
        "      [ \"$ndt\" -lt 1 ] && ndt=1",
        "      drx=$((rx - prev_net_rx))",
        "      dtx=$((tx - prev_net_tx))",
        "      [ \"$drx\" -lt 0 ] && drx=0",
        "      [ \"$dtx\" -lt 0 ] && dtx=0",
        "      down=$((drx * 100 / ndt))",
        "      upload=$((dtx * 100 / ndt))",
        "    else",
        "      down=0",
        "      upload=0",
        "    fi",
        "    prev_net_iface=$net_iface",
        "    prev_net_t=$now",
        "    prev_net_rx=$rx",
        "    prev_net_tx=$tx",
        "    echo \"net_iface=$net_iface\"",
        "    echo \"net_down_bps=$down\"",
        "    echo \"net_up_bps=$upload\"",
        "  else",
        "    prev_net_iface=''",
        "    prev_net_t=0",
        "    prev_net_rx=0",
        "    prev_net_tx=0",
        "    echo \"net_iface=\"",
        "    echo \"net_down_bps=0\"",
        "    echo \"net_up_bps=0\"",
        "  fi",
        "",
        "  iter=$((iter + 1))",
        "  read -t 2 -u \"$tick\" || true",
        "done"
    ].join("\n")

    readonly property string sysInfoScript: [
        "host_name=$(cat /proc/sys/kernel/hostname 2>/dev/null)",
        "echo \"host_name=$host_name\"",
        ". /etc/os-release 2>/dev/null",
        "echo \"os_name=${PRETTY_NAME:-}\"",
        "echo \"kernel_version=$(uname -r 2>/dev/null)\"",
        "echo \"cpu_model=$(awk -F': ' '/model name/ { print $2; exit }' /proc/cpuinfo 2>/dev/null)\"",
        "echo \"cpu_threads=$(nproc 2>/dev/null)\"",
        "root_src=$(findmnt -no SOURCE / 2>/dev/null)",
        "root_src=${root_src%%\\[*}",
        "disk_dev=''",
        "if [ -n \"$root_src\" ]; then",
        "  disk_dev=$(lsblk -no PKNAME \"$root_src\" 2>/dev/null | head -n1)",
        "  [ -z \"$disk_dev\" ] && disk_dev=$(basename \"$root_src\")",
        "fi",
        "echo \"disk_device=$disk_dev\"",
        "disk_model=''",
        "if [ -n \"$disk_dev\" ] && [ -e \"/dev/$disk_dev\" ]; then",
        "  disk_model=$(lsblk -dno MODEL \"/dev/$disk_dev\" 2>/dev/null | sed 's/[[:space:]]*$//')",
        "fi",
        "echo \"disk_model=$disk_model\""
    ].join("\n")

    Process {
        id: sampler
        command: ["bash", "-c", root.script]
        running: true

        stdout: SplitParser {
            onRead: function (line) {
                root.apply(line);
            }
        }
        stderr: SplitParser {
            onRead: function (line) {
                console.warn("Perf:", line);
            }
        }
        onExited: function (exitCode, exitStatus) {
            samplerRestart.restart();
        }
    }

    Timer {
        id: samplerRestart
        interval: 2000
        repeat: false
        onTriggered: sampler.running = true
    }

    // One-shot static system info.
    Process {
        id: sysInfoProc
        command: ["bash", "-c", root.sysInfoScript]
        running: true

        stdout: SplitParser {
            onRead: function (line) {
                root.apply(line);
            }
        }
        stderr: SplitParser {
            onRead: function (line) {
                console.warn("Perf:", line);
            }
        }
    }

    // ── GPU sampling ────────────────────────────────────────────────────
    // intel_gpu_top costs ~18 ms per sample, so only run it while a page
    // that actually displays GPU telemetry (the dashboard) asks for it.
    function startGpu() {
        if (!root.monitorGpu || !root.gpuToolAvailable || gpuProc.running)
            return;
        gpuProc.running = true;
    }

    onMonitorGpuChanged: {
        if (root.monitorGpu) {
            root.startGpu();
        } else {
            gpuRestart.stop();
            gpuRetry.stop();
            gpuProc.running = false;
        }
    }

    Process {
        id: gpuCheck
        command: ["bash", "-c", "command -v intel_gpu_top"]
        running: true

        onExited: function (exitCode, exitStatus) {
            if (exitCode === 0) {
                root.gpuToolAvailable = true;
                root.gpuAvailable = true;
                root.gpuError = "";
                root.startGpu();
            } else {
                root.gpuToolAvailable = false;
                root.gpuAvailable = false;
                root.gpuError = "intel-gpu-tools is not installed";
            }
        }
    }

    Process {
        id: gpuProc
        command: ["intel_gpu_top", "-J", "-s", "1000", "-n", "2"]
        running: false

        stdout: StdioCollector {
            id: gpuOut
            waitForEnd: true
            onStreamFinished: root.applyGpu(gpuOut.text)
        }
        stderr: StdioCollector {
            id: gpuErr
            waitForEnd: true
            onStreamFinished: {
                var message = gpuErr.text.trim();
                if (message.length > 0 && root.monitorGpu)
                    root.gpuError = message.split("\n")[0];
            }
        }
        onExited: function (exitCode, exitStatus) {
            // Intentional stop when the page closes.
            if (!root.monitorGpu)
                return;

            if (exitCode === 0) {
                gpuRetry.stop();
                gpuRestart.restart();
            } else {
                root.gpuAvailable = false;
                if (root.gpuError.length === 0)
                    root.gpuError = "intel_gpu_top exited with code " + exitCode;
                gpuRestart.stop();
                gpuRetry.restart();
            }
        }
    }

    Timer {
        id: gpuRestart
        interval: 1000
        repeat: false
        onTriggered: root.startGpu()
    }

    Timer {
        id: gpuRetry
        interval: 30000
        repeat: false
        onTriggered: root.startGpu()
    }

    // One-shot: friendly GPU name for tooltips and system info.
    Process {
        id: gpuNameProc
        command: ["bash", "-c", "lspci -mm 2>/dev/null | awk -F'\"' '/VGA|3D|Display/ {print $6; exit}'"]
        running: true

        stdout: SplitParser {
            onRead: function (line) {
                var name = line.trim();
                if (name.length > 0)
                    root.gpuName = name;
            }
        }
    }
}
