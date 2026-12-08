// Descripción del archivo:
// Pipeline puro en C++23 sobre FFmpeg 9.1 ("Gauss") para recorte,
// reescalado (`libswscale`), ajuste de velocidad de marcas temporales (PTS)
// y codificación/muxing a MP4 sin ningún wrapper de terceros.

#include "velocut_ffmpeg.h"

#include <algorithm>
#include <atomic>
#include <memory>

extern "C" {
#include <libavcodec/avcodec.h>
#include <libavformat/avformat.h>
#include <libavutil/avutil.h>
#include <libavutil/imgutils.h>
#include <libavutil/opt.h>
#include <libswscale/swscale.h>
}

namespace {

std::atomic<bool> g_cancel_requested{false};

struct FormatInDeleter {
    void operator()(AVFormatContext* p) const noexcept {
        if (p) avformat_close_input(&p);
    }
};

struct FormatOutDeleter {
    void operator()(AVFormatContext* p) const noexcept {
        if (p) {
            if (p->pb && !(p->oformat->flags & AVFMT_NOFILE)) {
                avio_closep(&p->pb);
            }
            avformat_free_context(p);
        }
    }
};

struct CodecCtxDeleter {
    void operator()(AVCodecContext* p) const noexcept {
        if (p) avcodec_free_context(&p);
    }
};

struct FrameDeleter {
    void operator()(AVFrame* p) const noexcept {
        if (p) av_frame_free(&p);
    }
};

struct PacketDeleter {
    void operator()(AVPacket* p) const noexcept {
        if (p) av_packet_free(&p);
    }
};

struct SwsDeleter {
    void operator()(SwsContext* p) const noexcept {
        if (p) sws_freeContext(p);
    }
};

using InFmtPtr = std::unique_ptr<AVFormatContext, FormatInDeleter>;
using OutFmtPtr = std::unique_ptr<AVFormatContext, FormatOutDeleter>;
using CodecPtr = std::unique_ptr<AVCodecContext, CodecCtxDeleter>;
using FramePtr = std::unique_ptr<AVFrame, FrameDeleter>;
using PacketPtr = std::unique_ptr<AVPacket, PacketDeleter>;
using SwsPtr = std::unique_ptr<SwsContext, SwsDeleter>;

int encode_and_write(
    AVCodecContext* enc_ctx,
    AVFrame* frame,
    AVFormatContext* out_fmt,
    AVStream* out_stream,
    AVPacket* out_pkt
) {
    int ret = avcodec_send_frame(enc_ctx, frame);
    if (ret < 0) return ret;

    while (ret >= 0) {
        ret = avcodec_receive_packet(enc_ctx, out_pkt);
        if (ret == AVERROR(EAGAIN) || ret == AVERROR_EOF) {
            return 0;
        }
        if (ret < 0) return ret;

        av_packet_rescale_ts(out_pkt, enc_ctx->time_base, out_stream->time_base);
        out_pkt->stream_index = out_stream->index;

        ret = av_interleaved_write_frame(out_fmt, out_pkt);
        av_packet_unref(out_pkt);
        if (ret < 0) return ret;
    }
    return 0;
}

} // namespace

extern "C" {

void vc_ffmpeg_request_cancel(void) {
    g_cancel_requested.store(true, std::memory_order_relaxed);
}

int32_t vc_ffmpeg_transcode_clip(
    const char* input_path,
    const char* output_path,
    int64_t trim_start_ms,
    int64_t trim_end_ms,
    int32_t target_height,
    int32_t target_fps,
    int32_t bitrate_mbps,
    double speed,
    int32_t use_hw_codec,
    VcProgressCallback progress_cb
) {
    if (!input_path || !output_path) return -1;
    g_cancel_requested.store(false, std::memory_order_relaxed);

    AVFormatContext* raw_in = nullptr;
    if (avformat_open_input(&raw_in, input_path, nullptr, nullptr) < 0) {
        return -2;
    }
    InFmtPtr in_fmt(raw_in);

    if (avformat_find_stream_info(in_fmt.get(), nullptr) < 0) {
        return -3;
    }

    const int video_idx = av_find_best_stream(
        in_fmt.get(), AVMEDIA_TYPE_VIDEO, -1, -1, nullptr, 0
    );
    if (video_idx < 0) return -4;

    AVStream* in_stream = in_fmt->streams[video_idx];
    const AVCodec* dec = avcodec_find_decoder(in_stream->codecpar->codec_id);
    if (!dec) return -5;

    CodecPtr dec_ctx(avcodec_alloc_context3(dec));
    if (!dec_ctx) return -6;
    if (avcodec_parameters_to_context(dec_ctx.get(), in_stream->codecpar) < 0) {
        return -7;
    }
    if (avcodec_open2(dec_ctx.get(), dec, nullptr) < 0) {
        return -8;
    }

    // Buscar al inicio del recorte si es mayor que 0
    if (trim_start_ms > 0) {
        const int64_t seek_ts = av_rescale_q(
            trim_start_ms, AVRational{1, 1000}, in_stream->time_base
        );
        av_seek_frame(in_fmt.get(), video_idx, seek_ts, AVSEEK_FLAG_BACKWARD);
        avcodec_flush_buffers(dec_ctx.get());
    }

    AVFormatContext* raw_out = nullptr;
    if (avformat_alloc_output_context2(&raw_out, nullptr, "mp4", output_path) < 0 || !raw_out) {
        return -9;
    }
    OutFmtPtr out_fmt(raw_out);

    // Selección de codificador compatible LGPL/BSD (MediaCodec HW o MPEG4/OpenH264)
    const AVCodec* enc = nullptr;
    if (use_hw_codec != 0) {
        enc = avcodec_find_encoder_by_name("h264_mediacodec");
    }
    if (!enc) {
        enc = avcodec_find_encoder_by_name("libopenh264");
    }
    if (!enc) {
        enc = avcodec_find_encoder(AV_CODEC_ID_MPEG4);
    }
    if (!enc) return -10;

    AVStream* out_stream = avformat_new_stream(out_fmt.get(), nullptr);
    if (!out_stream) return -11;

    CodecPtr enc_ctx(avcodec_alloc_context3(enc));
    if (!enc_ctx) return -12;

    const int safe_height = std::max(240, target_height) & ~1;
    const int src_w = std::max(2, dec_ctx->width);
    const int src_h = std::max(2, dec_ctx->height);
    const int safe_width = ((src_w * safe_height) / src_h) & ~1;
    const int safe_fps = std::clamp(target_fps, 15, 60);

    enc_ctx->width = std::max(240, safe_width);
    enc_ctx->height = safe_height;
    enc_ctx->pix_fmt = AV_PIX_FMT_YUV420P;
    enc_ctx->time_base = AVRational{1, safe_fps};
    enc_ctx->framerate = AVRational{safe_fps, 1};
    enc_ctx->bit_rate = static_cast<int64_t>(std::clamp(bitrate_mbps, 1, 50)) * 1000000LL;
    enc_ctx->gop_size = safe_fps;

    if (out_fmt->oformat->flags & AVFMT_GLOBALHEADER) {
        enc_ctx->flags |= AV_CODEC_FLAG_GLOBAL_HEADER;
    }

    if (avcodec_open2(enc_ctx.get(), enc, nullptr) < 0) {
        return -13;
    }
    if (avcodec_parameters_from_context(out_stream->codecpar, enc_ctx.get()) < 0) {
        return -14;
    }
    out_stream->time_base = enc_ctx->time_base;

    if (!(out_fmt->oformat->flags & AVFMT_NOFILE)) {
        if (avio_open(&out_fmt->pb, output_path, AVIO_FLAG_WRITE) < 0) {
            return -15;
        }
    }

    if (avformat_write_header(out_fmt.get(), nullptr) < 0) {
        return -16;
    }

    SwsPtr sws_ctx(sws_getContext(
        dec_ctx->width, dec_ctx->height, dec_ctx->pix_fmt,
        enc_ctx->width, enc_ctx->height, enc_ctx->pix_fmt,
        SWS_BILINEAR, nullptr, nullptr, nullptr
    ));
    if (!sws_ctx) return -17;

    FramePtr dec_frame(av_frame_alloc());
    FramePtr enc_frame(av_frame_alloc());
    PacketPtr in_pkt(av_packet_alloc());
    PacketPtr out_pkt(av_packet_alloc());
    if (!dec_frame || !enc_frame || !in_pkt || !out_pkt) return -18;

    enc_frame->format = enc_ctx->pix_fmt;
    enc_frame->width = enc_ctx->width;
    enc_frame->height = enc_ctx->height;
    if (av_frame_get_buffer(enc_frame.get(), 0) < 0) return -19;

    const double clamped_speed = std::clamp(speed, 0.25, 4.0);
    const int64_t total_trim_ms = std::max<int64_t>(1, trim_end_ms - trim_start_ms);
    int64_t next_out_pts = 0;

    while (av_read_frame(in_fmt.get(), in_pkt.get()) >= 0) {
        if (g_cancel_requested.load(std::memory_order_relaxed)) {
            av_packet_unref(in_pkt.get());
            return -99;
        }

        if (in_pkt->stream_index == video_idx) {
            if (avcodec_send_packet(dec_ctx.get(), in_pkt.get()) == 0) {
                while (avcodec_receive_frame(dec_ctx.get(), dec_frame.get()) == 0) {
                    const int64_t frame_ms = av_rescale_q(
                        dec_frame->pts, in_stream->time_base, AVRational{1, 1000}
                    );
                    if (frame_ms < trim_start_ms) continue;
                    if (trim_end_ms > trim_start_ms && frame_ms > trim_end_ms) {
                        av_packet_unref(in_pkt.get());
                        goto flush_pipeline;
                    }

                    if (av_frame_make_writable(enc_frame.get()) < 0) {
                        av_packet_unref(in_pkt.get());
                        return -20;
                    }

                    sws_scale(
                        sws_ctx.get(),
                        dec_frame->data, dec_frame->linesize,
                        0, dec_ctx->height,
                        enc_frame->data, enc_frame->linesize
                    );

                    const double rel_sec =
                        static_cast<double>(frame_ms - trim_start_ms) / (1000.0 * clamped_speed);
                    const int64_t target_pts = static_cast<int64_t>(rel_sec * safe_fps);
                    enc_frame->pts = std::max(next_out_pts, target_pts);
                    next_out_pts = enc_frame->pts + 1;

                    if (encode_and_write(
                            enc_ctx.get(), enc_frame.get(),
                            out_fmt.get(), out_stream, out_pkt.get()) < 0) {
                        av_packet_unref(in_pkt.get());
                        return -21;
                    }

                    if (progress_cb) {
                        const int pct = static_cast<int>(
                            ((frame_ms - trim_start_ms) * 95) / total_trim_ms
                        );
                        progress_cb(std::clamp(pct, 1, 95));
                    }
                }
            }
        }
        av_packet_unref(in_pkt.get());
    }

flush_pipeline:
    encode_and_write(enc_ctx.get(), nullptr, out_fmt.get(), out_stream, out_pkt.get());
    av_write_trailer(out_fmt.get());

    if (progress_cb) progress_cb(100);
    return 0;
}

} // extern "C"
