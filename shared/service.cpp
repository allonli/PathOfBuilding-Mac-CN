// 唯一的推理线程独占模型。Lua 只提交和取回文本，绘制和鼠标事件都不等待推理。
#include <condition_variable>
#include <cstring>
#include <deque>
#include <mutex>
#include <string>
#include <thread>
#include <utility>

extern "C" void release_model();
extern "C" int translate_local(const char*, const char*, char*, int);

namespace {
struct Worker {
    using Job = std::pair<int, std::string>;
    std::mutex mutex;
    std::condition_variable ready;
    std::deque<Job> input, output;
    std::string root;
    bool stop = false;
    std::thread thread;

    void run() {
        while (true) {
            std::unique_lock<std::mutex> lock(mutex);
            ready.wait(lock, [&] { return stop || !input.empty(); });
            if (stop) return;
            auto job = std::move(input.front());
            input.pop_front();
            lock.unlock();
            char buf[4096] = {};
            int n = translate_local(root.c_str(), job.second.c_str(), buf, sizeof(buf));
            lock.lock();
            output.emplace_back(job.first, n > 0 ? std::string(buf, n) : "");
        }
    }
    void shutdown() {
        {
            std::lock_guard<std::mutex> lock(mutex);
            stop = true;
        }
        ready.notify_all();
        if (thread.joinable()) thread.join();
    }
    ~Worker() { shutdown(); }
};
Worker worker;
}

extern "C" void cn_shutdown() {
    worker.shutdown();
}

extern "C" int cn_submit(const char* root, int id, const char* line) {
    try {
        std::lock_guard<std::mutex> lock(worker.mutex);
        if (worker.stop) return -1;
        if (!worker.thread.joinable()) {
            worker.root = root;
            worker.thread = std::thread([] { worker.run(); release_model(); });
        }
        if (worker.input.size() + worker.output.size() >= 128) return 0;
        worker.input.emplace_back(id, line);
        worker.ready.notify_one();
        return 1;
    } catch (...) {
        return -1;
    }
}

extern "C" int cn_receive(char* text, int size) {
    std::lock_guard<std::mutex> lock(worker.mutex);
    if (worker.output.empty()) return 0;
    const auto& job = worker.output.front();
    int id = job.first;
    if (size > 0) {
        if (job.second.size() < static_cast<size_t>(size))
            std::memcpy(text, job.second.c_str(), job.second.size() + 1);
        else
            text[0] = '\0';
    }
    worker.output.pop_front();
    return id;
}
