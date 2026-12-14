// Native QNX 8.0 MCAP inspection & real IEEE CRC32 verification utility (`qnx_mcap_info`).
// Built directly on the ports/mcap C++17 port — runs natively on QNX 8.0 QEMU / Pi 5
// with zero Python or host dependencies.

#define MCAP_IMPLEMENTATION
#include <mcap/reader.hpp>
// Also brings in mcap/crc32.hpp, through writer.inl. That header has no include guard,
// so including it here as well would define everything in it twice.
#include <mcap/writer.hpp>

#include <unistd.h>

#include <algorithm>
#include <cstdio>
#include <cstdlib>
#include <iomanip>
#include <iostream>
#include <map>
#include <optional>
#include <sstream>
#include <string>
#include <string_view>
#include <unordered_map>

namespace {

void print_usage(std::ostream& os, const char* prog) {
  os << "Usage: " << prog << " [--verify-crc] [--topic <name>] <file.mcap>\n"
     << "       " << prog << " --recover <out.mcap> <damaged.mcap>\n";
}

// Value of a top-level string field in a flat JSON object, unescaped. Enough for
// foxglove.Log payloads; avoids pulling a JSON library onto the target.
bool json_string_field(std::string_view json, std::string_view key, std::string* out) {
  const std::string needle = "\"" + std::string(key) + "\":\"";
  size_t pos = json.find(needle);
  if (pos == std::string_view::npos) return false;
  out->clear();
  for (size_t i = pos + needle.size(); i < json.size(); ++i) {
    char c = json[i];
    if (c == '"') return true;
    if (c != '\\' || i + 1 >= json.size()) {
      out->push_back(c);
      continue;
    }
    char e = json[++i];
    switch (e) {
      case 'n': out->push_back('\n'); break;
      case 't': out->push_back('\t'); break;
      case 'r': break;
      case 'u':
        if (i + 4 < json.size()) {
          unsigned long cp = std::strtoul(std::string(json.substr(i + 1, 4)).c_str(), nullptr, 16);
          out->push_back(cp < 0x80 ? static_cast<char>(cp) : '?');
          i += 4;
        }
        break;
      default: out->push_back(e); break;
    }
  }
  return false;
}

std::string json_number_field(std::string_view json, std::string_view key) {
  const std::string needle = "\"" + std::string(key) + "\":";
  size_t pos = json.find(needle);
  if (pos == std::string_view::npos) return "";
  size_t start = pos + needle.size();
  size_t end = json.find_first_of(",}", start);
  return std::string(json.substr(start, end == std::string_view::npos ? end : end - start));
}

// CRC-32 of file bytes [begin, end), read in 1 MiB blocks.
bool crc_of_range(mcap::IReadable& src, uint64_t begin, uint64_t end, uint32_t* out) {
  uint32_t crc = mcap::internal::CRC32_INIT;
  for (uint64_t pos = begin; pos < end;) {
    const uint64_t want = std::min<uint64_t>(end - pos, 1u << 20);
    std::byte* data = nullptr;
    if (src.read(&data, pos, want) != want || data == nullptr) return false;
    crc = mcap::internal::crc32Update(crc, data, want);
    pos += want;
  }
  *out = mcap::internal::crc32Final(crc);
  return true;
}

// Checks a whole-section CRC the writer stored (0 means "not recorded").
// Returns the number of errors (0 or 1).
uint64_t check_section_crc(mcap::IReadable& src, const char* label, uint64_t begin, uint64_t end,
                           uint32_t expected) {
  std::cout << label;
  if (expected == 0) {
    std::cout << "not recorded\n";
    return 0;
  }
  uint32_t actual = 0;
  if (!crc_of_range(src, begin, end, &actual)) {
    std::cout << "FAIL (could not read bytes " << begin << "-" << end << ")\n";
    return 1;
  }
  if (actual != expected) {
    std::cout << "FAIL (expected=0x" << std::hex << expected << " actual=0x" << actual << std::dec
              << ")\n";
    return 1;
  }
  std::cout << "PASS\n";
  return 0;
}

// Decompresses a chunk and checks the CRC its writer stored over the uncompressed records.
class ChunkChecker {
 public:
  enum class Result { kVerified, kNoCrc, kBad };

  // On kBad, *error is a one-line reason.
  Result check(const mcap::Chunk& chunk, std::string* error) {
    const std::byte* raw_bytes = nullptr;
    uint64_t raw_len = 0;
    if (chunk.compression.empty() || chunk.compression == "none") {
      raw_bytes = chunk.records;
      raw_len = chunk.compressedSize;
    } else if (chunk.compression == "lz4") {
#ifndef MCAP_COMPRESSION_NO_LZ4
      auto st = lz4_.decompressAll(chunk.records, chunk.compressedSize, chunk.uncompressedSize,
                                   &buf_);
      if (!st.ok()) {
        *error = "[CRC/LZ4 ERROR] " + st.message;
        return Result::kBad;
      }
      raw_bytes = buf_.data();
      raw_len = buf_.size();
#else
      *error = "[CRC/LZ4 ERROR] Binary built without LZ4 support";
      return Result::kBad;
#endif
    } else if (chunk.compression == "zstd") {
#ifndef MCAP_COMPRESSION_NO_ZSTD
      auto st = mcap::ZStdReader::DecompressAll(chunk.records, chunk.compressedSize,
                                                chunk.uncompressedSize, &buf_);
      if (!st.ok()) {
        *error = "[CRC/ZSTD ERROR] " + st.message;
        return Result::kBad;
      }
      raw_bytes = buf_.data();
      raw_len = buf_.size();
#else
      *error = "[CRC/ZSTD ERROR] Binary built without Zstd support";
      return Result::kBad;
#endif
    } else {
      *error = "[CRC ERROR] Unknown compression: " + chunk.compression;
      return Result::kBad;
    }

    // A CRC of 0 means the writer did not compute one: nothing was checked.
    if (chunk.uncompressedCrc == 0) return Result::kNoCrc;
    const uint32_t calc = mcap::internal::crc32Final(
        mcap::internal::crc32Update(mcap::internal::CRC32_INIT, raw_bytes, raw_len));
    if (calc != chunk.uncompressedCrc) {
      std::ostringstream os;
      os << "[CRC MISMATCH] expected=0x" << std::hex << chunk.uncompressedCrc << " actual=0x"
         << calc;
      *error = os.str();
      return Result::kBad;
    }
    return Result::kVerified;
  }

 private:
#ifndef MCAP_COMPRESSION_NO_LZ4
  mcap::LZ4Reader lz4_;
#endif
  mcap::ByteArray buf_;
};

// The compression of the first chunk, or "" if there is none.
std::string first_chunk_compression(mcap::IReadable& src) {
  std::string found;
  bool done = false;
  mcap::TypedRecordReader tr(src, 8);
  tr.onChunk = [&](const mcap::Chunk& chunk, mcap::ByteOffset) {
    found = chunk.compression;
    done = true;
  };
  while (!done && tr.next()) {
  }
  return found;
}

// Rewrites what is intact in a recording into a new, indexed MCAP file. A recorder that is
// killed or loses power leaves its live file without the DataEnd, summary and Footer
// records, and possibly with a half-written last chunk. Every complete chunk was fsync'd
// when written, so its messages can be kept; a chunk that fails its CRC is dropped whole.
// The output says what was done in a "flightrec_recovery" metadata record.
int recover(const std::string& in_path, const std::string& out_path) {
  const std::string tmp_path = out_path + ".partial";
  for (const std::string& p : {out_path, tmp_path}) {
    if (::access(p.c_str(), F_OK) == 0) {
      std::cerr << "[qnx_mcap_info] " << p << " already exists; not overwriting it\n";
      return 2;
    }
  }

  mcap::McapReader reader;
  auto st = reader.open(in_path);
  if (!st.ok()) {
    std::cerr << "[qnx_mcap_info] Failed to open " << in_path << ": " << st.message << "\n";
    return EXIT_FAILURE;
  }
  mcap::IReadable& src = *reader.dataSource();
  const uint64_t file_size = src.size();

  const std::string in_compression = first_chunk_compression(src);
  mcap::Compression out_compression = mcap::Compression::None;
  std::string out_compression_name = "uncompressed";
#ifndef MCAP_COMPRESSION_NO_LZ4
  if (in_compression == "lz4") {
    out_compression = mcap::Compression::Lz4;
    out_compression_name = "lz4";
  }
#endif
#ifndef MCAP_COMPRESSION_NO_ZSTD
  if (in_compression == "zstd") {
    out_compression = mcap::Compression::Zstd;
    out_compression_name = "zstd";
  }
#endif

  mcap::McapWriter writer;
  bool writer_open = false;
  std::string fatal;
  std::string profile;
  std::string library;
  auto open_writer = [&]() {
    if (writer_open || !fatal.empty()) return writer_open;
    mcap::McapWriterOptions opts(profile);
    opts.library = "qnx_mcap_info --recover" + (library.empty() ? "" : " (" + library + ")");
    opts.compression = out_compression;
    opts.enableDataCRC = true;  // off by default upstream; the recorder's own files have it
    auto s = writer.open(tmp_path, opts);
    if (!s.ok()) {
      fatal = "cannot create " + tmp_path + ": " + s.message;
      return false;
    }
    writer_open = true;
    return true;
  };

  std::unordered_map<mcap::SchemaId, mcap::SchemaId> schema_ids;
  std::unordered_map<mcap::ChannelId, mcap::ChannelId> channel_ids;
  ChunkChecker checker;
  std::optional<mcap::ByteOffset> bad_chunk;
  uint64_t chunks_kept = 0, chunks_without_crc = 0, chunks_dropped = 0;
  uint64_t messages = 0, orphaned = 0, metadata = 0, attachments = 0;
  bool footer_seen = false;

  mcap::TypedRecordReader tr(src, 8);
  // Records inside a chunk report the chunk's file offset plus their offset within it.
  auto in_bad_chunk = [&](mcap::ByteOffset offset, std::optional<mcap::ByteOffset> in_chunk) {
    return in_chunk.has_value() && bad_chunk.has_value() && offset == *bad_chunk;
  };
  tr.onHeader = [&](const mcap::Header& h, mcap::ByteOffset) {
    profile = h.profile;
    library = h.library;
  };
  tr.onFooter = [&](const mcap::Footer&, mcap::ByteOffset) { footer_seen = true; };
  tr.onChunk = [&](const mcap::Chunk& chunk, mcap::ByteOffset offset) {
    std::string why;
    switch (checker.check(chunk, &why)) {
      case ChunkChecker::Result::kBad:
        ++chunks_dropped;
        bad_chunk = offset;
        std::cout << "  Dropped chunk at byte " << offset << ": " << why << "\n";
        break;
      case ChunkChecker::Result::kNoCrc:
        ++chunks_without_crc;
        ++chunks_kept;
        break;
      case ChunkChecker::Result::kVerified:
        ++chunks_kept;
        break;
    }
  };
  tr.onSchema = [&](const mcap::SchemaPtr schema, mcap::ByteOffset offset,
                    std::optional<mcap::ByteOffset> in_chunk) {
    if (in_bad_chunk(offset, in_chunk) || schema_ids.count(schema->id) || !open_writer()) return;
    mcap::Schema copy(schema->name, schema->encoding, schema->data);
    writer.addSchema(copy);
    schema_ids[schema->id] = copy.id;
  };
  tr.onChannel = [&](const mcap::ChannelPtr channel, mcap::ByteOffset offset,
                     std::optional<mcap::ByteOffset> in_chunk) {
    if (in_bad_chunk(offset, in_chunk) || channel_ids.count(channel->id) || !open_writer()) return;
    mcap::SchemaId schema_id = 0;
    if (channel->schemaId != 0) {
      auto it = schema_ids.find(channel->schemaId);
      if (it == schema_ids.end()) return;  // its schema was in a dropped chunk
      schema_id = it->second;
    }
    mcap::Channel copy(channel->topic, channel->messageEncoding, schema_id, channel->metadata);
    writer.addChannel(copy);
    channel_ids[channel->id] = copy.id;
  };
  tr.onMessage = [&](const mcap::Message& message, mcap::ByteOffset offset,
                     std::optional<mcap::ByteOffset> in_chunk) {
    if (in_bad_chunk(offset, in_chunk) || !open_writer()) return;
    auto it = channel_ids.find(message.channelId);
    if (it == channel_ids.end()) {
      ++orphaned;
      return;
    }
    mcap::Message copy = message;
    copy.channelId = it->second;
    auto s = writer.write(copy);
    if (!s.ok()) {
      fatal = "writing a message failed: " + s.message;
      return;
    }
    ++messages;
  };
  tr.onMetadata = [&](const mcap::Metadata& md, mcap::ByteOffset) {
    if (!open_writer()) return;
    auto s = writer.write(md);
    if (!s.ok()) {
      fatal = "writing metadata failed: " + s.message;
      return;
    }
    ++metadata;
  };
  tr.onAttachment = [&](const mcap::Attachment& att, mcap::ByteOffset) {
    if (!open_writer()) return;
    mcap::Attachment copy = att;
    auto s = writer.write(copy);
    if (!s.ok()) {
      fatal = "writing an attachment failed: " + s.message;
      return;
    }
    ++attachments;
  };

  // End of the last record read whole. The walk stops at a half-written record without
  // moving past it, so everything from here to the end of the file is that record.
  uint64_t complete_end = 8;
  while (fatal.empty() && tr.next()) {
    complete_end = std::max<uint64_t>(complete_end, std::min<uint64_t>(tr.offset(), file_size));
  }
  const uint64_t lost_tail = footer_seen ? 0 : file_size - complete_end;
  const std::string stop_reason = tr.status().ok() ? "end of file" : tr.status().message;

  if (fatal.empty() && !open_writer()) {
    fatal = "nothing to recover";
  }
  if (!fatal.empty()) {
    if (writer_open) writer.close();
    std::remove(tmp_path.c_str());
    std::cerr << "[qnx_mcap_info] Recovery failed: " << fatal << "\n";
    return EXIT_FAILURE;
  }

  const std::string source_name = in_path.substr(in_path.find_last_of('/') + 1);
  mcap::Metadata provenance;
  provenance.name = "flightrec_recovery";
  provenance.metadata = {
      {"source_file", source_name},
      {"source_bytes", std::to_string(file_size)},
      {"source_had_footer", footer_seen ? "true" : "false"},
      {"lost_tail_bytes", std::to_string(lost_tail)},
      {"chunks_kept", std::to_string(chunks_kept)},
      {"chunks_without_crc", std::to_string(chunks_without_crc)},
      {"chunks_dropped_crc", std::to_string(chunks_dropped)},
      {"messages_recovered", std::to_string(messages)},
      {"messages_orphaned", std::to_string(orphaned)},
      {"stopped_because", stop_reason},
  };
  auto ps = writer.write(provenance);
  writer.close();
  if (!ps.ok()) {
    std::remove(tmp_path.c_str());
    std::cerr << "[qnx_mcap_info] Recovery failed: writing metadata: " << ps.message << "\n";
    return EXIT_FAILURE;
  }

  // The writer does not report failed writes (e.g. a full disk): read the result back.
  mcap::McapReader check;
  bool readable = check.open(tmp_path).ok() &&
                  check.readSummary(mcap::ReadSummaryMethod::NoFallbackScan).ok() &&
                  check.statistics().has_value() && check.statistics()->messageCount == messages;
  check.close();
  if (!readable || std::rename(tmp_path.c_str(), out_path.c_str()) != 0) {
    std::remove(tmp_path.c_str());
    std::cerr << "[qnx_mcap_info] Recovery failed: " << out_path
              << " could not be written and read back\n";
    return EXIT_FAILURE;
  }

  std::cout << "=== qnx_mcap_info --recover ===\n"
            << "Input        : " << in_path << " (" << file_size << " bytes, "
            << (footer_seen ? "complete: it has a Footer" : "no Footer: the writer never closed it")
            << ")\n"
            << "Kept         : " << messages << " messages in " << chunks_kept << " chunks";
  if (chunks_without_crc > 0) std::cout << " (" << chunks_without_crc << " without a CRC)";
  std::cout << ", " << channel_ids.size() << " channels, " << metadata << " metadata, "
            << attachments << " attachments\n"
            << "Lost         : " << chunks_dropped << " chunks that failed CRC, " << orphaned
            << " messages whose channel was in a dropped chunk, " << lost_tail
            << " bytes of a half-written record at the end\n"
            << "Output       : " << out_path << " (" << out_compression_name
            << " chunks, indexed, with a flightrec_recovery metadata record)\n"
            << "Check it     : qnx_mcap_info --verify-crc " << out_path << "\n";
  return EXIT_SUCCESS;
}

const char* log_level_name(const std::string& level) {
  static const char* const kNames[] = {"UNKNOWN", "DEBUG", "INFO", "WARNING", "ERROR", "FATAL"};
  int n = std::atoi(level.c_str());
  return (n >= 0 && n <= 5) ? kNames[n] : "UNKNOWN";
}

// Prints every message on one topic. foxglove.Log JSON is shown as readable text so a
// recovered ASan report can be read on the target without copying the file to a host.
int dump_topic(mcap::McapReader& reader, const std::string& topic, mcap::Timestamp t0) {
  bool found = false;
  for (const auto& kv : reader.channels()) {
    if (kv.second && kv.second->topic == topic) found = true;
  }
  if (!found) {
    std::cerr << "[qnx_mcap_info] No channel with topic '" << topic << "'\n";
    return EXIT_FAILURE;
  }

  mcap::ReadMessageOptions opts;
  opts.topicFilter = [&](std::string_view t) { return t == topic; };
  uint64_t count = 0;
  uint64_t read_errors = 0;
  std::cout << "\nMessages on " << topic << ":\n";
  auto view = reader.readMessages(
      [&](const mcap::Status& err) {
        std::cerr << "  [READ ERROR] " << err.message << "\n";
        ++read_errors;
      },
      opts);
  for (const auto& mv : view) {
    ++count;
    const double rel_s =
        mv.message.logTime >= t0 ? static_cast<double>(mv.message.logTime - t0) / 1e9 : 0.0;
    std::cout << "--- [" << std::fixed << std::setprecision(4) << rel_s << " s] ";
    std::string_view payload(reinterpret_cast<const char*>(mv.message.data), mv.message.dataSize);
    std::string text;
    if (mv.channel->messageEncoding == "json" && mv.schema && mv.schema->name == "foxglove.Log" &&
        json_string_field(payload, "message", &text)) {
      std::string name;
      json_string_field(payload, "name", &name);
      std::cout << log_level_name(json_number_field(payload, "level")) << " " << name << "\n"
                << text << "\n";
    } else if (mv.channel->messageEncoding == "json") {
      std::cout << payload << "\n";
    } else {
      std::cout << mv.message.dataSize << " bytes (" << mv.channel->messageEncoding << ")\n";
    }
  }
  std::cout << "(" << count << " messages)\n";
  return read_errors == 0 ? EXIT_SUCCESS : EXIT_FAILURE;
}

}  // namespace

int main(int argc, char** argv) {
  bool verify_crc = false;
  std::string path;
  std::string topic;
  std::string recover_out;

  for (int i = 1; i < argc; ++i) {
    std::string a = argv[i];
    if (a == "--verify-crc") {
      verify_crc = true;
    } else if (a == "--topic" && i + 1 < argc) {
      topic = argv[++i];
    } else if (a == "--recover" && i + 1 < argc) {
      recover_out = argv[++i];
    } else if (a == "-h" || a == "--help") {
      print_usage(std::cout, argv[0]);
      return EXIT_SUCCESS;
    } else if (!a.empty() && a[0] == '-') {
      // A misspelt --verify-crc used to be taken as the file name and skip verification.
      std::cerr << "[qnx_mcap_info] Unknown option or missing value: " << a << "\n";
      print_usage(std::cerr, argv[0]);
      return 2;
    } else if (!path.empty()) {
      std::cerr << "[qnx_mcap_info] Give one file (got " << path << " and " << a << ")\n";
      return 2;
    } else {
      path = a;
    }
  }

  if (path.empty()) {
    print_usage(std::cerr, argv[0]);
    return EXIT_FAILURE;
  }
  if (!recover_out.empty()) {
    if (verify_crc || !topic.empty()) {
      std::cerr << "[qnx_mcap_info] --recover cannot be combined with other options\n";
      return 2;
    }
    return recover(path, recover_out);
  }

  mcap::McapReader reader;
  auto st = reader.open(path);
  if (!st.ok()) {
    std::cerr << "[qnx_mcap_info] Failed to open " << path << ": " << st.message << "\n";
    return EXIT_FAILURE;
  }

  st = reader.readSummary(mcap::ReadSummaryMethod::AllowFallbackScan);
  if (!st.ok()) {
    std::cerr << "[qnx_mcap_info] Failed to read summary: " << st.message << "\n";
    reader.close();
    return EXIT_FAILURE;
  }

  const auto& hdr = reader.header();
  const auto& stats = reader.statistics();
  const auto& schemas = reader.schemas();
  const auto& channels = reader.channels();

  std::cout << "=== QNX MCAP Inspector (`qnx_mcap_info`) ===\n";
  std::cout << "File        : " << path << "\n";
  if (hdr.has_value()) {
    std::cout << "Library     : " << hdr->library << "\n";
    std::cout << "Profile     : " << hdr->profile << "\n";
  }

  if (stats.has_value()) {
    double dur_s = 0.0;
    if (stats->messageEndTime >= stats->messageStartTime) {
      dur_s = static_cast<double>(stats->messageEndTime - stats->messageStartTime) / 1e9;
    }
    std::cout << std::fixed << std::setprecision(3)
              << "Duration    : " << dur_s << " s\n"
              << "Messages    : " << stats->messageCount << "\n"
              << "Chunks      : " << stats->chunkCount << "\n"
              << "Channels    : " << stats->channelCount
              << " | Schemas: " << stats->schemaCount
              << " | Metadata: " << stats->metadataCount
              << " | Attachments: " << stats->attachmentCount << "\n";
  }

  std::cout << "\nChannels:\n";
  std::cout << "  ID  | Topic                     | Schema                    | Encoding | Count\n";
  std::cout << "  ----+---------------------------+---------------------------+----------+------\n";
  for (const auto& kv : channels) {
    const auto& ch = kv.second;
    std::string sch_name = "(none)";
    auto sit = schemas.find(ch->schemaId);
    if (sit != schemas.end() && sit->second) {
      sch_name = sit->second->name;
    }
    uint64_t cnt = 0;
    if (stats.has_value()) {
      auto cit = stats->channelMessageCounts.find(ch->id);
      if (cit != stats->channelMessageCounts.end()) cnt = cit->second;
    }
    std::cout << "  " << std::setw(3) << ch->id << " | "
              << std::left << std::setw(25) << ch->topic << " | "
              << std::setw(25) << sch_name << " | "
              << std::setw(8) << ch->messageEncoding << " | "
              << std::right << cnt << "\n";
  }

  const auto& meta_idx = reader.metadataIndexes();
  if (!meta_idx.empty()) {
    std::cout << "\nMetadata records: " << meta_idx.size() << "\n";
    for (const auto& kv : meta_idx) {
      std::cout << "  - " << kv.first << "\n";
    }
  }

  if (!topic.empty()) {
    const mcap::Timestamp t0 = stats.has_value() ? stats->messageStartTime : 0;
    if (dump_topic(reader, topic, t0) != EXIT_SUCCESS) {
      reader.close();
      return EXIT_FAILURE;
    }
  }

  if (verify_crc) {
    uint64_t chunks_checked = 0;
    uint64_t chunks_without_crc = 0;
    uint64_t crc_errors = 0;
    uint64_t read_count = 0;
    uint64_t read_errors = 0;

    // 1. Real IEEE CRC32 verification on every Chunk (uncompressed, LZ4, or Zstd)
    //    plus trailing Footer + Magic validation via TypedRecordReader.
    mcap::IReadable* src = reader.dataSource();
    if (src == nullptr) {
      std::cerr << "  [CRC ERROR] Missing data source\n";
      reader.close();
      return EXIT_FAILURE;
    }

    mcap::TypedRecordReader tr(*src, 8);
    ChunkChecker checker;
    tr.onChunk = [&](const mcap::Chunk& chunk, mcap::ByteOffset) {
      std::string why;
      switch (checker.check(chunk, &why)) {
        case ChunkChecker::Result::kBad:
          std::cerr << "  " << why << "\n";
          ++crc_errors;
          break;
        case ChunkChecker::Result::kNoCrc:
          ++chunks_without_crc;
          break;
        case ChunkChecker::Result::kVerified:
          ++chunks_checked;
          break;
      }
    };
    bool data_end_seen = false;
    mcap::ByteOffset data_end_offset = 0;
    uint32_t data_section_crc = 0;
    tr.onDataEnd = [&](const mcap::DataEnd& de, mcap::ByteOffset offset) {
      data_end_seen = true;
      data_end_offset = offset;
      data_section_crc = de.dataSectionCrc;
    };
    bool footer_seen = false;
    mcap::ByteOffset footer_offset = 0;
    mcap::Footer footer;
    tr.onFooter = [&](const mcap::Footer& f, mcap::ByteOffset offset) {
      footer_seen = true;
      footer_offset = offset;
      footer = f;
    };

    while (tr.next()) {
    }
    if (!tr.status().ok()) {
      std::cerr << "  [RECORD STREAM ERROR] " << tr.status().message << "\n";
      ++crc_errors;
    }

    // Chunk CRCs cover only chunk contents; these two cover everything else, e.g.
    // schemas, channels and metadata outside chunks, and the summary's indexes.
    std::cout << "\n";
    if (data_end_seen) {
      crc_errors += check_section_crc(*src, "Data section CRC  : ", 0, data_end_offset,
                                      data_section_crc);
    } else {
      std::cout << "Data section CRC  : FAIL (no DataEnd record)\n";
      ++crc_errors;
    }
    if (footer_seen) {
      // From the summary start (or the footer itself) through the footer's summary_offset_start.
      const uint64_t begin = footer.summaryStart != 0 ? footer.summaryStart : footer_offset;
      const uint64_t end = footer_offset + 1 + 8 + 8 + 8;
      crc_errors += check_section_crc(*src, "Summary CRC       : ", begin, end, footer.summaryCrc);
    } else {
      std::cout << "Summary CRC       : FAIL (no Footer record)\n";
      ++crc_errors;
    }

    // 2. Also verify full message decoding across all channels
    auto view = reader.readMessages([&](const mcap::Status& err) {
      std::cerr << "  [READ ERROR] " << err.message << "\n";
      ++read_errors;
    });
    for (const auto& mv : view) {
      (void)mv;
      ++read_count;
    }

    const uint64_t total_errors = crc_errors + read_errors;
    std::cout << "\nCRC32 Verification: " << chunks_checked << " chunks CRC-verified, ";
    if (chunks_without_crc > 0) {
      std::cout << chunks_without_crc << " chunks without a CRC (not checked), ";
    }
    std::cout << read_count << " messages decoded, " << total_errors << " errors -> "
              << (total_errors == 0 ? "PASS" : "FAIL") << "\n";
    reader.close();
    return total_errors == 0 ? EXIT_SUCCESS : EXIT_FAILURE;
  }

  reader.close();
  return EXIT_SUCCESS;
}
