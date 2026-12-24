#define WIN32_LEAN_AND_MEAN
#define NOMINMAX
#include <windows.h>
#include <sddl.h>
#include <algorithm>
#include <string>

// 进程只创建一个本机管道实例。每帧处理至多一条请求，不用同步等待客户端。
namespace {
constexpr DWORD maxRequest = 65536;
HANDLE channel = INVALID_HANDLE_VALUE;
enum class State { Listening, Reading, Pending, Writing, Draining };
State state = State::Listening;
ULONGLONG deadline;
char input[maxRequest + 2];
DWORD used;
std::string output;
size_t sent;

std::wstring currentSid() {
    HANDLE token;
    if (!OpenProcessToken(GetCurrentProcess(), TOKEN_QUERY, &token)) return {};
    struct { TOKEN_USER user; BYTE sid[SECURITY_MAX_SID_SIZE]; } info{};
    DWORD size;
    const BOOL ok = GetTokenInformation(token, TokenUser, &info, sizeof(info), &size);
    CloseHandle(token);
    LPWSTR ptr;
    if (!ok || !ConvertSidToStringSidW(info.user.User.Sid, &ptr)) return {};
    std::wstring result(ptr);
    LocalFree(ptr);
    return result;
}

void reset() {
    if (channel != INVALID_HANDLE_VALUE) DisconnectNamedPipe(channel);
    state = State::Listening;
    used = 0;
    output.clear();
    sent = 0;
}

void writePart() {
    DWORD count = 0;
    const auto wanted = DWORD(std::min<size_t>(65536, output.size() - sent));
    if (!WriteFile(channel, output.data() + sent, wanted, &count, nullptr)) return reset();
    sent += count;
    // 让客户端读完后主动关闭管道，防止 DisconnectNamedPipe 丢弃未读数据。
    if (sent == output.size()) state = State::Draining;
}
}

#define API extern "C" __declspec(dllexport)
API int cn_mcp_start() {
    if (channel != INVALID_HANDLE_VALUE) return 1;
    const auto sid = currentSid();
    if (sid.empty()) return 0;
    PSECURITY_DESCRIPTOR descriptor = nullptr;
    const auto sddl = L"O:" + sid + L"D:P(A;;GA;;;" + sid + L")";
    if (!ConvertStringSecurityDescriptorToSecurityDescriptorW(sddl.c_str(),
            SDDL_REVISION_1, &descriptor, nullptr)) return 0;
    SECURITY_ATTRIBUTES sa{sizeof(SECURITY_ATTRIBUTES), descriptor, FALSE};
    const auto name = L"\\\\.\\pipe\\PoB2-Bilingual-" + sid;
    channel = CreateNamedPipeW(name.c_str(), PIPE_ACCESS_DUPLEX | FILE_FLAG_FIRST_PIPE_INSTANCE,
        PIPE_TYPE_BYTE | PIPE_READMODE_BYTE | PIPE_NOWAIT | PIPE_REJECT_REMOTE_CLIENTS,
        1, 65536, maxRequest + 1, 100, &sa);
    LocalFree(descriptor);
    return channel != INVALID_HANDLE_VALUE;
}

API void cn_mcp_stop() {
    if (channel == INVALID_HANDLE_VALUE) return;
    reset();
    CloseHandle(channel);
    channel = INVALID_HANDLE_VALUE;
}

API const char* cn_mcp_read() {
    if (channel == INVALID_HANDLE_VALUE) return nullptr;
    if (state != State::Listening && GetTickCount64() >= deadline) reset();
    if (state == State::Listening) {
        if (ConnectNamedPipe(channel, nullptr)) return nullptr;
        const auto error = GetLastError();
        if (error != ERROR_PIPE_CONNECTED) {
            if (error != ERROR_PIPE_LISTENING) reset();
            return nullptr;
        }
        deadline = GetTickCount64() + 3000;
        state = State::Reading;
    }
    if (state == State::Writing) {
        writePart();
        return nullptr;
    }
    DWORD available = 0;
    if (!PeekNamedPipe(channel, nullptr, 0, nullptr, &available, nullptr)) {
        reset();
        return nullptr;
    }
    if (state != State::Reading || !available) return nullptr;
    DWORD n = 0;
    if (available > maxRequest + 1 - used ||
        !ReadFile(channel, input + used, available, &n, nullptr) || !n) {
        reset();
        return nullptr;
    }
    used += n;
    if (input[used-1] != '\n') {
        if (used > maxRequest) reset();
        return nullptr;
    }
    input[--used] = 0;
    if (memchr(input, 0, used) || memchr(input, '\n', used) || memchr(input, '\r', used) ||
        (used && !MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, input, used, nullptr, 0))) {
        reset();
        return nullptr;
    }
    state = State::Pending;
    deadline = GetTickCount64() + 42000;
    return input;
}

API void cn_mcp_reply(const char* data) {
    if (state != State::Pending) return;
    output.assign(data);
    output += '\n';
    state = State::Writing;
    deadline = GetTickCount64() + 10000;
    writePart();
}

// LuaJIT 的相对路径能加载 DLL，复制给外部客户端的命令则需要 UTF-8 绝对路径。
API const char* cn_mcp_client_path() {
    static wchar_t path[32768];
    static char utf8[sizeof(path) * 2];
    const auto n = GetFullPathNameW(L"pob2-mcp.exe", DWORD(std::size(path)), path, nullptr);
    if (!n || n >= std::size(path) ||
        !WideCharToMultiByte(CP_UTF8, 0, path, -1, utf8, sizeof(utf8), nullptr, nullptr))
        return "";
    return utf8;
}
