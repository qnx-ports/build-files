// QNX 8.0 validation & throughput test suite for the foxglove/mcap C++ port.
// Runs natively on QNX OS 8.0 (x86_64 QEMU / aarch64le Pi 5) and Linux hosts.

#define MCAP_IMPLEMENTATION
#include <mcap/reader.hpp>
#include <mcap/writer.hpp>

#include <chrono>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <iostream>
#include <sstream>
#include <string>
#include <vector>

#if defined(__QNX__) || defined(__QNXNTO__)
#include <sys/neutrino.h>
#include <sys/syspage.h>
#endif

namespace {

int g_passed = 0;
int g_failed = 0;

#define CHECK(cond, msg)                                                       \
  do {                                                                         \
    if (!(cond)) {                                                             \
      std::cerr << "  [FAIL] " << (msg) << " (" << __FILE__ << ":" << __LINE__ \
                << ")\n";                                                      \
      ++g_failed;                                                              \
      return false;                                                            \
    }                                                                          \
  } while (0)

uint64_t now_ns() {
  using namespace std::chrono;
  return static_cast<uint64_t>(
      duration_cast<nanoseconds>(system_clock::now().time_since_epoch())
          .count());
}

void print_platform_banner() {
  std::cout << "=== qnx-mcap Port Validation Suite ===\n";
#if defined(__QNX__) || defined(__QNXNTO__)
  std::cout << "OS          : QNX Neutrino RTOS (8.0)\n";
  std::cout << "CPUs        : " << _syspage_ptr->num_cpu << "\n";
  std::cout << "Cycles/sec  : " << SYSPAGE_ENTRY(qtime)->cycles_per_sec << "\n";
#elif defined(__linux__)
  std::cout << "OS          : Linux (host verification mode)\n";
#else
  std::cout << "OS          : Other POSIX\n";
#endif
#if defined(__aarch64__)
  std::cout << "Arch        : aarch64le\n";
#  if defined(__ARM_FEATURE_CRC32)
  std::cout << "HW CRC32    : ARMv8 FEAT_CRC32 enabled (-march=armv8-a+crc)\n";
#  else
  std::cout << "HW CRC32    : software tabular fallback\n";
#  endif
#elif defined(__x86_64__)
  std::cout << "Arch        : x86_64\n";
  std::cout << "HW CRC32    : x86_64 PCLMULQDQ (runtime CPUID dispatch)\n";
#endif
#if defined(MCAP_COMPRESSION_NO_LZ4)
  std::cout << "LZ4         : disabled (MCAP_COMPRESSION_NO_LZ4)\n";
#else
  std::cout << "LZ4         : enabled\n";
#endif
#if defined(MCAP_COMPRESSION_NO_ZSTD)
  std::cout << "Zstd        : disabled (MCAP_COMPRESSION_NO_ZSTD)\n";
#else
  std::cout << "Zstd        : enabled\n";
#endif
  std::cout << "======================================\n";
}

bool test_crc32_known_vector() {
  // Standard IEEE 802.3 CRC32("123456789") == 0xCBF43926
  const char* sample = "123456789";
  uint32_t crc = mcap::internal::CRC32_INIT;
  crc = mcap::internal::crc32Update(
      crc, reinterpret_cast<const std::byte*>(sample), 9);
  crc = mcap::internal::crc32Final(crc);
  CHECK(crc == 0xCBF43926u, "IEEE CRC32 known test vector mismatch");

  // Exercise the >=64-byte SIMD/hardware path as well
  std::vector<std::byte> large(4096);
  for (size_t i = 0; i < large.size(); ++i) {
    large[i] = static_cast<std::byte>(i & 0xFFu);
  }
  uint32_t crc_bulk = mcap::internal::crc32Final(
      mcap::internal::crc32Update(mcap::internal::CRC32_INIT, large.data(),
                                  large.size()));
  uint32_t crc_bytewise = mcap::internal::CRC32_INIT;
  for (size_t i = 0; i < large.size(); ++i) {
    crc_bytewise = mcap::internal::crc32Update(crc_bytewise, &large[i], 1);
  }
  crc_bytewise = mcap::internal::crc32Final(crc_bytewise);
  CHECK(crc_bulk == crc_bytewise,
        "CRC32 bulk SIMD/HW path diverged from byte-wise path");
  return true;
}

bool test_roundtrip_compression(const std::string& path,
                                mcap::Compression compression,
                                const char* label) {
  mcap::McapWriter writer;
  mcap::McapWriterOptions opts("qnx-flightrec");
  opts.compression = compression;
  opts.chunkSize = 16 * 1024;
  opts.enableDataCRC = true;
  opts.noSummaryCRC = false;
  opts.library = "qnx-mcap/1.0 (foxglove/mcap QNX 8.0 port)";

  auto st = writer.open(path, opts);
  CHECK(st.ok(), std::string("writer.open failed for ") + label + ": " +
                     st.message);

  const std::string schema_json = R"({
    "title": "foxglove.Log",
    "type": "object",
    "properties": {
      "timestamp": { "type": "object", "properties": { "sec": {"type":"integer"}, "nsec": {"type":"integer"} } },
      "level": { "type": "integer" },
      "message": { "type": "string" },
      "name": { "type": "string" }
    }
  })";
  mcap::Schema schema("foxglove.Log", "jsonschema", schema_json);
  writer.addSchema(schema);
  CHECK(schema.id != 0, "Schema ID was not assigned");

  mcap::Channel chan("/qnx/diagnostics", "json", schema.id);
  writer.addChannel(chan);
  CHECK(chan.id != 0, "Channel ID was not assigned");

  constexpr uint32_t kCount = 250;
  const uint64_t t0 = now_ns();
  for (uint32_t i = 0; i < kCount; ++i) {
    std::ostringstream oss;
    oss << "{\"timestamp\":{\"sec\":" << (t0 / 1000000000ULL)
        << ",\"nsec\":" << ((t0 + i * 1000000ULL) % 1000000000ULL)
        << "},\"level\":2,\"message\":\"tick-" << i
        << "\",\"name\":\"mcap_qnx_tests\"}";
    const std::string payload = oss.str();

    mcap::Message msg;
    msg.channelId = chan.id;
    msg.sequence = i;
    msg.logTime = t0 + static_cast<uint64_t>(i) * 1000000ULL;
    msg.publishTime = msg.logTime;
    msg.data = reinterpret_cast<const std::byte*>(payload.data());
    msg.dataSize = payload.size();
    st = writer.write(msg);
    CHECK(st.ok(), "writer.write failed: " + st.message);
  }

  mcap::Metadata meta;
  meta.name = "qnx.system";
  meta.metadata["port"] = "qnx-mcap";
  meta.metadata["compression"] = label;
  st = writer.write(meta);
  CHECK(st.ok(), "writer.write(metadata) failed: " + st.message);

  mcap::Attachment att;
  att.logTime = t0;
  att.createTime = t0;
  att.name = "fault_summary.txt";
  att.mediaType = "text/plain";
  const std::string att_body = "QNX-MCAP attachment verification payload";
  att.data = reinterpret_cast<const std::byte*>(att_body.data());
  att.dataSize = att_body.size();
  st = writer.write(att);
  CHECK(st.ok(), "writer.write(attachment) failed: " + st.message);

  writer.close();

  // Verify with McapReader (indexed summary + full message iteration + CRC)
  mcap::McapReader reader;
  st = reader.open(path);
  CHECK(st.ok(), "reader.open failed: " + st.message);

  st = reader.readSummary(mcap::ReadSummaryMethod::ForceScan);
  CHECK(st.ok(), "reader.readSummary failed: " + st.message);
  CHECK(reader.statistics().has_value(), "MCAP statistics missing");
  CHECK(reader.statistics()->messageCount == kCount,
        "Unexpected message count in statistics");
  CHECK(reader.statistics()->channelCount == 1, "Unexpected channel count");
  CHECK(reader.statistics()->schemaCount == 1, "Unexpected schema count");
  CHECK(reader.statistics()->attachmentCount == 1, "Unexpected attachment count");
  CHECK(reader.statistics()->metadataCount == 1, "Unexpected metadata count");

  uint32_t seen = 0;
  auto view = reader.readMessages([](const mcap::Status& err) {
    std::cerr << "  [READER ERR] " << err.message << "\n";
  });
  for (const auto& mv : view) {
    CHECK(mv.channel->topic == "/qnx/diagnostics", "Topic mismatch");
    CHECK(mv.schema->name == "foxglove.Log", "Schema name mismatch");
    CHECK(mv.message.sequence == seen, "Sequence order mismatch");
    ++seen;
  }
  CHECK(seen == kCount, "Iterated message count mismatch");

  reader.close();
  std::remove(path.c_str());
  return true;
}

bool test_truncated_crash_recovery(const std::string& path) {
  // Simulate a hard power-cut/crash mid-recording (no footer/summary written)
  // and verify that a linear fallback scan recovers already-flushed records.
  mcap::McapWriter writer;
  mcap::McapWriterOptions opts("qnx-flightrec");
  opts.noChunking = true;  // Direct records survive power-cut without footer
  opts.compression = mcap::Compression::None;

  auto st = writer.open(path, opts);
  CHECK(st.ok(), "writer.open failed for crash-recovery test");

  mcap::Schema schema("qnx.Heartbeat", "jsonschema",
                      R"({"type":"object","properties":{"seq":{"type":"integer"}}})");
  writer.addSchema(schema);
  mcap::Channel chan("/qnx/heartbeat", "json", schema.id);
  writer.addChannel(chan);

  const uint64_t t0 = now_ns();
  for (uint32_t i = 0; i < 40; ++i) {
    std::string body = "{\"seq\":" + std::to_string(i) + "}";
    mcap::Message msg;
    msg.channelId = chan.id;
    msg.sequence = i;
    msg.logTime = t0 + i * 1000000ULL;
    msg.publishTime = msg.logTime;
    msg.data = reinterpret_cast<const std::byte*>(body.data());
    msg.dataSize = body.size();
    CHECK(writer.write(msg).ok(), "write failed");
  }
  writer.close();

  // Truncate the last 96 bytes (destroying Footer & Summary)
  FILE* f = std::fopen(path.c_str(), "rb");
  CHECK(f != nullptr, "fopen for truncate failed");
  std::fseek(f, 0, SEEK_END);
  long sz = std::ftell(f);
  CHECK(sz > 200, "file too small");
  std::fseek(f, 0, SEEK_SET);
  std::vector<char> raw(static_cast<size_t>(sz - 96));
  CHECK(std::fread(raw.data(), 1, raw.size(), f) == raw.size(), "fread failed");
  std::fclose(f);

  FILE* out = std::fopen(path.c_str(), "wb");
  CHECK(out != nullptr, "fopen wb failed");
  CHECK(std::fwrite(raw.data(), 1, raw.size(), out) == raw.size(),
        "fwrite failed");
  std::fclose(out);

  mcap::McapReader reader;
  st = reader.open(path);
  CHECK(st.ok(), "reader.open failed on truncated file");
  // Summary scan must detect missing/truncated footer, while linear message scan recovers records
  auto sum_st = reader.readSummary(mcap::ReadSummaryMethod::NoFallbackScan);
  CHECK(!sum_st.ok(), "Expected truncated summary check to fail");

  uint32_t recovered = 0;
  auto view = reader.readMessages([](const mcap::Status&) {});
  for (const auto& mv : view) {
    (void)mv;
    ++recovered;
  }
  CHECK(recovered >= 35,
        "Linear recovery recovered fewer messages than expected");
  reader.close();
  std::remove(path.c_str());
  return true;
}

bool run_throughput_benchmark(const std::string& path,
                              mcap::Compression compression,
                              const char* label) {
  constexpr uint32_t kMsgs = 20000;
  // Realistic robotics JSON telemetry payload (~220 bytes) to benchmark both speed & compression
  const std::string payload =
      "{\"timestamp_ns\":1796909619123456789,\"x_m\":24.5123,\"y_m\":0.4128,"
      "\"heading_rad\":0.0214,\"speed_mps\":11.8420,\"ai_cmd_speed_mps\":12.1000,"
      "\"safe_cmd_speed_mps\":12.1000,\"steering_rad\":0.0150,\"ai_latency_ms\":4.2,"
      "\"safety_mode\":\"NOMINAL\",\"envelope_clamped\":false,\"nearest_obstacle_m\":10.8}";

  mcap::McapWriter writer;
  mcap::McapWriterOptions opts("qnx-flightrec");
  opts.compression = compression;
  opts.chunkSize = 256 * 1024;
  opts.library = "qnx-mcap/1.0 (foxglove/mcap QNX 8.0 port)";

  auto st = writer.open(path, opts);
  CHECK(st.ok(), "benchmark writer.open failed");
  mcap::Schema schema("qnx.Bench", "jsonschema", R"({"type":"object"})");
  writer.addSchema(schema);
  mcap::Channel chan("/qnx/bench", "json", schema.id);
  writer.addChannel(chan);

  const auto start = std::chrono::steady_clock::now();
  const uint64_t t0 = now_ns();
  for (uint32_t i = 0; i < kMsgs; ++i) {
    mcap::Message msg;
    msg.channelId = chan.id;
    msg.sequence = i;
    msg.logTime = t0 + i * 1000ULL;
    msg.publishTime = msg.logTime;
    msg.data = reinterpret_cast<const std::byte*>(payload.data());
    msg.dataSize = payload.size();
    st = writer.write(msg);
    CHECK(st.ok(), "benchmark write failed");
  }
  writer.close();
  const auto end = std::chrono::steady_clock::now();
  const double secs =
      std::chrono::duration<double>(end - start).count();

  FILE* f = std::fopen(path.c_str(), "rb");
  long disk_bytes = 0;
  if (f) {
    std::fseek(f, 0, SEEK_END);
    disk_bytes = std::ftell(f);
    std::fclose(f);
  }
  const double raw_bytes = static_cast<double>(kMsgs) * static_cast<double>(payload.size());
  const double mb = raw_bytes / (1024.0 * 1024.0);
  const double ratio = (disk_bytes > 0) ? (raw_bytes / static_cast<double>(disk_bytes)) : 1.0;
  std::cout << "  [BENCH:" << label << "] " << kMsgs << " x " << payload.size()
            << "B msgs in " << (secs * 1000.0) << " ms ("
            << static_cast<uint64_t>(kMsgs / secs) << " msg/s, "
            << (mb / secs) << " MB/s, file=" << (disk_bytes / 1024)
            << " KiB, ratio=" << ratio << "x)\n";
  std::remove(path.c_str());
  return true;
}

void run_test(const char* name, bool (*fn)()) {
  std::cout << "[RUN ] " << name << "\n";
  if (fn()) {
    std::cout << "[PASS] " << name << "\n";
    ++g_passed;
  } else {
    std::cout << "[FAIL] " << name << "\n";
  }
}

}  // namespace

int main() {
  print_platform_banner();

  run_test("CRC32 IEEE & SIMD/HW Equivalence", test_crc32_known_vector);
  run_test("Roundtrip (Uncompressed + Metadata + Attachment + CRC)", []() {
    return test_roundtrip_compression("/tmp/qnx_mcap_none.mcap",
                                      mcap::Compression::None, "none");
  });
#if !defined(MCAP_COMPRESSION_NO_LZ4)
  run_test("Roundtrip (LZ4 Compressed Chunks)", []() {
    return test_roundtrip_compression("/tmp/qnx_mcap_lz4.mcap",
                                      mcap::Compression::Lz4, "lz4");
  });
#endif
#if !defined(MCAP_COMPRESSION_NO_ZSTD)
  run_test("Roundtrip (Zstd Compressed Chunks)", []() {
    return test_roundtrip_compression("/tmp/qnx_mcap_zstd.mcap",
                                      mcap::Compression::Zstd, "zstd");
  });
#endif
  run_test("Crash-Truncated File Linear Recovery", []() {
    return test_truncated_crash_recovery("/tmp/qnx_mcap_trunc.mcap");
  });
  run_test("MCAP Write Throughput Benchmark (None)", []() {
    return run_throughput_benchmark("/tmp/qnx_mcap_bench_none.mcap",
                                    mcap::Compression::None, "none");
  });
#if !defined(MCAP_COMPRESSION_NO_LZ4)
  run_test("MCAP Write Throughput & Ratio Benchmark (LZ4)", []() {
    return run_throughput_benchmark("/tmp/qnx_mcap_bench_lz4.mcap",
                                    mcap::Compression::Lz4, "lz4");
  });
#endif
#if !defined(MCAP_COMPRESSION_NO_ZSTD)
  run_test("MCAP Write Throughput & Ratio Benchmark (Zstd)", []() {
    return run_throughput_benchmark("/tmp/qnx_mcap_bench_zstd.mcap",
                                    mcap::Compression::Zstd, "zstd");
  });
#endif

  std::cout << "\nSummary: " << g_passed << " passed, " << g_failed
            << " failed.\n";
  return g_failed == 0 ? EXIT_SUCCESS : EXIT_FAILURE;
}
