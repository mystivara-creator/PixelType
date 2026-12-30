// PixelType Pro — Native Zygisk C++20 Pixel OLED Rasterizer Hook (ARM64 / Android 12–17)
//
// Uses Zygisk API v4's native `pltHookRegister` / `pltHookCommit` (100% Bionic / Android 12–17
// RELR-safe, zero manual ELF PT_DYNAMIC parsing) on /system/lib64/libhwui.so to:
//   1. Hook `FT_New_Memory_Face(FT_Library library, ...)` (public FreeType ABI — zero private
//      struct dereferencing) to enable subtle OLED TrueType autofitter stem darkening
//      (`no-stem-darkening = 0` + `darken-params`) via `FT_Property_Set`.
//   2. Hook `FT_Load_Glyph` to upgrade standard grayscale hinting (`FT_LOAD_TARGET_NORMAL`) to
//      `FT_LOAD_TARGET_LIGHT`, preserving Google Sans Flex's native horizontal advances & kerning.
//
// Strictly skips system_server, denylisted/banking apps, root managers, and isolated sandboxes.

#include <atomic>
#include <cstdint>
#include <cstring>
#include <string_view>

#if !defined(PIXELTYPE_PRO_HOST_TEST)
#include <dlfcn.h>
#include <fcntl.h>
#include <jni.h>
#include <sys/stat.h>
#include <sys/types.h>
#include <unistd.h>

#include "zygisk.hpp"
#endif

namespace pixeltype_pro {

constexpr char kConfigPath[] = "/data/adb/pixeltype/config.conf";

// FreeType autofitter darken-params: 4 pairs of (ppem_x1000, darken_amount_x1000).
// Subtle OLED stem darkening tuned for Google Sans Flex TrueType outlines.
constexpr int32_t kPixelOledDarkenParams[8] = {
    500,  180,  // <= 10pt: +0.18 subtle small-size legibility
    1000, 140,  // 14–18pt body: +0.14 crisp Pixel OLED body
    1667, 90,   // 22–28pt subhead: +0.09
    2333, 0,    // >= 36pt display: 0 (pure Google Sans Flex Display outlines)
};

inline bool should_skip_process(std::string_view proc) {
    if (proc.empty()) return true;
    if (proc == "system_server" || proc == "webview_zygote") return true;
    if (proc.find("isolated") != std::string_view::npos) return true;
    if (proc.find("magisk") != std::string_view::npos ||
        proc.find("ksunext") != std::string_view::npos ||
        proc.find("kernelsu") != std::string_view::npos ||
        proc.find("apatch") != std::string_view::npos ||
        proc.find("bmax.ap") != std::string_view::npos) {
        return true;
    }
    return false;
}

#if !defined(PIXELTYPE_PRO_HOST_TEST)

using FT_Error = int;
using FT_UInt = unsigned int;
using FT_Int32 = int32_t;
using FT_Bool = unsigned char;
using FT_Library = void*;
using FT_Long = long;
using FT_Byte = unsigned char;

using FT_New_Memory_Face_Fn = FT_Error (*)(FT_Library library, const FT_Byte* file_base,
                                           FT_Long file_size, FT_Long face_index, void** aface);
using FT_Load_Glyph_Fn = FT_Error (*)(void* face, FT_UInt glyph_index, FT_Int32 load_flags);
using FT_Property_Set_Fn = FT_Error (*)(FT_Library library, const char* module_name,
                                        const char* property_name, const void* value);

constexpr FT_Int32 kFT_LOAD_NO_HINTING = (1 << 1);
constexpr FT_Int32 kFT_LOAD_TARGET_MASK = (15 << 16);
constexpr FT_Int32 kFT_LOAD_TARGET_NORMAL = (0 << 16);
constexpr FT_Int32 kFT_LOAD_TARGET_LIGHT = (1 << 16);

void* g_orig_ft_new_memory_face = nullptr;
void* g_orig_ft_load_glyph = nullptr;
std::atomic<FT_Property_Set_Fn> g_ft_property_set{nullptr};
std::atomic<void*> g_configured_library{nullptr};

void configure_freetype_oled_stem_darkening(FT_Library lib) {
    if (!lib) return;
    if (g_configured_library.load(std::memory_order_acquire) == lib) return;

    auto prop_set = g_ft_property_set.load(std::memory_order_acquire);
    if (prop_set) {
        const FT_Bool no_darkening = 0;
        (void)prop_set(lib, "autofitter", "no-stem-darkening", &no_darkening);
        (void)prop_set(lib, "autofitter", "darken-params", kPixelOledDarkenParams);
    }
    g_configured_library.store(lib, std::memory_order_release);
}

FT_Error hooked_ft_new_memory_face(FT_Library library, const FT_Byte* file_base,
                                   FT_Long file_size, FT_Long face_index, void** aface) {
    configure_freetype_oled_stem_darkening(library);
    auto orig = reinterpret_cast<FT_New_Memory_Face_Fn>(g_orig_ft_new_memory_face);
    return orig ? orig(library, file_base, file_size, face_index, aface) : -1;
}

FT_Error hooked_ft_load_glyph(void* raw_face, FT_UInt glyph_index, FT_Int32 load_flags) {
    if ((load_flags & kFT_LOAD_NO_HINTING) == 0 &&
        (load_flags & kFT_LOAD_TARGET_MASK) == kFT_LOAD_TARGET_NORMAL) {
        load_flags = (load_flags & ~kFT_LOAD_TARGET_MASK) | kFT_LOAD_TARGET_LIGHT;
    }
    auto orig = reinterpret_cast<FT_Load_Glyph_Fn>(g_orig_ft_load_glyph);
    return orig ? orig(raw_face, glyph_index, load_flags) : -1;
}

bool pro_engine_enabled_in_config() {
    int fd = ::open(kConfigPath, O_RDONLY | O_CLOEXEC);
    if (fd < 0) return true;
    char buf[2048];
    ssize_t n = ::read(fd, buf, sizeof(buf) - 1);
    ::close(fd);
    if (n <= 0) return true;
    buf[n] = '\0';
    std::string_view sv(buf, static_cast<size_t>(n));
    return sv.find("pro_engine_enabled=0") == std::string_view::npos;
}

class PixelTypeProModule : public zygisk::ModuleBase {
public:
    void onLoad(zygisk::Api* api, JNIEnv* env) override {
        api_ = api;
        env_ = env;
    }

    void preAppSpecialize(zygisk::AppSpecializeArgs* args) override {
        if (!api_ || !args) return;
        const uint32_t flags = api_->getFlags();
        if ((flags & zygisk::PROCESS_ON_DENYLIST) != 0) {
            api_->setOption(zygisk::DLCLOSE_MODULE_LIBRARY);
            return;
        }
        std::string_view proc_name;
        const char* raw_name = nullptr;
        if (env_ && args->nice_name) {
            raw_name = env_->GetStringUTFChars(args->nice_name, nullptr);
            if (raw_name) proc_name = raw_name;
        }
        const bool skip = should_skip_process(proc_name) || !pro_engine_enabled_in_config();
        if (raw_name) {
            env_->ReleaseStringUTFChars(args->nice_name, raw_name);
        }
        if (skip) {
            api_->setOption(zygisk::DLCLOSE_MODULE_LIBRARY);
            return;
        }
        active_ = true;
    }

    void postAppSpecialize(const zygisk::AppSpecializeArgs* /*args*/) override {
        if (!active_ || !api_) return;

        struct stat st {};
        if (::stat("/system/lib64/libhwui.so", &st) != 0) {
            api_->setOption(zygisk::DLCLOSE_MODULE_LIBRARY);
            return;
        }

        void* ft_handle = ::dlopen("libft2.so", RTLD_NOW | RTLD_NOLOAD);
        if (!ft_handle) ft_handle = ::dlopen("libft2.so", RTLD_LAZY);
        if (ft_handle) {
            auto prop_fn = reinterpret_cast<FT_Property_Set_Fn>(::dlsym(ft_handle, "FT_Property_Set"));
            g_ft_property_set.store(prop_fn, std::memory_order_release);
        }

        api_->pltHookRegister(st.st_dev, st.st_ino, "FT_New_Memory_Face",
                              reinterpret_cast<void*>(&hooked_ft_new_memory_face),
                              &g_orig_ft_new_memory_face);
        api_->pltHookRegister(st.st_dev, st.st_ino, "FT_Load_Glyph",
                              reinterpret_cast<void*>(&hooked_ft_load_glyph),
                              &g_orig_ft_load_glyph);

        (void)api_->pltHookCommit();
        // NEVER set DLCLOSE_MODULE_LIBRARY if even a single hook is active in memory.
        if (!g_orig_ft_new_memory_face && !g_orig_ft_load_glyph) {
            api_->setOption(zygisk::DLCLOSE_MODULE_LIBRARY);
        }
    }

    void preServerSpecialize(zygisk::ServerSpecializeArgs* /*args*/) override {
        if (api_) {
            api_->setOption(zygisk::DLCLOSE_MODULE_LIBRARY);
        }
    }

private:
    zygisk::Api* api_ = nullptr;
    JNIEnv* env_ = nullptr;
    bool active_ = false;
};

#endif  // !PIXELTYPE_PRO_HOST_TEST

}  // namespace pixeltype_pro

#if !defined(PIXELTYPE_PRO_HOST_TEST)
REGISTER_ZYGISK_MODULE(pixeltype_pro::PixelTypeProModule)
#endif

#if defined(PIXELTYPE_PRO_HOST_TEST)
#include <cassert>
#include <cstdio>

int main() {
    using namespace pixeltype_pro;
    assert(kPixelOledDarkenParams[1] > kPixelOledDarkenParams[3]);
    assert(kPixelOledDarkenParams[3] > kPixelOledDarkenParams[5]);
    assert(kPixelOledDarkenParams[5] > kPixelOledDarkenParams[7]);
    assert(kPixelOledDarkenParams[7] == 0);
    assert(should_skip_process("system_server"));
    assert(should_skip_process("com.rifsxd.ksunext"));
    assert(should_skip_process("me.bmax.apatch"));
    assert(should_skip_process("com.app:isolated0"));
    assert(!should_skip_process("com.android.settings"));
    assert(!should_skip_process("org.telegram.messenger"));
    std::puts("[PASS] pixeltype-pro-zygisk host self-test OK");
    return 0;
}
#endif
