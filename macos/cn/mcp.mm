// 同一用户的本地套接字。应用只在启用后监听，不占用 TCP 端口，不写构筑快照。
#include <sys/socket.h>
#include <sys/stat.h>
#include <sys/un.h>
#include <sys/file.h>
#include <fcntl.h>
#include <unistd.h>
#include <cerrno>
#include <chrono>
#include <cstring>
#include <string>
#include <cstdlib>

namespace {
constexpr size_t maxRequest = 65536;
sockaddr_un address{};

bool getAddress() {
    address.sun_family = AF_UNIX;
    const char* home = getenv("HOME");
    if (!home || *home != '/') return false;
    std::string dir = std::string(home) + "/Library/Application Support/PathOfBuildingMacPoE2CN/mcp";
    if (dir.size() + 6 >= sizeof(address.sun_path)) {
        char temp[PATH_MAX];
        if (!confstr(_CS_DARWIN_USER_TEMP_DIR, temp, sizeof(temp))) return false;
        dir = std::string(temp) + "PoB2Bilingual";
    }
    if (dir.size() + 6 >= sizeof(address.sun_path)) return false;
    if (mkdir(dir.c_str(), 0700) && errno != EEXIST) return false;
    struct stat st{};
    if (lstat(dir.c_str(), &st) || !S_ISDIR(st.st_mode) || st.st_uid != geteuid() || (st.st_mode & 077)) return false;
    strlcpy(address.sun_path, (dir + "/rpc").c_str(), sizeof(address.sun_path));
    address.sun_len = SUN_LEN(&address);
    return true;
}
bool peerOK(int fd) {
    uid_t user;
    gid_t group;
    int yes = 1;
    return !getpeereid(fd, &user, &group) && user == geteuid()
        && !setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &yes, sizeof(yes));
}
}

#ifdef POB_MCP_STDIO
#import <Foundation/Foundation.h>
#include <iostream>

static bool exchangeLine(const std::string &line, std::string &reply) {
    if (line.size() > maxRequest || line.find('\0') != std::string::npos || !getAddress()) return false;
    int fd = socket(AF_UNIX, SOCK_STREAM, 0);
    if (fd < 0) return false;
    struct Guard { int fd; ~Guard() { close(fd); } } guard{fd};
    struct timeval timeout{45,0};
    setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &timeout, sizeof(timeout));
    setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &timeout, sizeof(timeout));
    if (connect(fd, (sockaddr*)&address, address.sun_len) || !peerOK(fd)) return false;
    size_t pos = 0;
    while (pos < line.size()) {
        auto n = write(fd, line.data()+pos, line.size()-pos);
        if (n < 0 && errno == EINTR) continue;
        if (n <= 0) return false;
        pos += n;
    }
    shutdown(fd, SHUT_WR);
    char buf[16384];
    while (true) {
        auto n = read(fd, buf, sizeof(buf));
        if (n < 0 && errno == EINTR) continue;
        if (n <= 0) return false;
        reply.append(buf, n);
        if (reply.back() == '\n') return true;
    }
}

// 每行一个 JSON-RPC 消息。通知不写 stdout，客户端断开或取消后不残留查询结果。
int main() {
    std::string line;
    while (std::getline(std::cin, line)) {
        @autoreleasepool {
            std::string reply;
            if (exchangeLine(line, reply)) {
                if (reply.size() > 1) std::cout << reply << std::flush;
                continue;
            }
            NSData *data = [NSData dataWithBytes:line.data() length:line.size()];
            id obj = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
            NSDictionary *req = [obj isKindOfClass:NSDictionary.class] ? obj : nil;
            if (req[@"method"] && !req[@"id"]) continue;
            id ident = req[@"id"];
            if (![ident isKindOfClass:NSNumber.class] && ![ident isKindOfClass:NSString.class]) ident = NSNull.null;
            NSString *message = line.size() > maxRequest ? @"Request exceeds 64 KiB" :
                @"Open PoB2 Bilingual, enable MCP in Options and save. If already enabled, check for a timeout.";
            NSDictionary *error = @{@"jsonrpc":@"2.0", @"id":ident,
                @"error":@{@"code":@(-32002), @"message":message}};
            NSData *encoded = [NSJSONSerialization dataWithJSONObject:error options:0 error:nil];
            std::cout.write((const char*)encoded.bytes, encoded.length) << '\n' << std::flush;
        }
    }
}
#else
namespace {
using Clock = std::chrono::steady_clock;
int listener = -1, lockFile = -1, client = -1;
std::string input, output;
size_t sent;
Clock::time_point deadline;
bool pending = false;

void releaseClient() {
    if (client >= 0) close(client);
    client = -1;
    input.clear();
    output.clear();
    pending = false;
}
void flushReply() {
    while (sent < output.size()) {
        auto n = write(client, output.data()+sent, output.size()-sent);
        if (n < 0 && (errno == EAGAIN || errno == EINTR)) return;
        if (n <= 0) break;
        sent += n;
    }
    releaseClient();
}
}

extern "C" void cn_mcp_stop() {
    releaseClient();
    if (listener >= 0) {
        close(listener);
        unlink(address.sun_path);
        listener = -1;
    }
    if (lockFile >= 0) close(lockFile);
    lockFile = -1;
}

extern "C" int cn_mcp_start() {
    if (listener >= 0) return 1;
    if (!getAddress()) return 0;
    // 只有持有独占锁的实例才能清理崩溃留下的套接字。
    lockFile = open((std::string(address.sun_path)+".lock").c_str(), O_CREAT|O_RDWR|O_NOFOLLOW|O_CLOEXEC, 0600);
    if (lockFile < 0 || flock(lockFile, LOCK_EX | LOCK_NB)) { cn_mcp_stop(); return 0; }
    unlink(address.sun_path);
    listener = socket(AF_UNIX, SOCK_STREAM, 0);
    if (listener < 0 || fcntl(listener,F_SETFL,O_NONBLOCK) || fcntl(listener,F_SETFD,FD_CLOEXEC) ||
        bind(listener, (sockaddr*)&address, address.sun_len) || listen(listener,8)) {
        cn_mcp_stop();
        return 0;
    }
    return 1;
}

// 渲染线程每帧最多取一条，网络请求异步完成。慢客户端不阻塞绘制。
extern "C" const char* cn_mcp_read() {
    if (listener < 0) return nullptr;
    if (client >= 0 && Clock::now() > deadline) releaseClient();
    if (client < 0) {
        client = accept(listener, nullptr, nullptr);
        if (client < 0) return nullptr;
        if (!peerOK(client) || fcntl(client,F_SETFL,O_NONBLOCK) || fcntl(client,F_SETFD,FD_CLOEXEC)) {
            releaseClient();
            return nullptr;
        }
        deadline = Clock::now()+std::chrono::seconds(3);
    }
    if (!output.empty()) { flushReply(); return nullptr; }
    if (pending) return nullptr;
    char buf[8192];
    while (true) {
        auto n = read(client, buf, sizeof(buf));
        if (n < 0 && (errno == EAGAIN || errno == EINTR)) return nullptr;
        if (n < 0 || input.size()+n > maxRequest || memchr(buf, 0, n)) {
            releaseClient();
            return nullptr;
        }
        if (!n) {
            pending = true;
            deadline = Clock::now()+std::chrono::seconds(42);
            return input.c_str();
        }
        input.append(buf, n);
    }
}
extern "C" void cn_mcp_reply(const char* data) {
    if (!pending || !output.empty()) return;
    output = data;
    output.push_back('\n');
    sent = 0;
    flushReply();
}
#endif
