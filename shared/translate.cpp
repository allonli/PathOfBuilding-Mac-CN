// Helsinki-NLP/opus-mt-en-zh，单句 CPU 推理。只处理展示用文本。
#ifdef _WIN32
#define NOMINMAX
#include <windows.h>
#define ORT_API_MANUAL_INIT
#endif
#include <filesystem>
#include <onnxruntime_cxx_api.h>
#include <algorithm>
#include <cstdint>
#include <cstring>
#include <fstream>
#include <limits>
#include <memory>
#include <stdexcept>
#include <string>
#include <string_view>
#include <unordered_map>
#include <vector>

namespace {
constexpr int64_t eos = 0, unknown = 1, simplifiedChinese = 5, pad = 65000;
constexpr std::string_view space = "▁";

class Vocabulary {
    struct Piece { std::string text; double score; };
    std::vector<Piece> pieces;
    std::unordered_map<std::string_view, size_t> lookup;
    size_t longest = 0;

public:
    explicit Vocabulary(const std::string& path) {
        std::ifstream file(path);
        std::string line;
        while (std::getline(file, line)) {
            auto tab = line.rfind('\t');
            if (!tab || tab == std::string::npos) throw std::runtime_error("Invalid vocabulary");
            pieces.push_back({line.substr(0, tab), std::stod(line.substr(tab + 1))});
        }
        if (pieces.size() != pad + 1 || pieces[simplifiedChinese].text != ">>cmn_Hans<<" ||
            pieces[eos].text != "</s>" || pieces[pad].text != "<pad>")
            throw std::runtime_error("Unexpected vocabulary");
        lookup.reserve(pieces.size());
        // 特殊标记和没有源语言分数的目标词只用于解码。
        for (size_t id = 0; id < pieces.size(); ++id) {
            auto& p = pieces[id];
            if (p.score >= 0 || p.score <= -100) continue;
            lookup.emplace(p.text, id);
            longest = std::max(longest, p.text.size());
        }
    }

    std::vector<int64_t> encode(const char* text) const {
        std::string input;
        bool boundary = true;
        for (; *text; ++text) {
            if (static_cast<unsigned char>(*text) <= 32) {
                boundary = true;
                continue;
            }
            if (boundary) input += space;
            boundary = false;
            input += *text;
        }
        // Unigram 分词保留到每个 UTF-8 字符边界的最高分路径。
        struct Step {
            double score = -std::numeric_limits<double>::infinity();
            size_t from = 0;
            int64_t id = 0;
        };
        std::vector<Step> best(input.size() + 1);
        best.front().score = 0;
        for (size_t i = 0; i < input.size();) {
            size_t next = i + 1;
            while (next < input.size() && (input[next] & 0xc0) == 0x80) ++next;
            auto relax = [&](size_t end, int64_t id, double score) {
                if (best[i].score + score > best[end].score)
                    best[end] = {best[i].score + score, i, id};
            };
            relax(next, unknown, -100);
            const auto limit = std::min(i + longest, input.size());
            for (size_t end = next; end <= limit; ++end) {
                auto it = lookup.find(std::string_view(input.data() + i, end - i));
                if (it != lookup.end()) relax(end, it->second, pieces[it->second].score);
            }
            i = next;
        }
        std::vector<int64_t> ids{eos};
        for (size_t end = input.size(); end; end = best[end].from) {
            auto id = best[end].id;
            if (id != unknown || ids.back() != unknown) ids.push_back(id);
        }
        ids.push_back(simplifiedChinese);
        std::reverse(ids.begin(), ids.end());
        return ids;
    }

    const std::string& decode(int64_t id) const { return pieces.at(id).text; }
};

class Translator {
    Vocabulary vocab;
    Ort::Env env{ORT_LOGGING_LEVEL_ERROR, "PoB2"};
    Ort::Session encoder{nullptr}, decoder{nullptr};
    Ort::MemoryInfo memory = Ort::MemoryInfo::CreateCpu(OrtArenaAllocator, OrtMemTypeDefault);
    std::vector<std::string> inputs, outputs;
    std::vector<const char*> inputNames, outputNames;

public:
    const std::string root;

    explicit Translator(const std::string& path) : vocab(path + "/vocab.tsv"), root(path) {
        Ort::SessionOptions options;
        options.SetIntraOpNumThreads(2);
        options.SetInterOpNumThreads(1);
        options.AddConfigEntry("session.intra_op.allow_spinning", "0");
        options.AddConfigEntry("session.inter_op.allow_spinning", "0");
        encoder = Ort::Session(env, std::filesystem::u8path(root + "/encoder_model_quantized.onnx").c_str(), options);
        decoder = Ort::Session(env, std::filesystem::u8path(root + "/decoder_model_merged_quantized.onnx").c_str(), options);
        inputs = decoder.GetInputNames();
        outputs = decoder.GetOutputNames();
        if (inputs.size() != 28 || outputs.size() != 25 || inputs.back() != "use_cache_branch"
            || outputs.front() != "logits")
            throw std::runtime_error("Unexpected decoder");
        for (auto& s : inputs) inputNames.push_back(s.c_str());
        for (auto& s : outputs) outputNames.push_back(s.c_str());
    }

    std::string translate(const char* english) {
        auto ids = vocab.encode(english);
        if (ids.size() == 2) return {};
        if (ids.size() > 512) throw std::length_error("Source too long");

        std::vector<int64_t> mask(ids.size(), 1);
        const int64_t shape[] = {1, static_cast<int64_t>(ids.size())};
        const char* encNames[] = {"input_ids", "attention_mask"};
        const char* encOutput[] = {"last_hidden_state"};
        Ort::Value tokens[] = {
            Ort::Value::CreateTensor(memory, ids.data(), ids.size(), shape, 2),
            Ort::Value::CreateTensor(memory, mask.data(), mask.size(), shape, 2)
        };
        Ort::RunOptions run;
        auto hidden = encoder.Run(run, encNames, tokens, 2, encOutput, 1);

        bool cached = false;
        int64_t token = pad;
        const int64_t one[] = {1, 1}, empty[] = {1, 8, 0, 64};
        float dummy = 0;
        std::vector<Ort::Value> args;
        args.reserve(inputs.size());
        args.emplace_back(std::move(tokens[1]));
        args.emplace_back(Ort::Value::CreateTensor(memory, &token, 1, one, 2));
        args.emplace_back(std::move(hidden[0]));
        while (args.size() < inputs.size() - 1)
            args.emplace_back(Ort::Value::CreateTensor(memory, &dummy, 0, empty, 4));
        args.emplace_back(Ort::Value::CreateTensor(memory, &cached, 1, one, 1));

        const size_t limit = std::min<size_t>(128, 2 * ids.size() + 20);
        std::string result;
        for (size_t i = 0; i < limit; ++i) {
            auto values = decoder.Run(run, inputNames.data(), args.data(), args.size(),
                                      outputNames.data(), outputNames.size());
            if (values[0].GetTensorTypeAndShapeInfo().GetElementCount() != pad + 1)
                throw std::runtime_error("Invalid logits");
            auto logits = values[0].GetTensorData<float>();
            token = std::max_element(logits, logits + pad) - logits;
            if (token == eos) break;
            if (i + 1 == limit) return {}; // 不把生成到长度上限的残句作为完整说明显示。
            result += vocab.decode(token);
            // 首次生成后固定编码器的键值，只更新解码器缓存。
            for (size_t j = 1; j < values.size(); ++j)
                if (!cached || inputs[j + 2].find(".decoder.") != std::string::npos)
                    args[j + 2] = std::move(values[j]);
            cached = true;
        }
        for (size_t pos = 0; (pos = result.find(space, pos)) != std::string::npos; ++pos)
            result.replace(pos, space.size(), " ");
        result.erase(0, result.find_first_not_of(' '));
        result.erase(result.find_last_not_of(' ') + 1);
        return result;
    }
};
} // namespace

static thread_local std::unique_ptr<Translator> model;
// 在推理线程返回前释放会话，避免在 Windows 加载器锁内析构。
extern "C" void release_model() { model.reset(); }

extern "C" int translate_local(const char* root, const char* english, char* output, int capacity) {
    if (!output || capacity < 1) return -1;
    output[0] = '\0';
    if (!root || !*root || !english) return -1;
    if (!*english) return 0;
    try {
        // 后台线程常驻复用模型，在退出时释放会话和环境，避免与应用静态析构交错。
#ifdef _WIN32
        // 系统可能也安装了同名的旧版 DLL，只使用安装包内校验过的版本。
        static const auto module = LoadLibraryExW(std::filesystem::absolute(L"onnxruntime.dll").c_str(),
            nullptr, LOAD_LIBRARY_SEARCH_DLL_LOAD_DIR | LOAD_LIBRARY_SEARCH_SYSTEM32);
        if (!module) return -3;
        if (!model) {
            const auto base = reinterpret_cast<decltype(&OrtGetApiBase)>(GetProcAddress(module, "OrtGetApiBase"));
            if (!base) return -3;
            const auto api = base()->GetApi(ORT_API_VERSION);
            if (!api) return -3;
            Ort::InitApi(api);
        }
#endif
        if (!model || model->root != root) model = std::make_unique<Translator>(root);
        auto result = model->translate(english);
        if (result.size() >= static_cast<size_t>(capacity)) return -2;
        std::memcpy(output, result.c_str(), result.size() + 1);
        return static_cast<int>(result.size());
    } catch (...) {
        return -3;
    }
}
