// Descripción del archivo:
// Implementación en C++23 de inspección de medios utilizando directamente
// `libavformat` y `libavcodec` de FFmpeg 9.1 (sin wrappers).
// Usa `std::unique_ptr` con destructores RAII personalizados para garantizar
// liberación segura de memoria en dispositivos móviles de 32 y 64 bits.

#include "velocut_ffmpeg.h"

#include <memory>

extern "C" {
#include <libavcodec/avcodec.h>
#include <libavformat/avformat.h>
#include <libavutil/avutil.h>
}

namespace {

struct AVFormatInputDeleter {
    void operator()(AVFormatContext* ctx) const noexcept {
        if (ctx != nullptr) {
            avformat_close_input(&ctx);
        }
    }
};

using UniqueFormatInput = std::unique_ptr<AVFormatContext, AVFormatInputDeleter>;

} // namespace

extern "C" {

const char* vc_ffmpeg_get_version(void) {
    return av_version_info();
}

VcFfmpegProbe vc_ffmpeg_probe_file(const char* path) {
    VcFfmpegProbe out{0, 0, 0, 0.0, -1};
    if (path == nullptr || path[0] == '\0') {
        return out;
    }

    AVFormatContext* raw_fmt = nullptr;
    if (avformat_open_input(&raw_fmt, path, nullptr, nullptr) < 0) {
        return out;
    }
    UniqueFormatInput fmt_ctx(raw_fmt);

    if (avformat_find_stream_info(fmt_ctx.get(), nullptr) < 0) {
        out.status_code = -2;
        return out;
    }

    const int video_idx = av_find_best_stream(
        fmt_ctx.get(),
        AVMEDIA_TYPE_VIDEO,
        -1,
        -1,
        nullptr,
        0
    );

    if (video_idx < 0) {
        out.status_code = -3;
        return out;
    }

    const AVStream* stream = fmt_ctx->streams[video_idx];
    out.width = stream->codecpar->width;
    out.height = stream->codecpar->height;

    if (fmt_ctx->duration != AV_NOPTS_VALUE && fmt_ctx->duration > 0) {
        out.duration_ms = (fmt_ctx->duration * 1000) / AV_TIME_BASE;
    } else if (stream->duration != AV_NOPTS_VALUE && stream->duration > 0) {
        out.duration_ms = av_rescale_q(
            stream->duration,
            stream->time_base,
            AVRational{1, 1000}
        );
    }

    const AVRational rate = av_guess_frame_rate(
        fmt_ctx.get(),
        const_cast<AVStream*>(stream),
        nullptr
    );
    if (rate.num > 0 && rate.den > 0) {
        out.fps = av_q2d(rate);
    } else {
        out.fps = 30.0;
    }

    out.status_code = 0;
    return out;
}

} // extern "C"
